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
      'percorso mancante': MockClient(
        (_) async => http.Response(
          '{"host":"https://h","radar":{"past":[{"time":1}]}}',
          200,
        ),
      ),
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
    RadarFrames frames(String attribution) =>
        RadarFrames(frames: const [], maxZoom: 7, attribution: attribution);

    // Risultati in sequenza: un'eccezione indica un errore.
    ({
      ProviderContainer container,
      List<AsyncValue<RadarFrames>> seen,
      _FakeSource fake,
    })
    setup(List<Object> results) {
      var i = 0;
      final fake = _FakeSource(() async {
        final r = results[i < results.length ? i : results.length - 1];
        i++;
        if (r is RadarFrames) return r;
        throw r;
      });
      final container = ProviderContainer(
        overrides: [radarSourceProvider.overrideWithValue(fake)],
      );
      addTearDown(container.dispose);
      final seen = <AsyncValue<RadarFrames>>[];
      container.listen(
        radarFramesProvider,
        (_, next) => seen.add(next),
        fireImmediately: true,
      );
      return (container: container, seen: seen, fake: fake);
    }

    const err = RadarUnavailableException('no');

    testWidgets('errore all inizio, poi dopo 1 minuto arrivano i dati', (
      tester,
    ) async {
      final t = setup([err, frames('a')]);
      await tester.pump();
      expect(t.container.read(radarFramesProvider).hasError, isTrue);
      await tester.pump(const Duration(seconds: 59));
      expect(t.fake.calls, 1);
      await tester.pump(const Duration(seconds: 2));
      final state = t.container.read(radarFramesProvider);
      expect(state.value?.attribution, 'a');
      expect(t.fake.calls, 2);
    });

    testWidgets('dati e poi errore: restano i vecchi dati', (tester) async {
      final t = setup([frames('a'), err]);
      await tester.pump();
      await tester.pump(const Duration(minutes: 10));
      expect(t.fake.calls, 2);
      final state = t.container.read(radarFramesProvider);
      expect(state.hasError, isFalse);
      expect(state.value?.attribution, 'a');
      // continua a riprovare ogni 10 minuti
      await tester.pump(const Duration(minutes: 10));
      expect(t.fake.calls, 3);
    });

    testWidgets('dati e poi nuovi dati dopo 10 minuti', (tester) async {
      final t = setup([frames('a'), frames('b')]);
      await tester.pump();
      expect(t.container.read(radarFramesProvider).value?.attribution, 'a');
      await tester.pump(const Duration(minutes: 9));
      expect(t.fake.calls, 1);
      await tester.pump(const Duration(minutes: 1));
      expect(t.container.read(radarFramesProvider).value?.attribution, 'b');
    });

    testWidgets('con il provider smaltito non si scarica più', (tester) async {
      final t = setup([frames('a')]);
      await tester.pump();
      expect(t.fake.calls, 1);
      t.container.dispose();
      await tester.pump(const Duration(minutes: 30));
      expect(t.fake.calls, 1);
    });
  });
}
