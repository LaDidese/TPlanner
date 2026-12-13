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
              tileUrlTemplate:
                  '$host${item['path'] as String}/256/{z}/{x}/{y}/2/1_1.png',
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

/// Ogni quanto si aggiorna il radar (sostituibile nei test).
final radarRefreshIntervalProvider = Provider<Duration>(
  (ref) => const Duration(minutes: 10),
);

/// Attesa prima di riprovare se non si è ancora ricevuto nulla.
final radarRetryIntervalProvider = Provider<Duration>(
  (ref) => const Duration(minutes: 1),
);

/// Fotogrammi del radar: subito e poi ogni 10 minuti finché qualcuno
/// ascolta. Se non c'è ancora nessun dato un errore diventa `AsyncError`
/// (la pagina mostra "Radar non disponibile") e si riprova dopo 1 minuto;
/// se invece c'erano già dati si tengono quelli e si riprova al giro
/// normale. Il sondaggio non si ferma mai per un errore e si annulla
/// quando nessuno ascolta più.
final radarFramesProvider = StreamProvider.autoDispose<RadarFrames>(
  (ref) {
    final source = ref.watch(radarSourceProvider);
    final refresh = ref.watch(radarRefreshIntervalProvider);
    final retryAfter = ref.watch(radarRetryIntervalProvider);
    final controller = StreamController<RadarFrames>();
    Timer? timer;
    var disposed = false;
    var hasData = false;

    Future<void> poll() async {
      Duration next;
      try {
        final frames = await source.fetchFrames();
        if (disposed) return;
        hasData = true;
        controller.add(frames);
        next = refresh;
      } catch (e, st) {
        if (disposed) return;
        if (hasData) {
          next = refresh;
        } else {
          controller.addError(e, st);
          next = retryAfter;
        }
      }
      timer = Timer(next, poll);
    }

    ref.onDispose(() {
      disposed = true;
      timer?.cancel();
      controller.close();
    });
    poll();
    return controller.stream;
  },
  // Niente tentativi automatici di Riverpod: ci pensa il sondaggio.
  retry: (_, _) => null,
);
