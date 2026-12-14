import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/core/widgets/round_back_button.dart';
import 'package:tplanner/app/app.dart';
import 'package:tplanner/app/router.dart';
import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/core/map/geo_point.dart';
import 'package:tplanner/core/map/trip_map.dart';
import 'package:tplanner/core/utils/clock.dart';
import 'package:tplanner/features/itinerary/ui/stop_form_screen.dart';
import 'package:tplanner/features/itinerary/data/itinerary_items_table.dart';
import 'package:tplanner/features/itinerary/data/itinerary_repository.dart';
import 'package:tplanner/features/itinerary/ui/item_form_screen.dart';
import 'package:tplanner/features/itinerary/ui/itinerary_screen.dart';
import 'package:tplanner/features/trips/data/trip_providers.dart';
import 'package:tplanner/features/trips/data/trip_repository.dart';

import '../helpers/fake_map.dart';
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
    int lastDay = 15,
  }) async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    db = AppDatabase(NativeDatabase.memory());
    tripId = (await tester.runAsync(
      () => TripRepository(db).createTrip(
        title: 'Toscana',
        destination: 'Italia',
        startDate: DateTime(2027, 5, 13),
        endDate: DateTime(2027, 5, lastDay),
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
          tripMapProvider.overrideWithValue(fakeTripMapBuilder),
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
    // "Vai al giorno" invece c'è sempre, anche prima di partire.
    expect(find.byTooltip('Vai al giorno'), findsOneWidget);
    // "Tappe" è un pulsante a icona: il testo è il suo tooltip.
    expect(find.byTooltip('Tappe'), findsOneWidget);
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
    // Durante il viaggio ci sono tutti e due.
    expect(find.text('Vai a oggi'), findsOneWidget);
    expect(find.byTooltip('Vai al giorno'), findsOneWidget);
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
    await tester.tap(find.byType(RoundBackButton).hitTestable());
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

    await tester.tap(find.byTooltip('Tappe'));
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

  testWidgets('Vai al giorno: calendario limitato al viaggio, scorre fin lì', (
    tester,
  ) async {
    // Viaggio dal 13 al 31 maggio: 19 giorni, non stanno in una pagina.
    await openItinerary(tester, lastDay: 31);
    expect(find.text('Giorno 18').hitTestable(), findsNothing);

    await tester.tap(find.byTooltip('Vai al giorno'));
    await tester.pumpAndSettle();

    // Il calendario va solo dal primo all'ultimo giorno del viaggio.
    final picker = tester.widget<DatePickerDialog>(
      find.byType(DatePickerDialog),
    );
    expect(picker.firstDate, DateTime(2027, 5, 13));
    expect(picker.lastDate, DateTime(2027, 5, 31));

    await tester.tap(
      find.descendant(
        of: find.byType(DatePickerDialog),
        matching: find.text('30'),
      ),
    );
    await tester.tap(find.text('OK'));
    await settle(tester);

    expect(find.text('Giorno 18').hitTestable(), findsOneWidget);
    await closeDatabase(tester, db.close);
  });

  testWidgets('il mappamondo apre la mappa e la X riporta all\'Itinerario', (
    tester,
  ) async {
    await openItinerary(
      tester,
      prepare: (repo) => repo.createStop(
        tripId: tripId,
        name: 'Firenze',
        arrivalDate: DateTime(2027, 5, 13),
        departureDate: DateTime(2027, 5, 15),
        position: const GeoPoint(43.77, 11.25),
      ),
    );

    await tester.tap(find.byTooltip('Mappa del viaggio'));
    await settle(tester);
    expect(find.byKey(const Key('fake-trip-map')), findsOneWidget);
    expect(find.text('Mappa del viaggio'), findsWidgets);

    // La X tonda della mappa (sotto resta visibile l'indietro del viaggio).
    await tester.tap(find.widgetWithIcon(RoundBackButton, Icons.close));
    await settle(tester);
    expect(find.byKey(const Key('fake-trip-map')), findsNothing);
    expect(find.byType(ItineraryScreen), findsOneWidget);
    await closeDatabase(tester, db.close);
  });

  testWidgets('dalla mappa "Giorni" scorre al primo giorno della tappa', (
    tester,
  ) async {
    late String stopId;
    await openItinerary(
      tester,
      lastDay: 31,
      prepare: (repo) async {
        stopId = await repo.createStop(
          tripId: tripId,
          name: 'Siena',
          arrivalDate: DateTime(2027, 5, 28),
          departureDate: DateTime(2027, 5, 31),
          position: const GeoPoint(43.32, 11.33),
        );
      },
    );
    // Il 28 maggio è il Giorno 16: fuori dalla pagina.
    expect(find.text('Giorno 16').hitTestable(), findsNothing);

    await tester.tap(find.byTooltip('Mappa del viaggio'));
    await settle(tester);
    await tester.tap(find.byKey(Key('fake-stop-$stopId')));
    await tester.pump();
    await tester.tap(find.text('Giorni'));
    await settle(tester);

    expect(find.byKey(const Key('fake-trip-map')), findsNothing);
    expect(find.text('Giorno 16').hitTestable(), findsOneWidget);
    await closeDatabase(tester, db.close);
  });

  testWidgets('dalla mappa l\'avviso tappe senza posizione apre Tappe', (
    tester,
  ) async {
    await openItinerary(
      tester,
      prepare: (repo) async {
        await repo.createStop(
          tripId: tripId,
          name: 'Firenze',
          arrivalDate: DateTime(2027, 5, 13),
          departureDate: DateTime(2027, 5, 14),
          position: const GeoPoint(43.77, 11.25),
        );
        await repo.createStop(
          tripId: tripId,
          name: 'Siena',
          arrivalDate: DateTime(2027, 5, 14),
          departureDate: DateTime(2027, 5, 15),
        );
      },
    );

    await tester.tap(find.byTooltip('Mappa del viaggio'));
    await settle(tester);
    await tester.tap(find.text('1 tappa senza posizione'));
    await settle(tester);

    expect(
      appRouter.routerDelegate.currentConfiguration.uri.path,
      '/trips/$tripId/itinerary/stops',
    );
    await closeDatabase(tester, db.close);
  });

  testWidgets('con "Vai a oggi" la barra sta in 320 px senza overflow', (
    tester,
  ) async {
    await openItinerary(tester, today: DateTime(2027, 5, 14, 9));
    tester.view.physicalSize = const Size(320 * 3, 2600);
    await tester.pump();
    await settle(tester);

    // "Vai a oggi" è un pulsante tonale (FilledButton.tonalIcon).
    final today = find.ancestor(
      of: find.text('Vai a oggi'),
      matching: find.byWidgetPredicate((w) => w is FilledButton),
    );
    final map = find.byTooltip('Mappa del viaggio');
    final day = find.byTooltip('Vai al giorno');
    final stops = find.byTooltip('Tappe');
    expect(today, findsOneWidget);
    expect(map, findsOneWidget);

    // Controllo geometrico (niente nomi di classi del framework): i pulsanti
    // stanno tutti nei 320 px, uno accanto all'altro e senza sovrapporsi.
    // Per i pulsanti a icona conta il pulsante intero (area di tocco),
    // non il tooltip, che copre solo l'icona tonda.
    Finder hitArea(Finder f) {
      final button = find.ancestor(of: f, matching: find.byType(IconButton));
      return button.evaluate().isEmpty ? f : button.first;
    }

    final rects = [
      for (final f in [today, map, day, stops]) tester.getRect(hitArea(f)),
    ];
    for (final r in rects) {
      expect(r.left, greaterThanOrEqualTo(0));
      expect(r.right, lessThanOrEqualTo(320));
      // Area di tocco di almeno 48×48 per ogni pulsante.
      expect(r.width, greaterThanOrEqualTo(48));
      expect(r.height, greaterThanOrEqualTo(48));
    }
    for (var i = 0; i < rects.length - 1; i++) {
      expect(rects[i].right, lessThanOrEqualTo(rects[i + 1].left + 0.5));
    }
    // "Vai a oggi" deve restare leggibile, non ridotto a un'icona.
    expect(rects.first.width, greaterThan(90));

    // Anche le card dei giorni (titolo + "Oggi" + conteggio) stanno nei 320 px.
    expect(tester.takeException(), isNull);
    await closeDatabase(tester, db.close);
  });

  testWidgets('card di oggi: "N voci" a destra se c\'è spazio, sotto se no', (
    tester,
  ) async {
    Future<void> prepare(ItineraryRepository repo) async {
      for (final title in ['Duomo', 'Uffizi', 'Cena']) {
        await repo.createItem(
          tripId: tripId,
          date: DateTime(2027, 5, 14),
          kind: ItemKind.activity,
          title: title,
        );
      }
    }

    // Schermo largo: titolo, "Oggi" e conteggio sulla stessa riga.
    // (500 px e non 400: il carattere dei test è più largo di quello vero.)
    await openItinerary(
      tester,
      today: DateTime(2027, 5, 14, 9),
      prepare: prepare,
    );
    tester.view.physicalSize = const Size(500 * 3, 2600);
    await tester.pump();
    await settle(tester);
    final title = find.text('Giorno 2');
    final count = find.text('3 voci');
    expect(
      tester.getCenter(count).dy,
      moreOrLessEquals(tester.getCenter(title).dy, epsilon: 4),
    );
    expect(
      tester.getRect(count).left,
      greaterThan(tester.getRect(title).right),
    );

    // Telefono stretto: il conteggio scende sotto il titolo e niente sfora.
    tester.view.physicalSize = const Size(320 * 3, 2600);
    await tester.pump();
    await settle(tester);
    expect(
      tester.getRect(count).top,
      greaterThanOrEqualTo(tester.getRect(title).bottom),
    );
    expect(tester.getRect(count).right, lessThanOrEqualTo(320));
    expect(tester.takeException(), isNull);
    await closeDatabase(tester, db.close);
  });

  testWidgets('l\'orario sta su una riga, nella card e nel dettaglio', (
    tester,
  ) async {
    await openItinerary(
      tester,
      prepare: (repo) => repo.createItem(
        tripId: tripId,
        date: DateTime(2027, 5, 13),
        startMinutes: 540,
        kind: ItemKind.activity,
        title: 'Duomo',
      ),
    );

    /// Il testo sta su una riga se la larghezza che ha avuto basta per
    /// scriverlo tutto di seguito.
    void expectOneLine(Finder text) {
      final paragraph = tester.renderObject<RenderParagraph>(text);
      expect(
        paragraph.size.width,
        greaterThanOrEqualTo(
          paragraph.getMaxIntrinsicWidth(double.infinity) - 0.01,
        ),
      );
    }

    expectOneLine(find.text('09:00'));
    await tester.tap(find.text('Giorno 1'));
    await settle(tester);
    expectOneLine(find.text('09:00').hitTestable());
    await closeDatabase(tester, db.close);
  });

  testWidgets('una tappa fuori dalle date non sposta i colori delle altre', (
    tester,
  ) async {
    await openItinerary(
      tester,
      prepare: (repo) async {
        // Pisa è prima del viaggio: non ha giorni nell'Itinerario, ma
        // in Tappe è la prima. Firenze deve avere il secondo colore
        // in tutte e due le pagine.
        await repo.createStop(
          tripId: tripId,
          name: 'Pisa',
          arrivalDate: DateTime(2027, 5, 10),
          departureDate: DateTime(2027, 5, 11),
        );
        await repo.createStop(
          tripId: tripId,
          name: 'Firenze',
          arrivalDate: DateTime(2027, 5, 13),
          departureDate: DateTime(2027, 5, 15),
        );
      },
    );

    final header = find.ancestor(
      of: find.text('Firenze'),
      matching: find.byType(Row),
    );
    final dot = tester.widget<Container>(
      find.descendant(of: header.first, matching: find.byType(Container)).first,
    );
    final colors = Theme.of(tester.element(header.first)).colorScheme;
    expect((dot.decoration! as BoxDecoration).color, colors.secondary);
    await closeDatabase(tester, db.close);
  });

  testWidgets('dalla tappa nell\'Itinerario, chiudendo il modulo si torna '
      'all\'Itinerario', (tester) async {
    await openItinerary(
      tester,
      prepare: (repo) => repo.createStop(
        tripId: tripId,
        name: 'Firenze',
        arrivalDate: DateTime(2027, 5, 13),
        departureDate: DateTime(2027, 5, 15),
      ),
    );

    await tester.tap(find.text('Firenze'));
    await settle(tester);
    expect(find.byType(StopFormScreen), findsOneWidget);

    await tester.tap(find.byType(RoundBackButton).hitTestable());
    await settle(tester);
    expect(
      appRouter.routerDelegate.currentConfiguration.uri.path,
      '/trips/$tripId/itinerary',
    );
    await closeDatabase(tester, db.close);
  });
}
