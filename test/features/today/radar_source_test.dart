import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:tplanner/features/today/data/radar_source.dart';

const _sample =
    '{"version":"2.0","generated":1797182423,"host":"https://tilecache.rainviewer.com",'
    '"radar":{"past":[{"time":1797175200,"path":"/v2/radar/2277c0600b49"},'
    '{"time":1797175800,"path":"/v2/radar/319bd4ad46ff"}],"nowcast":[]}}';

RainViewerSource _source(MockClient client) => RainViewerSource(client);

class _FakeSource implements RadarSource {
  _FakeSource(this.onFetch);
  final Future<RadarFrames> Function() onFetch;
  int calls = 0;

  @override
  Future<RadarFrames> fetchFrames() {
    calls++;
    return onFetch();
  }
}

void main() {
  group('RainViewerSource', () {
    test('legge i fotogrammi passati nell ordine ricevuto', () async {
      final frames = await _source(
        MockClient((_) async => http.Response(_sample, 200)),
      ).fetchFrames();

      expect(frames.frames, hasLength(2));
      expect(
        frames.frames.first.time,
        DateTime.fromMillisecondsSinceEpoch(1797175200000, isUtc: true),
      );
      expect(
        frames.frames.first.tileUrlTemplate,
        'https://tilecache.rainviewer.com/v2/radar/2277c0600b49/256/{z}/{x}/{y}/2/1_1.png',
      );
      expect(
        frames.frames.last.tileUrlTemplate,
        'https://tilecache.rainviewer.com/v2/radar/319bd4ad46ff/256/{z}/{x}/{y}/2/1_1.png',
      );
      expect(frames.maxZoom, 7);
      expect(frames.attribution, '© RainViewer');
    });

    final failures = <String, MockClient>{
      'stato 500': MockClient((_) async => http.Response('err', 500)),
      'rete assente': MockClient((_) async => throw http.ClientException('x')),
      'JSON senza radar': MockClient((_) async => http.Response('{}', 200)),
      'JSON non valido': MockClient((_) async => http.Response('<html>', 200)),
      'past vuoto': MockClient(
        (_) async => http.Response(
          '{"host":"https://h","radar":{"past":[],"nowcast":[]}}',
          200,
        ),
      ),
    };
    for (final entry in failures.entries) {
      test('${entry.key} -> RadarUnavailableException', () {
        expect(
          _source(entry.value).fetchFrames(),
          throwsA(isA<RadarUnavailableException>()),
        );
      });
    }
  });

  group('radarFramesProvider', () {
    test('scarica subito; un errore diventa AsyncError', () async {
      var fail = false;
      final fake = _FakeSource(() async {
        if (fail) throw const RadarUnavailableException('no');
        return const RadarFrames(frames: [], maxZoom: 7, attribution: 'x');
      });
      final container = ProviderContainer(
        overrides: [radarSourceProvider.overrideWithValue(fake)],
      );
      addTearDown(container.dispose);

      final completer = Completer<AsyncValue<RadarFrames>>();
      container.listen(radarFramesProvider, (_, next) {
        if (!completer.isCompleted && !next.isLoading) completer.complete(next);
      }, fireImmediately: true);
      expect((await completer.future).hasValue, isTrue);
      expect(fake.calls, 1);

      fail = true;
      final container2 = ProviderContainer(
        overrides: [radarSourceProvider.overrideWithValue(fake)],
      );
      addTearDown(container2.dispose);
      final c2 = Completer<AsyncValue<RadarFrames>>();
      container2.listen(radarFramesProvider, (_, next) {
        if (!c2.isCompleted && !next.isLoading) c2.complete(next);
      }, fireImmediately: true);
      expect((await c2.future).hasError, isTrue);
    });
  });
}
