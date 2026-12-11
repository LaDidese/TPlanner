import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/app/app.dart';
import 'package:tplanner/app/router.dart';
import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/core/utils/clock.dart';
import 'package:tplanner/features/checklist/data/checklist_providers.dart';
import 'package:tplanner/features/checklist/data/checklist_repository.dart';
import 'package:tplanner/features/checklist/data/checklist_view.dart';
import 'package:tplanner/features/checklist/ui/checklist_item_form_screen.dart';
import 'package:tplanner/features/checklist/ui/checklist_item_row.dart';
import 'package:tplanner/features/checklist/ui/checklist_screen.dart';
import 'package:tplanner/features/checklist/ui/checklist_section_view.dart';
import 'package:tplanner/features/checklist/ui/reorder_categories_screen.dart';
import 'package:tplanner/features/trips/data/trip_providers.dart';
import 'package:tplanner/features/trips/data/trip_repository.dart';

import '../../helpers/localized_app.dart';
import '../../helpers/settle.dart';

/// Le sei categorie pronte di un viaggio nuovo, nell'ordine.
const _defaults = [
  'Da prenotare',
  'Documenti',
  'Vestiti',
  'Igiene',
  'Elettronica',
  'Varie',
];

void main() {
  late AppDatabase db;
  late ChecklistRepository repo;
  late String tripId;

  /// ID delle categorie per nome.
  late Map<String, String> categoryIds;

  /// Crea un viaggio con le categorie pronte e le voci [items] (titolo,
  /// categoria, scadenza), poi apre la scheda Checklist nell'app vera.
  /// "Oggi" è il 10 maggio 2027.
  Future<void> openChecklist(
    WidgetTester tester, {
    List<(String, String, DateTime?)> items = const [],
  }) async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    db = AppDatabase(NativeDatabase.memory());
    repo = ChecklistRepository(db);
    tripId = (await tester.runAsync(
      () => TripRepository(db).createTrip(
        title: 'Toscana',
        destination: 'Italia',
        startDate: DateTime(2027, 5, 13),
        endDate: DateTime(2027, 5, 15),
        timeZone: 'Europe/Rome',
        baseCurrency: 'EUR',
        defaultCategoryNames: _defaults,
      ),
    ))!;
    final cats = (await tester.runAsync(
      () => repo.watchCategories(tripId).first,
    ))!;
    categoryIds = {for (final c in cats) c.name: c.id};
    for (final (title, category, due) in items) {
      await tester.runAsync(
        () => repo.createItem(
          tripId: tripId,
          categoryId: categoryIds[category]!,
          title: title,
          dueDate: due,
        ),
      );
    }

    // Schermo alto, così tutte le sezioni stanno nella pagina.
    tester.view.physicalSize = const Size(1200, 6000);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          clockProvider.overrideWithValue(() => DateTime(2027, 5, 10, 9)),
        ],
        child: const TPlannerApp(),
      ),
    );
    appRouter.go('/trips/$tripId/checklist');
    await settle(tester);
  }

  Future<List<ChecklistCategory>> savedCategories(WidgetTester tester) async =>
      (await tester.runAsync(() => repo.watchCategories(tripId).first))!;

  Future<List<ChecklistItem>> savedItems(WidgetTester tester) async =>
      (await tester.runAsync(() => repo.watchItems(tripId).first))!;

  /// La voce salvata con titolo [title].
  Future<ChecklistItem> savedItem(WidgetTester tester, String title) async =>
      (await savedItems(tester)).firstWhere((i) => i.title == title);

  /// Spunta la voce [title] direttamente nel database.
  Future<void> completeItem(WidgetTester tester, String title) async {
    final id = (await savedItem(tester, title)).id;
    await tester.runAsync(() => repo.setDone(id, true));
    await settle(tester);
  }

  /// Il pulsante ⋮ nell'intestazione della categoria [name].
  Finder categoryMenu(String name) => find.descendant(
    of: find.ancestor(
      of: find.text(name),
      matching: find.byType(ChecklistSectionHeader),
    ),
    matching: find.byIcon(Icons.more_vert),
  );

  /// Il cerchio da spuntare della voce [title].
  Finder circleOf(String title) => find.descendant(
    of: find.ancestor(
      of: find.text(title),
      matching: find.byType(ChecklistItemRow),
    ),
    matching: find.byType(ChecklistCircle),
  );

  Future<void> openCategoryMenu(WidgetTester tester, String name) async {
    await tester.tap(categoryMenu(name));
    await settle(tester);
  }

  /// Il ⋮ in alto, sopra le sezioni.
  Future<void> openTopMenu(WidgetTester tester) async {
    await tester.tap(find.byIcon(Icons.more_vert).first);
    await settle(tester);
  }

  Finder inScreen(Finder finder) =>
      find.descendant(of: find.byType(ChecklistScreen), matching: finder);

  testWidgets('sezioni in ordine, conteggi, totale e categorie vuote', (
    tester,
  ) async {
    await openChecklist(
      tester,
      items: [
        ('Hotel', 'Da prenotare', null),
        ('Passaporto', 'Documenti', null),
      ],
    );

    final ys = [
      for (final name in _defaults) tester.getTopLeft(find.text(name)).dy,
    ];
    for (var i = 1; i < ys.length; i++) {
      expect(ys[i - 1], lessThan(ys[i]), reason: _defaults[i]);
    }
    expect(find.text('0/1'), findsNWidgets(2));
    expect(find.text('0/0'), findsNWidgets(4));
    expect(find.text('0/2'), findsOneWidget);
    expect(find.text('Nessuna voce'), findsNWidgets(4));
    expect(find.text('Hotel'), findsOneWidget);
    expect(find.text('Passaporto'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await closeDatabase(tester, db.close);
  });

  testWidgets('tocco sul cerchio: voce tra le Completate (chiuse) e SnackBar; '
      'Annulla la rimette tra le attive', (tester) async {
    await openChecklist(
      tester,
      items: [
        ('Hotel', 'Da prenotare', null),
        ('Passaporto', 'Documenti', null),
      ],
    );

    await tester.tap(circleOf('Hotel'));
    await settle(tester);

    expect((await savedItem(tester, 'Hotel')).done, isTrue);
    // Il gruppo Completate è chiuso: la voce non si vede, il conteggio sì.
    expect(find.text('Hotel'), findsNothing);
    expect(find.text('Completata (1)'), findsOneWidget);
    expect(find.text('1/2'), findsOneWidget);
    expect(find.text('1/1'), findsOneWidget);
    expect(find.text('«Hotel» completata'), findsOneWidget);

    await tester.tap(find.text('Annulla'));
    await settle(tester);

    expect((await savedItem(tester, 'Hotel')).done, isFalse);
    expect(find.text('Hotel'), findsOneWidget);
    expect(find.text('Completata (1)'), findsNothing);
    expect(find.text('0/2'), findsOneWidget);
    await closeDatabase(tester, db.close);
  });

  testWidgets('swipe a sinistra: voce eliminata senza conferma; Annulla la '
      'rimette nella stessa categoria e posizione', (tester) async {
    await openChecklist(
      tester,
      items: [('Hotel', 'Da prenotare', null), ('Treno', 'Da prenotare', null)],
    );
    final before = await savedItem(tester, 'Hotel');

    await tester.drag(find.text('Hotel'), const Offset(-600, 0));
    await settle(tester);

    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('Hotel'), findsNothing);
    expect([
      for (final i in await savedItems(tester)) i.title,
    ], isNot(contains('Hotel')));
    expect(find.text('«Hotel» eliminata'), findsOneWidget);

    await tester.tap(find.text('Annulla'));
    await settle(tester);

    expect(find.text('Hotel'), findsOneWidget);
    final after = await savedItem(tester, 'Hotel');
    expect(after.categoryId, before.categoryId);
    expect(after.position, before.position);
    expect(
      tester.getTopLeft(find.text('Hotel')).dy,
      lessThan(tester.getTopLeft(find.text('Treno')).dy),
    );
    expect(tester.takeException(), isNull);
    await closeDatabase(tester, db.close);
  });

  testWidgets('swipe a destra: voce completata', (tester) async {
    await openChecklist(tester, items: [('Hotel', 'Da prenotare', null)]);

    await tester.drag(find.text('Hotel'), const Offset(600, 0));
    await settle(tester);

    expect((await savedItem(tester, 'Hotel')).done, isTrue);
    expect(find.text('Completata (1)'), findsOneWidget);
    expect(find.text('«Hotel» completata'), findsOneWidget);
    // La barra con Annulla se ne va da sola dopo circa 4 secondi.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text('«Hotel» completata'), findsNothing);
    expect(tester.takeException(), isNull);
    await closeDatabase(tester, db.close);
  });

  testWidgets('swipe a destra su una voce fatta: torna tra le attive', (
    tester,
  ) async {
    await openChecklist(tester, items: [('Hotel', 'Da prenotare', null)]);
    await completeItem(tester, 'Hotel');
    await tester.tap(find.text('Completata (1)'));
    await settle(tester);

    await tester.drag(find.text('Hotel'), const Offset(600, 0));
    await settle(tester);

    expect((await savedItem(tester, 'Hotel')).done, isFalse);
    expect(find.text('Completata (1)'), findsNothing);
    expect(find.text('Hotel'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await closeDatabase(tester, db.close);
  });

  testWidgets('il gruppo Completate si apre (voce barrata) e si richiude', (
    tester,
  ) async {
    await openChecklist(
      tester,
      items: [('Hotel', 'Da prenotare', null), ('Treno', 'Da prenotare', null)],
    );
    await completeItem(tester, 'Hotel');
    expect(find.text('Hotel'), findsNothing);

    await tester.tap(find.text('Completata (1)'));
    await settle(tester);
    expect(
      tester.widget<Text>(find.text('Hotel')).style?.decoration,
      TextDecoration.lineThrough,
    );
    expect(
      tester.getTopLeft(find.text('Hotel')).dy,
      greaterThan(tester.getTopLeft(find.text('Treno')).dy),
    );

    await tester.tap(find.text('Completata (1)'));
    await settle(tester);
    expect(find.text('Hotel'), findsNothing);
    await closeDatabase(tester, db.close);
  });

  testWidgets('tocco sul nome della categoria: la chiude e la riapre', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await openChecklist(
      tester,
      items: [
        ('Hotel', 'Da prenotare', null),
        ('Passaporto', 'Documenti', null),
      ],
    );
    // Il nodo dell'intestazione dice cosa fa il tocco.
    String? headerHint() => tester.getSemantics(find.text('Documenti')).hint;
    expect(headerHint(), 'Chiudi la categoria');

    await tester.tap(find.text('Documenti'));
    await settle(tester);
    expect(find.text('Passaporto'), findsNothing);
    expect(find.text('Hotel'), findsOneWidget);
    expect(find.text('0/1'), findsNWidgets(2)); // il conteggio resta
    expect(headerHint(), 'Apri la categoria');

    await tester.tap(find.text('Documenti'));
    await settle(tester);
    expect(find.text('Passaporto'), findsOneWidget);
    expect(headerHint(), 'Chiudi la categoria');
    semantics.dispose();
    await closeDatabase(tester, db.close);
  });

  testWidgets(
    'spuntare l\'ultima voce attiva: restano "Completata (1)" e 1/1',
    (tester) async {
      await openChecklist(
        tester,
        items: [
          ('Hotel', 'Da prenotare', null),
          ('Passaporto', 'Documenti', null),
        ],
      );

      await tester.tap(circleOf('Hotel'));
      await settle(tester);

      expect(find.text('Completata (1)'), findsOneWidget);
      expect(find.text('1/1'), findsOneWidget);
      // La categoria non sembra vuota: "Nessuna voce" solo nelle 4 vuote.
      expect(find.text('Nessuna voce'), findsNWidgets(4));
      await closeDatabase(tester, db.close);
    },
  );

  testWidgets('il cerchio ha come etichetta il titolo della voce', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await openChecklist(tester, items: [('Hotel', 'Da prenotare', null)]);

    expect(
      tester.getSemantics(circleOf('Hotel')),
      matchesSemantics(
        label: 'Hotel',
        hasCheckedState: true,
        isChecked: false,
        hasTapAction: true,
      ),
    );
    semantics.dispose();
    await closeDatabase(tester, db.close);
  });

  testWidgets('scadenza passata: avviso; scadenza oggi: niente avviso', (
    tester,
  ) async {
    await openChecklist(
      tester,
      items: [
        ('Hotel', 'Da prenotare', DateTime.utc(2027, 5, 9)),
        ('Passaporto', 'Documenti', DateTime.utc(2027, 5, 10)),
      ],
    );

    expect(find.text('entro 9 mag'), findsOneWidget);
    expect(find.text('entro 10 mag'), findsOneWidget);
    Finder warningIn(String title) => find.descendant(
      of: find.ancestor(
        of: find.text(title),
        matching: find.byType(ChecklistItemRow),
      ),
      matching: find.byIcon(Icons.warning_amber),
    );
    expect(warningIn('Hotel'), findsOneWidget);
    expect(warningIn('Passaporto'), findsNothing);
    final context = tester.element(find.text('entro 9 mag'));
    expect(
      tester.widget<Text>(find.text('entro 9 mag')).style?.color,
      Theme.of(context).colorScheme.error,
    );
    await closeDatabase(tester, db.close);
  });

  testWidgets('⋮ → Rinomina: il nuovo nome compare', (tester) async {
    await openChecklist(tester);

    await openCategoryMenu(tester, 'Vestiti');
    await tester.tap(find.text('Rinomina'));
    await settle(tester);
    expect(find.text('Nome della categoria'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), 'Abiti');
    await tester.tap(find.text('Salva'));
    await settle(tester);

    expect(find.text('Abiti'), findsOneWidget);
    expect(find.text('Vestiti'), findsNothing);
    final saved = await savedCategories(tester);
    expect(saved[2].name, 'Abiti');
    await closeDatabase(tester, db.close);
  });

  testWidgets('Cancella con voci: conferma; Annulla non cancella', (
    tester,
  ) async {
    await openChecklist(
      tester,
      items: [
        ('Passaporto', 'Documenti', null),
        ('Visto', 'Documenti', null),
        ('Hotel', 'Da prenotare', null),
      ],
    );

    await openCategoryMenu(tester, 'Documenti');
    await tester.tap(find.text('Cancella'));
    await settle(tester);
    expect(
      find.text('Cancellare «Documenti» e le sue 2 voci?'),
      findsOneWidget,
    );
    await tester.tap(find.text('Annulla'));
    await settle(tester);
    expect(find.text('Documenti'), findsOneWidget);
    expect(await savedItems(tester), hasLength(3));

    await openCategoryMenu(tester, 'Documenti');
    await tester.tap(find.text('Cancella'));
    await settle(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Cancella'),
      ),
    );
    await settle(tester);

    expect(find.text('Documenti'), findsNothing);
    expect(find.text('Passaporto'), findsNothing);
    expect((await savedItems(tester)).single.title, 'Hotel');
    expect(await savedCategories(tester), hasLength(5));
    await closeDatabase(tester, db.close);
  });

  testWidgets('Cancella una categoria vuota: sparisce senza conferma', (
    tester,
  ) async {
    await openChecklist(tester);

    await openCategoryMenu(tester, 'Igiene');
    await tester.tap(find.text('Cancella'));
    await settle(tester);

    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('Igiene'), findsNothing);
    expect(await savedCategories(tester), hasLength(5));
    await closeDatabase(tester, db.close);
  });

  testWidgets('nessuna categoria: messaggio; il + chiede prima la categoria', (
    tester,
  ) async {
    await openChecklist(tester);
    for (final id in categoryIds.values) {
      await tester.runAsync(() => repo.deleteCategory(id));
    }
    await settle(tester);

    expect(
      find.text('Nessuna categoria. Creane una per iniziare.'),
      findsOneWidget,
    );
    expect(inScreen(find.text('Nuova categoria')), findsOneWidget);

    await tester.tap(find.byIcon(Icons.add));
    await settle(tester);
    expect(find.text('Nome della categoria'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), 'Snack');
    await tester.tap(find.text('Salva'));
    await settle(tester);

    final saved = await savedCategories(tester);
    expect(saved.single.name, 'Snack');
    // Poi si apre il modulo della voce, con quella categoria.
    expect(find.byType(ChecklistItemFormScreen), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(DropdownButtonFormField<String>),
        matching: find.text('Snack'),
      ),
      findsOneWidget,
    );
    await closeDatabase(tester, db.close);
  });

  testWidgets('nessuna categoria: Annulla nel dialogo non crea nulla', (
    tester,
  ) async {
    await openChecklist(tester);
    for (final id in categoryIds.values) {
      await tester.runAsync(() => repo.deleteCategory(id));
    }
    await settle(tester);

    await tester.tap(inScreen(find.text('Nuova categoria')));
    await settle(tester);
    await tester.tap(find.text('Annulla'));
    await settle(tester);

    expect(await savedCategories(tester), isEmpty);
    expect(find.byType(ChecklistItemFormScreen), findsNothing);
    await closeDatabase(tester, db.close);
  });

  testWidgets('⋮ in alto → Nuova categoria: compare in fondo', (tester) async {
    await openChecklist(tester);

    await openTopMenu(tester);
    await tester.tap(find.text('Nuova categoria'));
    await settle(tester);
    await tester.enterText(find.byType(TextFormField), 'Snack');
    await tester.tap(find.text('Salva'));
    await settle(tester);

    expect(
      tester.getTopLeft(find.text('Snack')).dy,
      greaterThan(tester.getTopLeft(find.text('Varie')).dy),
    );
    expect((await savedCategories(tester)).last.name, 'Snack');
    await closeDatabase(tester, db.close);
  });

  testWidgets('⋮ in alto → Ordina categorie apre la pagina', (tester) async {
    await openChecklist(tester);

    await openTopMenu(tester);
    await tester.tap(find.text('Ordina categorie'));
    await settle(tester);

    expect(find.byType(ReorderCategoriesScreen), findsOneWidget);
    await closeDatabase(tester, db.close);
  });

  testWidgets('"Aggiungi voce qui" apre il modulo con quella categoria', (
    tester,
  ) async {
    await openChecklist(tester);

    await openCategoryMenu(tester, 'Vestiti');
    await tester.tap(find.text('Aggiungi voce qui'));
    await settle(tester);

    expect(find.byType(ChecklistItemFormScreen), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(DropdownButtonFormField<String>),
        matching: find.text('Vestiti'),
      ),
      findsOneWidget,
    );
    await closeDatabase(tester, db.close);
  });

  testWidgets('spostare una voce aggiorna i conteggi di entrambe le sezioni', (
    tester,
  ) async {
    await openChecklist(
      tester,
      items: [
        ('Hotel', 'Da prenotare', null),
        ('Passaporto', 'Documenti', null),
      ],
    );

    await tester.tap(find.text('Hotel'));
    await settle(tester);
    expect(find.byType(ChecklistItemFormScreen), findsOneWidget);
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await settle(tester);
    await tester.tap(find.text('Documenti').last);
    await settle(tester);
    await tester.tap(
      find.descendant(of: find.byType(AppBar), matching: find.text('Salva')),
    );
    await settle(tester);

    expect(find.byType(ChecklistItemFormScreen), findsNothing);
    expect(find.text('0/2'), findsNWidgets(2)); // Documenti e totale
    expect(find.text('0/1'), findsNothing);
    expect(find.text('Nessuna voce'), findsNWidgets(5));
    final hotelY = tester.getTopLeft(find.text('Hotel')).dy;
    expect(hotelY, greaterThan(tester.getTopLeft(find.text('Documenti')).dy));
    expect(hotelY, lessThan(tester.getTopLeft(find.text('Vestiti')).dy));
    await closeDatabase(tester, db.close);
  });

  testWidgets('Ordina categorie: la prima trascinata in fondo è salvata', (
    tester,
  ) async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    db = AppDatabase(NativeDatabase.memory());
    repo = ChecklistRepository(db);
    tripId = (await tester.runAsync(
      () => TripRepository(db).createTrip(
        title: 'Toscana',
        destination: '',
        startDate: DateTime(2027, 5, 13),
        endDate: DateTime(2027, 5, 15),
        timeZone: 'Europe/Rome',
        baseCurrency: 'EUR',
        defaultCategoryNames: const ['Documenti', 'Vestiti', 'Varie'],
      ),
    ))!;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: localizedApp(ReorderCategoriesScreen(tripId: tripId)),
      ),
    );
    await settle(tester);

    expect(find.text('Ordina categorie'), findsOneWidget);
    final handle = find.byIcon(Icons.drag_handle).first;
    final gesture = await tester.startGesture(tester.getCenter(handle));
    await tester.pump(const Duration(milliseconds: 100));
    for (var i = 0; i < 10; i++) {
      await gesture.moveBy(const Offset(0, 30));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await gesture.up();
    await settle(tester);

    expect(
      [for (final c in await savedCategories(tester)) c.name],
      ['Vestiti', 'Varie', 'Documenti'],
    );
    final ys = [
      for (final name in ['Vestiti', 'Varie', 'Documenti'])
        tester.getTopLeft(find.text(name)).dy,
    ];
    expect(ys[0], lessThan(ys[1]));
    expect(ys[1], lessThan(ys[2]));
    await closeDatabase(tester, db.close);
  });

  testWidgets('Ordina categorie senza categorie: messaggio, non pagina vuota', (
    tester,
  ) async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    db = AppDatabase(NativeDatabase.memory());
    tripId = (await tester.runAsync(
      () => TripRepository(db).createTrip(
        title: 'Toscana',
        destination: '',
        startDate: DateTime(2027, 5, 13),
        endDate: DateTime(2027, 5, 15),
        timeZone: 'Europe/Rome',
        baseCurrency: 'EUR',
        defaultCategoryNames: const [],
      ),
    ))!;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: localizedApp(ReorderCategoriesScreen(tripId: tripId)),
      ),
    );
    await settle(tester);

    expect(
      find.text('Nessuna categoria. Creane una per iniziare.'),
      findsOneWidget,
    );
    await closeDatabase(tester, db.close);
  });

  for (final (name, view) in [
    ('in caricamento', const AsyncValue<ChecklistView>.loading()),
    ('in errore', AsyncValue<ChecklistView>.error('boom', StackTrace.empty)),
  ]) {
    testWidgets('pulsante + disattivato con la checklist $name', (
      tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            checklistViewProvider.overrideWith((ref, tripId) => view),
          ],
          child: localizedApp(const ChecklistScreen(tripId: 't1')),
        ),
      );
      await tester.pump();

      final fab = tester.widget<FloatingActionButton>(
        find.byType(FloatingActionButton),
      );
      expect(fab.onPressed, isNull);
    });
  }
}
