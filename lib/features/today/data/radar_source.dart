import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../../core/app_info.dart';

/// Il radar non si può scaricare (rete, risposta inattesa, nessun dato).
class RadarUnavailableException implements Exception {
  const RadarUnavailableException(this.message);
  final String message;

  @override
  String toString() => 'RadarUnavailableException: $message';
}

/// Un fotogramma del radar: [time] in UTC e il modello dell'indirizzo
/// delle tessere (con `{z}/{x}/{y}`, per MapLibre).
class RadarFrame {
  const RadarFrame({required this.time, required this.tileUrlTemplate});
  final DateTime time;
  final String tileUrlTemplate;
}

class RadarFrames {
  const RadarFrames({
    required this.frames,
    required this.maxZoom,
    required this.attribution,
  });
  final List<RadarFrame> frames;
  final int maxZoom;
  final String attribution;
}

abstract interface class RadarSource {
  /// Lancia [RadarUnavailableException] se il radar non è disponibile.
  Future<RadarFrames> fetchFrames();
}

/// Radar di RainViewer (https://www.rainviewer.com/api.html).
class RainViewerSource implements RadarSource {
  RainViewerSource(this._client, {this.timeout = const Duration(seconds: 10)});

  final http.Client _client;
  final Duration timeout;

  static final _index = Uri.https(
    'api.rainviewer.com',
    '/public/weather-maps.json',
  );

  // Dal 2026 RainViewer limita lo zoom a 7 e usa palette e opzioni fisse:
  // schema 2 ("Universal Blue") e opzioni `1_1`.
  static const _maxZoom = 7;

  @override
  Future<RadarFrames> fetchFrames() async {
    try {
      final response = await _client
          .get(_index, headers: {'User-Agent': appUserAgent})
          .timeout(timeout);
      if (response.statusCode != 200) {
        throw RadarUnavailableException('HTTP ${response.statusCode}');
      }
      final json = jsonDecode(utf8.decode(response.bodyBytes));
      final host = (json as Map<String, dynamic>)['host'] as String;
      final past = (json['radar'] as Map<String, dynamic>)['past'] as List;
      if (past.isEmpty) {
        throw const RadarUnavailableException('nessun fotogramma');
      }
      return RadarFrames(
        frames: [
          for (final item in past.cast<Map<String, dynamic>>())
            RadarFrame(
              time: DateTime.fromMillisecondsSinceEpoch(
                (item['time'] as int) * 1000,
                isUtc: true,
              ),
              tileUrlTemplate: '$host${item['path']}/256/{z}/{x}/{y}/2/1_1.png',
            ),
        ],
        maxZoom: _maxZoom,
        attribution: '© RainViewer',
      );
    } on RadarUnavailableException {
      rethrow;
    } catch (e) {
      // ClientException, timeout, JSON o tipi inattesi.
      throw RadarUnavailableException('$e');
    }
  }
}

final radarSourceProvider = Provider<RadarSource>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return RainViewerSource(client);
});

/// Fotogrammi del radar: subito e poi ogni 10 minuti finché qualcuno
/// ascolta. Un errore diventa `AsyncError` (la pagina mostra "Radar non
/// disponibile").
final radarFramesProvider = StreamProvider.autoDispose<RadarFrames>(
  (ref) async* {
    final source = ref.watch(radarSourceProvider);
    while (true) {
      yield await source.fetchFrames();
      await Future<void>.delayed(const Duration(minutes: 10));
    }
  },
  // Niente tentativi automatici: l'errore si mostra subito.
  retry: (_, _) => null,
);
