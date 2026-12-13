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

/// Mappa del radar finta: mostra il fotogramma scelto e quanti ce ne sono.
Widget fakeRadarMap(BuildContext context, RadarMapSpec spec) => Container(
  key: const Key('fake-radar-map'),
  child: Text('frame ${spec.frameIndex}/${spec.frames.length}'),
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

/// Tre fotogrammi alle 9:40, 9:50 e 10:00 UTC.
final frames = RadarFrames(
  frames: [
    for (final minute in [40, 50, 60])
      RadarFrame(
        time: DateTime.utc(2026, 12, 13, 9).add(Duration(minutes: minute)),
        tileUrlTemplate: 'https://tiles.example/$minute/{z}/{x}/{y}.png',
      ),
  ],
  maxZoom: 7,
  attribution: '© RainViewer',
);

String hhmm(DateTime utc) => DateFormat('HH:mm').format(utc.toLocal());

void main() {
  late List<Uri> opened;

  setUp(() => opened = []);

  Future<void> pumpCard(
    WidgetTester tester, {
    required Stop stop,
    Stream<RadarFrames>? source,
    VoidCallback? onAddPosition,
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
                RadarCard(stop: stop, onAddPosition: onAddPosition ?? () {}),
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

  testWidgets('senza posizione: invito ad aggiungerla', (tester) async {
    var calls = 0;
    await pumpCard(tester, stop: stop(), onAddPosition: () => calls++);

    expect(find.byKey(const Key('fake-radar-map')), findsNothing);
    await tester.tap(find.text('Aggiungi la posizione della tappa'));
    expect(calls, 1);
  });

  testWidgets('animazione: 500 ms a fotogramma, 1,5 s sull\'ultimo', (
    tester,
  ) async {
    await pumpCard(tester, stop: stop(lat: 43.77, lng: 11.25));

    expect(frameText(tester), 'frame 0/3');
    await tester.pump(const Duration(milliseconds: 500));
    expect(frameText(tester), 'frame 1/3');
    await tester.pump(const Duration(milliseconds: 500));
    expect(frameText(tester), 'frame 2/3');
    // Sull'ultimo resta 1,5 s.
    await tester.pump(const Duration(milliseconds: 1400));
    expect(frameText(tester), 'frame 2/3');
    await tester.pump(const Duration(milliseconds: 100));
    expect(frameText(tester), 'frame 0/3');
  });

  testWidgets('pausa ferma l\'avanzamento, riproduci lo fa ripartire', (
    tester,
  ) async {
    await pumpCard(tester, stop: stop(lat: 43.77, lng: 11.25));

    await tester.pump(const Duration(milliseconds: 500));
    expect(frameText(tester), 'frame 1/3');
    await tester.tap(find.byTooltip('Pausa'));
    await tester.pump(const Duration(seconds: 3));
    expect(frameText(tester), 'frame 1/3');

    await tester.tap(find.byTooltip('Riproduci'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(frameText(tester), 'frame 2/3');
  });

  testWidgets('etichetta con l\'ora locale del fotogramma e attribuzione', (
    tester,
  ) async {
    await pumpCard(tester, stop: stop(lat: 43.77, lng: 11.25));

    expect(
      find.text('Radar pioggia · ${hhmm(frames.frames[0].time)}'),
      findsOneWidget,
    );
    await tester.pump(const Duration(milliseconds: 500));
    expect(
      find.text('Radar pioggia · ${hhmm(frames.frames[1].time)}'),
      findsOneWidget,
    );
    expect(find.text('© RainViewer'), findsOneWidget);
    expect(find.text('−2 h'), findsOneWidget);
    expect(find.text('adesso'), findsOneWidget);
  });

  testWidgets('Apri in Windy apre il radar sulla tappa', (tester) async {
    await pumpCard(tester, stop: stop(lat: 43.77, lng: 11.25));

    await tester.tap(find.text('Apri in Windy'));
    expect(opened, [Uri.parse('https://www.windy.com/?radar,43.77,11.25,7')]);
  });

  testWidgets('errore della fonte: "Radar non disponibile", Windy resta', (
    tester,
  ) async {
    await pumpCard(
      tester,
      stop: stop(lat: 43.77, lng: 11.25),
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
    await pumpCard(
      tester,
      stop: stop(lat: 43.77, lng: 11.25),
      source: pending.stream,
    );

    expect(frameText(tester), 'frame 0/0');
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    // Arrivati i dati l'animazione parte da sola.
    pending.add(frames);
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsNothing);
    await tester.pump(const Duration(milliseconds: 500));
    expect(frameText(tester), 'frame 1/3');
  });
}
