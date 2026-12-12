import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/core/utils/clock.dart';
import 'package:tplanner/features/trips/data/trip_providers.dart';
import 'package:tplanner/features/trips/data/trip_repository.dart';
import 'package:tplanner/features/trips/ui/trips_list_screen.dart';

import '../../helpers/localized_app.dart';
import '../../helpers/settle.dart';

void main() {
  late AppDatabase db;

  Future<void> pumpList(
    WidgetTester tester, {
    required DateTime today,
    List<(String, DateTime, DateTime)> trips = const [],
  }) async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    db = AppDatabase(NativeDatabase.memory());
    final repo = TripRepository(db);
    for (final (title, start, end) in trips) {
      await tester.runAsync(
        () => repo.createTrip(
          title: title,
          destination: '',
          startDate: start,
          endDate: end,
          timeZone: 'Europe/Rome',
          baseCurrency: 'EUR',
          defaultCategoryNames: const [],
        ),
      );
    }
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          clockProvider.overrideWithValue(() => today),
        ],
        child: localizedApp(const TripsListScreen()),
      ),
    );
    await settle(tester);
  }

  testWidgets('divide i viaggi tra In arrivo e Passati', (tester) async {
    await pumpList(
      tester,
      today: DateTime(2026, 12, 8),
      trips: [
        ('Vecchio', DateTime(2025, 1, 1), DateTime(2025, 1, 5)),
        ('Toscana', DateTime(2027, 5, 13), DateTime(2027, 5, 17)),
        ('Tohoku', DateTime(2026, 12, 25), DateTime(2027, 1, 7)),
      ],
    );

    expect(find.text('In arrivo'), findsOneWidget);
    expect(find.text('Passati'), findsOneWidget);
    // Il più vicino è in evidenza, con i giorni che mancano e la durata.
    expect(find.text('Fra 17 giorni'), findsOneWidget);
    expect(find.textContaining('14 giorni'), findsOneWidget);
    // Ordine: Tohoku, Toscana, poi i passati.
    final y = [
      'Tohoku',
      'Toscana',
      'Vecchio',
    ].map((t) => tester.getTopLeft(find.text(t)).dy).toList();
    expect(y[0] < y[1] && y[1] < y[2], isTrue);
    await closeDatabase(tester, db.close);
  });

  testWidgets('un viaggio in corso mostra il giorno', (tester) async {
    await pumpList(
      tester,
      today: DateTime(2027, 5, 15),
      trips: [('Toscana', DateTime(2027, 5, 13), DateTime(2027, 5, 17))],
    );

    expect(find.text('In corso · giorno 3'), findsOneWidget);
    expect(find.text('Passati'), findsNothing);
    await closeDatabase(tester, db.close);
  });

  testWidgets('il giorno prima dice Domani', (tester) async {
    await pumpList(
      tester,
      today: DateTime(2027, 5, 12),
      trips: [('Toscana', DateTime(2027, 5, 13), DateTime(2027, 5, 17))],
    );

    expect(find.text('Domani'), findsOneWidget);
    await closeDatabase(tester, db.close);
  });
}
