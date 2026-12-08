import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/app/app.dart';
import 'package:tplanner/app/router.dart';
import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/core/utils/clock.dart';
import 'package:tplanner/features/itinerary/data/itinerary_items_table.dart';
import 'package:tplanner/features/itinerary/data/itinerary_repository.dart';
import 'package:tplanner/features/itinerary/ui/itinerary_screen.dart';
import 'package:tplanner/features/trips/data/trip_providers.dart';
import 'package:tplanner/features/trips/data/trip_repository.dart';

import '../helpers/settle.dart';

void main() {
  late AppDatabase db;
  late String tripId;

  /// Avvia l'app vera con un viaggio dal 13 al 15 maggio 2027
  /// e apre la scheda Itinerario. [prepare] può aggiungere dati prima.
  Future<void> openItinerary(
    WidgetTester tester, {
    Future<void> Function(ItineraryRepository repo)? prepare,
    DateTime? today,
  }) async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    db = AppDatabase(NativeDatabase.memory());
    tripId = (await tester.runAsync(
      () => TripRepository(db).createTrip(
        title: 'Toscana',
        destination: 'Italia',
        startDate: DateTime(2027, 5, 13),
        endDate: DateTime(2027, 5, 15),
        timeZone: 'Europe/Rome',
        baseCurrency: 'EUR',
      ),
    ))!;
    if (prepare != null) {
      await tester.runAsync(() => prepare(ItineraryRepository(db)));
    }

    // Schermo alto come un telefono, così i tre giorni stanno tutti
    // nella pagina.
    tester.view.physicalSize = const Size(1200, 2600);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          if (today != null) clockProvider.overrideWithValue(() => today),
        ],
        child: const TPlannerApp(),
      ),
    );
    appRouter.go('/trips/$tripId/itinerary');
    await settle(tester);
  }

  testWidgets('mostra tutti i giorni, Senza tappa e Nessun programma', (
    tester,
  ) async {
    await openItinerary(tester);

    expect(find.textContaining('Giorno 1'), findsOneWidget);
    expect(find.textContaining('Giorno 3'), findsOneWidget);
    expect(find.text('Senza tappa'), findsOneWidget);
    expect(find.text('Nessun programma'), findsNWidgets(3));
    expect(find.text('Vai al giorno'), findsOneWidget);
    expect(find.text('Tappe'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await closeDatabase(tester, db.close);
  });

  testWidgets('la tappa mostra le notti e oggi ha la sua etichetta', (
    tester,
  ) async {
    await openItinerary(
      tester,
      today: DateTime(2027, 5, 14, 9),
      prepare: (repo) => repo.createStop(
        tripId: tripId,
        name: 'Firenze',
        arrivalDate: DateTime(2027, 5, 13),
        departureDate: DateTime(2027, 5, 15),
      ),
    );

    expect(find.textContaining('2 notti'), findsOneWidget);
    // L'etichetta "Oggi" sta nella riga del Giorno 2.
    final today = find.descendant(
      of: find.byType(ItineraryScreen),
      matching: find.text('Oggi'),
    );
    expect(
      tester.getCenter(today).dy,
      moreOrLessEquals(
        tester.getCenter(find.textContaining('Giorno 2')).dy,
        epsilon: 8,
      ),
    );
    await closeDatabase(tester, db.close);
  });

  testWidgets('crea una voce dal + del giorno e la vede nel giorno giusto', (
    tester,
  ) async {
    await openItinerary(tester);

    // Il "+" del Giorno 2.
    await tester.tap(find.byTooltip('Aggiungi a questo giorno').at(1));
    await settle(tester);
    expect(
      appRouter.routerDelegate.currentConfiguration.uri.toString(),
      '/trips/$tripId/itinerary/items/new?date=2027-05-14',
    );

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Titolo'),
      'Galleria degli Uffizi',
    );
    await tester.tap(
      find.descendant(of: find.byType(AppBar), matching: find.text('Salva')),
    );
    await settle(tester);

    expect(
      appRouter.routerDelegate.currentConfiguration.uri.path,
      '/trips/$tripId/itinerary',
    );
    expect(find.text('Galleria degli Uffizi'), findsOneWidget);
    // Il giorno 2 non è più vuoto; gli altri due sì.
    expect(find.text('Nessun programma'), findsNWidgets(2));
    final day2 = tester.getTopLeft(find.textContaining('Giorno 2'));
    final day3 = tester.getTopLeft(find.textContaining('Giorno 3'));
    final item = tester.getTopLeft(find.text('Galleria degli Uffizi'));
    expect(item.dy, greaterThan(day2.dy));
    expect(item.dy, lessThan(day3.dy));
    await closeDatabase(tester, db.close);
  });

  testWidgets('una tappa raggruppa i suoi giorni', (tester) async {
    await openItinerary(
      tester,
      prepare: (repo) => repo.createStop(
        tripId: tripId,
        name: 'Firenze',
        arrivalDate: DateTime(2027, 5, 13),
        departureDate: DateTime(2027, 5, 14),
      ),
    );

    expect(find.text('Firenze'), findsOneWidget);
    expect(find.text('Senza tappa'), findsOneWidget);
    final firenze = tester.getTopLeft(find.text('Firenze'));
    final noStop = tester.getTopLeft(find.text('Senza tappa'));
    final day3 = tester.getTopLeft(find.textContaining('Giorno 3'));
    expect(firenze.dy, lessThan(noStop.dy));
    expect(noStop.dy, lessThan(day3.dy));
    await closeDatabase(tester, db.close);
  });

  testWidgets('voci con e senza orario: Da fare in giornata', (tester) async {
    await openItinerary(
      tester,
      prepare: (repo) async {
        await repo.createItem(
          tripId: tripId,
          date: DateTime(2027, 5, 13),
          startMinutes: 0,
          kind: ItemKind.transport,
          title: 'Treno notturno',
        );
        await repo.createItem(
          tripId: tripId,
          date: DateTime(2027, 5, 13),
          kind: ItemKind.activity,
          title: 'Gelato',
        );
      },
    );

    expect(find.text('00:00'), findsOneWidget);
    expect(find.text('Da fare in giornata'), findsOneWidget);
    final untimedLabel = tester.getTopLeft(find.text('Da fare in giornata'));
    expect(
      tester.getTopLeft(find.text('Treno notturno')).dy,
      lessThan(untimedLabel.dy),
    );
    expect(
      tester.getTopLeft(find.text('Gelato')).dy,
      greaterThan(untimedLabel.dy),
    );
    await closeDatabase(tester, db.close);
  });

  testWidgets('il pulsante Tappe apre l\'elenco delle tappe', (tester) async {
    await openItinerary(tester);

    await tester.tap(find.text('Tappe'));
    await settle(tester);

    expect(
      appRouter.routerDelegate.currentConfiguration.uri.path,
      '/trips/$tripId/itinerary/stops',
    );
    expect(
      find.text('Nessuna tappa.\nAggiungi le città o le zone del viaggio.'),
      findsOneWidget,
    );
    await closeDatabase(tester, db.close);
  });
}
