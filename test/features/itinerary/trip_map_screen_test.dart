import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/core/widgets/round_back_button.dart';
import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/core/map/trip_map.dart';
import 'package:tplanner/features/itinerary/data/itinerary_providers.dart';
import 'package:tplanner/features/itinerary/ui/stop_colors.dart';
import 'package:tplanner/features/itinerary/ui/trip_map_screen.dart';
import 'package:tplanner/l10n/app_localizations.dart';

import '../../helpers/fake_map.dart';
import '../../helpers/localized_app.dart';

Stop _stop(
  String id,
  String name,
  int arrival,
  int departure, {
  double? lat,
  double? lng,
}) {
  final now = DateTime.utc(2027, 1, 1);
  return Stop(
    id: id,
    createdAt: now,
    updatedAt: now,
    tripId: 'trip-1',
    name: name,
    arrivalDate: DateTime.utc(2027, 5, arrival),
    departureDate: DateTime.utc(2027, 5, departure),
    notes: '',
    lat: lat,
    lng: lng,
  );
}

void main() {
  final a = _stop('a', 'Sendai', 13, 15, lat: 38.26, lng: 140.87);
  final b = _stop('b', 'Senza posto', 15, 16);
  final c = _stop('c', 'Aomori', 16, 17, lat: 40.82, lng: 140.74);

  // Apre la pagina da un pulsante e salva il risultato del push.
  Future<Future<TripMapResult?> Function()> pump(
    WidgetTester tester, {
    Stream<List<Stop>>? stream,
    Set<String> withDays = const {'a', 'c'},
  }) async {
    final holder = <TripMapResult?>[];
    var done = false;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          tripMapProvider.overrideWithValue(fakeTripMapBuilder),
          stopsProvider('trip-1')
              .overrideWith((ref) => stream ?? Stream.value([a, b, c])),
        ],
        child: localizedApp(
          Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                final r = await Navigator.of(context).push<TripMapResult>(
                  MaterialPageRoute(
                    builder: (_) => TripMapScreen(
                      tripId: 'trip-1',
                      stopsWithDays: withDays,
                    ),
                  ),
                );
                holder.add(r);
                done = true;
              },
              child: const Text('apri'),
            ),
          ),
        ),
      ),
    );
    return () async {
      expect(done, isTrue);
      return holder.single;
    };
  }

  Future<void> open(WidgetTester tester) async {
    await tester.pump();
    await tester.tap(find.text('apri'));
    await tester.pumpAndSettle();
  }

  testWidgets('tripMapStopsOf: numeri, mancanti e colori', (tester) async {
    const colors = ColorScheme.light();
    final r = tripMapStopsOf([a, b, c], colors);
    expect(r.stops.map((s) => s.number), [1, 3]);
    expect(r.missing, 1);
    expect(r.stops[0].color, stopColorIn(colors, a, [a, b, c]));
    expect(r.stops[1].color, stopColorIn(colors, c, [a, b, c]));
  });

  testWidgets('tripMapStopsOf: testo leggibile in tema scuro', (tester) async {
    final dark = ColorScheme.fromSeed(
      seedColor: const Color(0xFF3366CC),
      brightness: Brightness.dark,
    );
    final r = tripMapStopsOf([a, b, c], dark);
    for (final s in r.stops) {
      // Sfondo chiaro: il testo deve essere scuro, non bianco.
      expect(s.textColor, isNot(Colors.white));
      expect(ThemeData.estimateBrightnessForColor(s.color), Brightness.light);
      expect(s.textColor, Colors.black);
    }
    // Tema chiaro con primario scuro: testo bianco.
    final light = ColorScheme.fromSeed(seedColor: const Color(0xFF3366CC));
    final lr = tripMapStopsOf([a, b, c], light);
    expect(lr.stops.first.color, light.primary);
    expect(lr.stops.first.textColor, Colors.white);
  });

  testWidgets('avviso tappe senza posizione apre l\'elenco', (tester) async {
    final result = await pump(tester);
    await open(tester);
    expect(find.text('1 tappa senza posizione'), findsOneWidget);
    await tester.tap(find.text('1 tappa senza posizione'));
    await tester.pumpAndSettle();
    final r = await result();
    expect(r?.openStops, isTrue);
  });

  testWidgets('senza tappe posizionate mostra il messaggio', (tester) async {
    await pump(tester, stream: Stream.value([b]));
    await open(tester);
    expect(
      find.text('Aggiungi la posizione alle tappe per vederle sulla mappa'),
      findsOneWidget,
    );
    expect(find.textContaining('senza posizione'), findsNothing);
  });

  testWidgets('tocco su una tappa mostra la scheda e Giorni', (tester) async {
    final result = await pump(tester);
    await open(tester);
    await tester.tap(find.byKey(const Key('fake-stop-a')));
    await tester.pump();
    expect(find.text('Sendai'), findsOneWidget);
    expect(find.textContaining('2 notti'), findsOneWidget);
    expect(find.text('Giorni'), findsOneWidget);
    await tester.tap(find.text('Giorni'));
    await tester.pumpAndSettle();
    final r = await result();
    expect(r?.stopId, 'a');
    expect(r?.openStops, isFalse);
  });

  testWidgets('tocco sulla mappa chiude la scheda', (tester) async {
    await pump(tester);
    await open(tester);
    await tester.tap(find.byKey(const Key('fake-stop-a')));
    await tester.pump();
    expect(find.text('Sendai'), findsOneWidget);
    await tester.tap(find.byKey(const Key('fake-trip-map-tap')));
    await tester.pump();
    expect(find.text('Sendai'), findsNothing);
  });

  testWidgets('senza giorni la scheda non ha Giorni', (tester) async {
    await pump(tester, withDays: const {'c'});
    await open(tester);
    await tester.tap(find.byKey(const Key('fake-stop-a')));
    await tester.pump();
    expect(find.text('Sendai'), findsOneWidget);
    expect(find.text('Giorni'), findsNothing);
  });

  testWidgets('Centra sulle tappe incrementa la richiesta', (tester) async {
    await pump(tester);
    await open(tester);
    expect(find.text('fit 0'), findsOneWidget);
    await tester.tap(find.byTooltip('Centra sulle tappe'));
    await tester.pump();
    expect(find.text('fit 1'), findsOneWidget);
  });

  testWidgets('errore: messaggio e niente caricamento', (tester) async {
    await pump(tester, stream: Stream.error(Exception('x')));
    await open(tester);
    expect(find.text('Impossibile caricare le tappe'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('la X chiude con risultato null', (tester) async {
    final result = await pump(tester);
    await open(tester);
    await tester.tap(find.byType(RoundBackButton));
    await tester.pumpAndSettle();
    expect(await result(), isNull);
  });

  group('colore della linea', () {
    // Monta la pagina col tema dato e salva l'ultima spec passata alla mappa.
    Future<TripMapSpec> lastSpec(WidgetTester tester, ThemeData theme) async {
      TripMapSpec? captured;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            tripMapProvider.overrideWithValue((context, spec) {
              captured = spec;
              return fakeTripMapBuilder(context, spec);
            }),
            stopsProvider('trip-1').overrideWith((ref) => Stream.value([a, c])),
          ],
          child: MaterialApp(
            theme: theme,
            locale: const Locale('it'),
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            home: const TripMapScreen(tripId: 'trip-1', stopsWithDays: {}),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return captured!;
    }

    testWidgets('tema chiaro: colore primario', (tester) async {
      final theme = ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF3366CC)),
      );
      final spec = await lastSpec(tester, theme);
      expect(spec.lineColor, theme.colorScheme.primary);
    });

    testWidgets('tema scuro: inversePrimary, più scuro', (tester) async {
      final theme = ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF3366CC),
          brightness: Brightness.dark,
        ),
      );
      final spec = await lastSpec(tester, theme);
      expect(spec.lineColor, theme.colorScheme.inversePrimary);
      expect(spec.lineColor, isNot(theme.colorScheme.primary));
    });
  });
}
