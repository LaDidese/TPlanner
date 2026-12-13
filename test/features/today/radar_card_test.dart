import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/core/map/radar_map.dart';
import 'package:tplanner/core/utils/external_links.dart';
import 'package:tplanner/features/today/data/radar_source.dart';
import 'package:tplanner/features/today/ui/radar_card.dart';

import '../../helpers/localized_app.dart';

/// Mappa del radar finta: mostra il fotogramma scelto e quanti ce ne sono,
/// e un pulsante che simula la mappa ferma su una zona nuova.
Widget fakeRadarMap(BuildContext context, RadarMapSpec spec) => Container(
  key: const Key('fake-radar-map'),
  child: Column(
    children: [
      Text('frame ${spec.frameIndex}/${spec.frames.length}'),
      TextButton(
        key: const Key('fake-radar-move'),
        onPressed: spec.onNeedsWarmUp,
        child: const Text('sposta'),
      ),
    ],
  ),
);

Stop stop({double? lat, double? lng}) => Stop(
  id: 's',
  createdAt: DateTime.utc(2026, 12, 1),
  updatedAt: DateTime.utc(2026, 12, 1),
  tripId: 't',
  name: 'Firenze',
  arrivalDate: DateTime.utc(2026, 12, 12),
  departureDate: DateTime.utc(2026, 12, 15),
  notes: '',
  lat: lat,
  lng: lng,
);

/// Fotogrammi ogni 10 minuti dalle 9:40 UTC.
RadarFrames framesFrom(List<int> minutes) => RadarFrames(
  frames: [
    for (final minute in minutes)
      RadarFrame(
        time: DateTime.utc(2026, 12, 13, 9).add(Duration(minutes: minute)),
        tileUrlTemplate: 'https://tiles.example/$minute/{z}/{x}/{y}.png',
      ),
  ],
  maxZoom: 7,
  attribution: '© RainViewer',
);

/// Tre fotogrammi alle 9:40, 9:50 e 10:00 UTC.
final frames = framesFrom([40, 50, 60]);

const step = Duration(milliseconds: 500);
const warmStep = Duration(seconds: 1);
const hold = Duration(milliseconds: 1500);

String hhmm(DateTime utc) => DateFormat('HH:mm').format(utc.toLocal());

/// Fonte finta che conta le richieste.
class _CountingSource implements RadarSource {
  int calls = 0;

  @override
  Future<RadarFrames> fetchFrames() async {
    calls++;
    return frames;
  }
}

void main() {
  late List<Uri> opened;

  setUp(() => opened = []);

  Future<void> pumpCard(
    WidgetTester tester, {
    required Stop stop,
    Stream<RadarFrames>? source,
    VoidCallback? onAddPosition,
    bool ticking = true,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          radarMapProvider.overrideWithValue(fakeRadarMap),
          radarFramesProvider.overrideWith(
            (ref) => source ?? Stream.value(frames),
          ),
          externalLinkProvider.overrideWithValue((uri) async {
            opened.add(uri);
            return true;
          }),
        ],
        child: localizedApp(
          Scaffold(
            body: ListView(
              children: [
                // TickerMode spento = pagina nascosta (IndexedStack, form
                // aperto sopra).
                TickerMode(
                  enabled: ticking,
                  child: RadarCard(
                    stop: stop,
                    onAddPosition: onAddPosition ?? () {},
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    // Lascio arrivare il primo valore del flusso.
    await tester.pump();
  }

  String frameText(WidgetTester tester) =>
      tester.widget<Text>(find.textContaining('frame ')).data!;

  /// Fa passare il primo giro lento (3 fotogrammi): si torna allo 0.
  Future<void> skipWarmUp(WidgetTester tester) async {
    await tester.pump(warmStep);
    await tester.pump(warmStep);
    await tester.pump(hold);
    expect(frameText(tester), 'frame 0/3');
  }

  final florence = stop(lat: 43.77, lng: 11.25);

  testWidgets('senza posizione: invito ad aggiungerla', (tester) async {
    var calls = 0;
    await pumpCard(tester, stop: stop(), onAddPosition: () => calls++);

    expect(find.byKey(const Key('fake-radar-map')), findsNothing);
    await tester.tap(find.text('Aggiungi la posizione della tappa'));
    expect(calls, 1);
  });

  testWidgets('senza posizione non scarica il radar', (tester) async {
    final fake = _CountingSource();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          radarMapProvider.overrideWithValue(fakeRadarMap),
          radarSourceProvider.overrideWithValue(fake),
        ],
        child: localizedApp(
          Scaffold(
            body: RadarCard(stop: stop(), onAddPosition: () {}),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Aggiungi la posizione della tappa'), findsOneWidget);
    expect(fake.calls, 0);
  });

  testWidgets('pagina nascosta: l\'animazione si ferma, poi riparte', (
    tester,
  ) async {
    await pumpCard(tester, stop: florence);
    await tester.pump(warmStep);
    expect(frameText(tester), 'frame 1/3');

    await pumpCard(tester, stop: florence, ticking: false);
    await tester.pump(const Duration(seconds: 5));
    expect(frameText(tester), 'frame 1/3', reason: 'nascosta: ferma');

    await pumpCard(tester, stop: florence);
    await tester.pump(warmStep);
    expect(frameText(tester), 'frame 2/3', reason: 'di nuovo visibile');
  });

  testWidgets('primo giro a 1 s per fotogramma, poi 500 ms', (tester) async {
    await pumpCard(tester, stop: florence);

    expect(frameText(tester), 'frame 0/3');
    await tester.pump(step);
    expect(frameText(tester), 'frame 0/3', reason: 'riscaldamento: 1 s');
    await tester.pump(step);
    expect(frameText(tester), 'frame 1/3');
    await tester.pump(warmStep);
    expect(frameText(tester), 'frame 2/3');
    // Sull'ultimo resta 1,5 s, poi si ricomincia a passo normale.
    await tester.pump(const Duration(milliseconds: 1400));
    expect(frameText(tester), 'frame 2/3');
    await tester.pump(const Duration(milliseconds: 100));
    expect(frameText(tester), 'frame 0/3');
    await tester.pump(step);
    expect(frameText(tester), 'frame 1/3');
    await tester.pump(step);
    expect(frameText(tester), 'frame 2/3');
    await tester.pump(const Duration(milliseconds: 1400));
    expect(frameText(tester), 'frame 2/3');
    await tester.pump(const Duration(milliseconds: 100));
    expect(frameText(tester), 'frame 0/3');
  });

  testWidgets('mappa spostata su una zona nuova: un altro giro lento', (
    tester,
  ) async {
    await pumpCard(tester, stop: florence);
    await skipWarmUp(tester);

    await tester.tap(find.byKey(const Key('fake-radar-move')));
    await tester.pump(step);
    expect(frameText(tester), 'frame 0/3', reason: 'passo lento da subito');
    await tester.pump(step);
    expect(frameText(tester), 'frame 1/3');
    await tester.pump(warmStep);
    expect(frameText(tester), 'frame 2/3');
    await tester.pump(hold);
    expect(frameText(tester), 'frame 0/3');
    await tester.pump(step);
    expect(frameText(tester), 'frame 1/3', reason: 'di nuovo normale');
  });

  testWidgets('pausa ferma l\'avanzamento, riproduci lo fa ripartire', (
    tester,
  ) async {
    await pumpCard(tester, stop: florence);
    await skipWarmUp(tester);

    await tester.pump(step);
    expect(frameText(tester), 'frame 1/3');
    await tester.tap(find.byTooltip('Pausa'));
    await tester.pump(const Duration(seconds: 3));
    expect(frameText(tester), 'frame 1/3');

    await tester.tap(find.byTooltip('Riproduci'));
    await tester.pump(step);
    expect(frameText(tester), 'frame 2/3');
  });

  testWidgets('etichetta con l\'ora locale del fotogramma e crediti', (
    tester,
  ) async {
    await pumpCard(tester, stop: florence);

    expect(
      find.text('Radar pioggia · ${hhmm(frames.frames[0].time)}'),
      findsOneWidget,
    );
    await tester.pump(warmStep);
    expect(
      find.text('Radar pioggia · ${hhmm(frames.frames[1].time)}'),
      findsOneWidget,
    );
    expect(
      find.text('© RainViewer · © OpenFreeMap © OpenStreetMap'),
      findsOneWidget,
    );
    expect(find.text('−2 h'), findsOneWidget);
    expect(find.text('adesso'), findsOneWidget);
  });

  testWidgets('crediti interi anche su uno schermo largo 320 px', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpCard(tester, stop: florence);

    final credits = find.text('© RainViewer · © OpenFreeMap © OpenStreetMap');
    expect(credits, findsOneWidget);
    final text = tester.widget<Text>(credits);
    expect(text.overflow, isNot(TextOverflow.ellipsis));
    expect(text.maxLines, isNull);
    // Nessun errore di overflow durante il disegno.
    expect(tester.takeException(), isNull);
  });

  testWidgets('Apri in Windy apre il radar sulla tappa', (tester) async {
    await pumpCard(tester, stop: florence);

    await tester.tap(find.text('Apri in Windy'));
    expect(opened, [Uri.parse('https://www.windy.com/?radar,43.77,11.25,7')]);
  });

  testWidgets('errore della fonte: "Radar non disponibile", Windy resta', (
    tester,
  ) async {
    await pumpCard(
      tester,
      stop: florence,
      source: Stream.error(const RadarUnavailableException('rete')),
    );

    expect(find.text('Radar non disponibile'), findsOneWidget);
    expect(find.byKey(const Key('fake-radar-map')), findsNothing);
    await tester.tap(find.text('Apri in Windy'));
    expect(opened, hasLength(1));
  });

  testWidgets('in caricamento: mappa senza radar e indicatore', (tester) async {
    final pending = StreamController<RadarFrames>();
    addTearDown(pending.close);
    await pumpCard(tester, stop: florence, source: pending.stream);

    expect(frameText(tester), 'frame 0/0');
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('© OpenFreeMap © OpenStreetMap'), findsOneWidget);

    // Arrivati i dati l'animazione parte da sola (primo giro lento).
    pending.add(frames);
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsNothing);
    await tester.pump(warmStep);
    expect(frameText(tester), 'frame 1/3');
  });

  testWidgets('aggiornamento con meno fotogrammi: si riparte da 0', (
    tester,
  ) async {
    final source = StreamController<RadarFrames>();
    addTearDown(source.close);
    await pumpCard(tester, stop: florence, source: source.stream);
    source.add(frames);
    await tester.pump();
    await tester.pump(warmStep);
    await tester.pump(warmStep);
    expect(frameText(tester), 'frame 2/3');

    source.add(framesFrom([50, 60]));
    // Riverpod avvisa gli ascoltatori al fotogramma successivo: due pump.
    await tester.pump();
    await tester.pump();
    expect(frameText(tester), 'frame 0/2');
    expect(tester.takeException(), isNull);
    // Elenco nuovo: di nuovo un giro lento.
    await tester.pump(warmStep);
    expect(frameText(tester), 'frame 1/2');
  });

  testWidgets('un solo fotogramma: niente animazione, pulsante spento', (
    tester,
  ) async {
    await pumpCard(
      tester,
      stop: florence,
      source: Stream.value(framesFrom([60])),
    );

    expect(frameText(tester), 'frame 0/1');
    final button = tester.widget<IconButton>(
      find.ancestor(
        of: find.byIcon(Icons.pause_outlined),
        matching: find.byType(IconButton),
      ),
    );
    expect(button.onPressed, isNull);
    await tester.pump(const Duration(seconds: 5));
    expect(frameText(tester), 'frame 0/1');
  });

  group('gesti sulla mappa dentro una pagina che scorre', () {
    final scroll = ScrollController();

    /// Una pagina lunga con, in cima, un riquadro che usa il riconoscitore
    /// a due dita come la mappa vera.
    Future<void> pumpPage(WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: ListView(
            controller: scroll,
            children: [
              RawGestureDetector(
                gestures: {
                  TwoFingerGestureRecognizer:
                      GestureRecognizerFactoryWithHandlers<
                        TwoFingerGestureRecognizer
                      >(TwoFingerGestureRecognizer.new, (_) {}),
                },
                child: const SizedBox(
                  key: Key('map-area'),
                  height: 200,
                  child: ColoredBox(color: Color(0xFFCCDDEE)),
                ),
              ),
              const SizedBox(height: 2000),
            ],
          ),
        ),
      );
    }

    testWidgets('un dito fa scorrere la pagina', (tester) async {
      await pumpPage(tester);
      await tester.drag(
        find.byKey(const Key('map-area')),
        const Offset(0, -100),
      );
      await tester.pump();
      expect(scroll.offset, greaterThan(0));
    });

    testWidgets('due dita vanno alla mappa, la pagina resta ferma', (
      tester,
    ) async {
      await pumpPage(tester);
      final center = tester.getCenter(find.byKey(const Key('map-area')));
      final a = await tester.startGesture(center - const Offset(30, 0));
      final b = await tester.startGesture(
        center + const Offset(30, 0),
        pointer: 2,
      );
      for (var i = 0; i < 5; i++) {
        await a.moveBy(const Offset(0, -20));
        await b.moveBy(const Offset(0, -20));
        await tester.pump();
      }
      await a.up();
      await b.up();
      await tester.pump();
      expect(scroll.offset, 0);
    });
  });
}
