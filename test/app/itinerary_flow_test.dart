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
import 'package:tplanner/features/itinerary/ui/item_form_screen.dart';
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
    // Oggi (data vera del computer) non è nel viaggio: niente "Vai a oggi".
    expect(find.text('Vai a oggi'), findsNothing);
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
    expect(find.text('Vai a oggi'), findsOneWidget);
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

  testWidgets('dalla card apre il giorno e ci crea una voce', (tester) async {
    await openItinerary(tester);

    await tester.tap(find.text('Giorno 2'));
    await settle(tester);
    expect(
      appRouter.routerDelegate.currentConfiguration.uri.path,
      '/trips/$tripId/itinerary/days/2027-05-14',
    );
    expect(find.text('Giorno 2 di 3 · Senza tappa'), findsOneWidget);

    // "Nuova voce" del dettaglio: preseleziona il giorno.
    await tester.tap(find.text('Nuova voce').hitTestable());
    await settle(tester);
    // Il modulo si apre sopra il giorno ("push"), con il giorno scelto.
    final form = tester.widget<ItemFormScreen>(find.byType(ItemFormScreen));
    expect(form.initialDate, DateTime.utc(2027, 5, 14));
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Titolo'),
      'Galleria degli Uffizi',
    );
    await tester.tap(
      find.descendant(of: find.byType(AppBar), matching: find.text('Salva')),
    );
    await settle(tester);

    // Salvato, si torna al dettaglio del giorno, che mostra la voce.
    expect(
      appRouter.routerDelegate.currentConfiguration.uri.path,
      '/trips/$tripId/itinerary/days/2027-05-14',
    );
    expect(find.text('Galleria degli Uffizi').hitTestable(), findsOneWidget);

    // Tornando all'elenco, la card del Giorno 2 conta la voce.
    await tester.tap(find.byType(BackButton).hitTestable());
    await settle(tester);
    expect(find.text('1 voce'), findsOneWidget);
    expect(find.text('Nessun programma'), findsNWidgets(2));
    await closeDatabase(tester, db.close);
  });

  testWidgets('la card mostra due voci in anteprima e quante ne restano', (
    tester,
  ) async {
    await openItinerary(
      tester,
      prepare: (repo) async {
        for (final (title, minutes) in [
          ('Duomo', 540),
          ('Uffizi', 600),
          ('Cena', 1200),
        ]) {
          await repo.createItem(
            tripId: tripId,
            date: DateTime(2027, 5, 13),
            startMinutes: minutes,
            kind: ItemKind.activity,
            title: title,
          );
        }
      },
    );

    expect(find.text('3 voci'), findsOneWidget);
    expect(find.text('Duomo'), findsOneWidget);
    expect(find.text('Uffizi'), findsOneWidget);
    expect(find.text('Cena'), findsNothing);
    expect(find.text('+1 altra'), findsOneWidget);
    await closeDatabase(tester, db.close);
  });

  testWidgets('nel dettaglio si cambia giorno con le frecce e con lo swipe', (
    tester,
  ) async {
    await openItinerary(tester);
    await tester.tap(find.text('Giorno 1'));
    await settle(tester);
    expect(find.text('Giorno 1 di 3 · Senza tappa'), findsOneWidget);

    await tester.tap(find.byTooltip('Giorno successivo'));
    await settle(tester);
    expect(find.text('Giorno 2 di 3 · Senza tappa'), findsOneWidget);

    // Trascino la pagina verso sinistra: giorno dopo.
    await tester.drag(find.byType(PageView), const Offset(-300, 0));
    await settle(tester);
    expect(find.text('Giorno 3 di 3 · Senza tappa'), findsOneWidget);

    await tester.tap(find.byTooltip('Giorno precedente'));
    await settle(tester);
    expect(find.text('Giorno 2 di 3 · Senza tappa'), findsOneWidget);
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

    // Nella card: le due voci in anteprima, l'orario 00:00 conta.
    expect(find.text('00:00'), findsOneWidget);
    await tester.tap(find.text('Giorno 1'));
    await settle(tester);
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
