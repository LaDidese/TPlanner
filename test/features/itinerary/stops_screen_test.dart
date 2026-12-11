import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/core/map/geo_point.dart';
import 'package:tplanner/features/itinerary/data/itinerary_repository.dart';
import 'package:tplanner/features/itinerary/ui/stops_screen.dart';
import 'package:tplanner/features/trips/data/trip_providers.dart';
import 'package:tplanner/features/trips/data/trip_repository.dart';

import '../../helpers/localized_app.dart';
import '../../helpers/settle.dart';

void main() {
  late AppDatabase db;

  Future<void> pumpStops(
    WidgetTester tester, {
    List<(String, int, int)> stops = const [],
    bool withTrip = false,
    Set<String> positioned = const {},
  }) async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    db = AppDatabase(NativeDatabase.memory());
    final repo = ItineraryRepository(db);
    var tripId = 'trip-1';
    if (withTrip) {
      // Viaggio dal 13 al 17 maggio 2027 (5 giorni).
      tripId = (await tester.runAsync(
        () => TripRepository(db).createTrip(
          title: 'Toscana',
          destination: '',
          startDate: DateTime(2027, 5, 13),
          endDate: DateTime(2027, 5, 17),
          timeZone: 'Europe/Rome',
          baseCurrency: 'EUR',
          defaultCategoryNames: const [],
        ),
      ))!;
    }
    for (final (name, arrival, departure) in stops) {
      await tester.runAsync(
        () => repo.createStop(
          tripId: tripId,
          name: name,
          arrivalDate: DateTime(2027, 5, arrival),
          departureDate: DateTime(2027, 5, departure),
          position: positioned.contains(name)
              ? const GeoPoint(43.77, 11.25)
              : null,
        ),
      );
    }
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: localizedApp(StopsScreen(tripId: tripId)),
      ),
    );
    await settle(tester);
  }

  testWidgets('senza tappe mostra il messaggio e il pulsante', (tester) async {
    await pumpStops(tester);

    expect(
      find.text('Nessuna tappa.\nAggiungi le città o le zone del viaggio.'),
      findsOneWidget,
    );
    expect(find.text('Nuova tappa'), findsOneWidget);
    await closeDatabase(tester, db.close);
  });

  testWidgets('elenca le tappe in ordine di arrivo', (tester) async {
    await pumpStops(tester, stops: [('Siena', 16, 17), ('Firenze', 13, 15)]);

    final firenze = tester.getTopLeft(find.text('Firenze'));
    final siena = tester.getTopLeft(find.text('Siena'));
    expect(firenze.dy, lessThan(siena.dy));
    await closeDatabase(tester, db.close);
  });

  testWidgets('numera le tappe, conta le notti e mostra la copertura', (
    tester,
  ) async {
    await pumpStops(
      tester,
      withTrip: true,
      stops: [('Firenze', 13, 15), ('Siena', 15, 16)],
    );

    expect(find.text('Copertura del viaggio'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.textContaining('2 notti'), findsOneWidget);
    expect(find.textContaining('1 notte'), findsOneWidget);
    // Come nell'Itinerario, il giorno di partenza (16) resta a Siena:
    // solo il 17 maggio non ha una tappa.
    expect(find.textContaining('1 giorno senza tappa.'), findsOneWidget);
    await closeDatabase(tester, db.close);
  });

  testWidgets('una tappa senza posizione lo dice', (tester) async {
    await pumpStops(
      tester,
      stops: [('Firenze', 13, 15), ('Siena', 15, 16)],
      positioned: {'Firenze'},
    );

    expect(find.text('Posizione da aggiungere'), findsOneWidget);
    final siena = find.ancestor(
      of: find.text('Siena'),
      matching: find.byType(ListTile),
    );
    expect(
      find.descendant(
        of: siena,
        matching: find.text('Posizione da aggiungere'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: siena,
        matching: find.byIcon(Icons.location_off_outlined),
      ),
      findsOneWidget,
    );
    await closeDatabase(tester, db.close);
  });
}
