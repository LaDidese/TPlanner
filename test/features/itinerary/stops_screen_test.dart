import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/features/itinerary/data/itinerary_repository.dart';
import 'package:tplanner/features/itinerary/ui/stops_screen.dart';
import 'package:tplanner/features/trips/data/trip_providers.dart';

import '../../helpers/localized_app.dart';
import '../../helpers/settle.dart';

void main() {
  late AppDatabase db;

  Future<void> pumpStops(
    WidgetTester tester, {
    List<(String, int, int)> stops = const [],
  }) async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    db = AppDatabase(NativeDatabase.memory());
    final repo = ItineraryRepository(db);
    for (final (name, arrival, departure) in stops) {
      await tester.runAsync(
        () => repo.createStop(
          tripId: 'trip-1',
          name: name,
          arrivalDate: DateTime(2027, 5, arrival),
          departureDate: DateTime(2027, 5, departure),
        ),
      );
    }
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: localizedApp(const StopsScreen(tripId: 'trip-1')),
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
}
