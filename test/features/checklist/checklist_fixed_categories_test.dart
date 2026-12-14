import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/app/app.dart';
import 'package:tplanner/app/router.dart';
import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/core/utils/clock.dart';
import 'package:tplanner/core/widgets/button_group.dart';
import 'package:tplanner/features/checklist/data/checklist_providers.dart';
import 'package:tplanner/features/checklist/data/checklist_repository.dart';
import 'package:tplanner/features/checklist/data/checklist_tables.dart';
import 'package:tplanner/features/checklist/data/checklist_view.dart';
import 'package:tplanner/features/checklist/ui/checklist_category_label.dart';
import 'package:tplanner/features/checklist/ui/checklist_item_form_screen.dart';
import 'package:tplanner/features/checklist/ui/checklist_screen.dart';
import 'package:tplanner/features/checklist/ui/checklist_section_view.dart';
import 'package:tplanner/features/trips/data/trip_providers.dart';
import 'package:tplanner/features/trips/data/trip_repository.dart';
import 'package:tplanner/l10n/app_localizations_it.dart';

import '../../helpers/settle.dart';

/// Tiene i viaggi passati a [ensureFixedCategories], uno per chiamata.
class _CountingRepository extends ChecklistRepository {
  _CountingRepository(super.db);

  final ensuredTrips = <String>[];

  @override
  Future<void> ensureFixedCategories(String tripId) {
    ensuredTrips.add(tripId);
    return super.ensureFixedCategories(tripId);
  }
}

const _prep = 'Preparazione viaggio';
const _during = 'Durante il viaggio';

void main() {
  late AppDatabase db;
  late _CountingRepository repo;

  /// Il nome della categoria scelta nel modulo della voce.
  String chosenCategory(WidgetTester tester) {
    final group = tester.widget<ChoiceButtonGroup<String>>(
      find.byType(ChoiceButtonGroup<String>),
    );
    return group.choices.firstWhere((c) => c.value == group.selected).label;
  }

  late String tripId;

  /// Crea un viaggio (con le due categorie fisse); con [withoutCategories]
  /// le cancella, come un viaggio rimasto senza. Poi apre la Checklist.
  Future<void> openChecklist(
    WidgetTester tester, {
    bool withoutCategories = false,
    List<(String, ChecklistCategoryKind)> items = const [],
  }) async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    db = AppDatabase(NativeDatabase.memory());
    repo = _CountingRepository(db);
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
    if (withoutCategories) {
      await tester.runAsync(
        () =>
            (db.update(
              db.checklistCategories,
            )..where((c) => c.tripId.equals(tripId))).write(
              ChecklistCategoriesCompanion(
                deletedAt: Value(DateTime.utc(2027)),
              ),
            ),
      );
    }
    final cats = (await tester.runAsync(
      () => repo.watchCategories(tripId).first,
    ))!;
    for (final (title, kind) in items) {
      await tester.runAsync(
        () => repo.createItem(
          tripId: tripId,
          categoryId: cats.firstWhere((c) => c.kind == kind).id,
          title: title,
        ),
      );
    }

    tester.view.physicalSize = const Size(1200, 6000);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          checklistRepositoryProvider.overrideWithValue(repo),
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

  Future<ChecklistCategory> category(
    WidgetTester tester,
    ChecklistCategoryKind kind,
  ) async => (await savedCategories(tester)).firstWhere((c) => c.kind == kind);

  Future<ChecklistItem> savedItem(WidgetTester tester, String title) async =>
      (await tester.runAsync(() => repo.watchItems(tripId).first))!
          .firstWhere((i) => i.title == title);

  Finder sectionOf(String name) => find.ancestor(
    of: find.text(name),
    matching: find.byType(ChecklistSectionView),
  );

  test('checklistCategoryLabel: il nome dalle traduzioni in base a kind', () {
    final l10n = AppLocalizationsIt();
    ChecklistCategory category(ChecklistCategoryKind kind) => ChecklistCategory(
      id: kind.name,
      tripId: 't',
      name: kind.name,
      kind: kind,
      position: kind.index,
      sortMode: 'due',
      createdAt: DateTime.utc(2027),
      updatedAt: DateTime.utc(2027),
    );
    expect(
      checklistCategoryLabel(l10n, category(ChecklistCategoryKind.preparation)),
      _prep,
    );
    expect(
      checklistCategoryLabel(l10n, category(ChecklistCategoryKind.during)),
      _during,
    );
  });

  testWidgets('le due categorie fisse, anche vuote, ognuna con l\'aggiunta '
      'veloce; niente gestione delle categorie', (tester) async {
    await openChecklist(tester);

    expect(find.text(_prep), findsOneWidget);
    expect(find.text(_during), findsOneWidget);
    expect(
      tester.getTopLeft(find.text(_prep)).dy,
      lessThan(tester.getTopLeft(find.text(_during)).dy),
    );
    expect(find.text('Nessuna voce'), findsNWidgets(2));
    for (final name in [_prep, _during]) {
      expect(
        find.descendant(
          of: sectionOf(name),
          matching: find.text('Aggiungi voce'),
        ),
        findsOneWidget,
      );
    }
    // In alto non c'è più il menu ⋮: solo quelli delle due categorie.
    expect(
      find.descendant(
        of: find.byType(ChecklistScreen),
        matching: find.byIcon(Icons.more_vert),
      ),
      findsNWidgets(2),
    );

    await tester.tap(
      find.descendant(
        of: sectionOf(_during),
        matching: find.byIcon(Icons.more_vert),
      ),
    );
    await settle(tester);
    expect(find.text('Aggiungi voce qui'), findsOneWidget);
    expect(find.text('Ordina per scadenza'), findsOneWidget);
    expect(find.text('Ordine manuale'), findsOneWidget);
    for (final gone in [
      'Nuova categoria',
      'Rinomina',
      'Cancella',
      'Ordina categorie',
    ]) {
      expect(find.text(gone), findsNothing, reason: gone);
    }
    await closeDatabase(tester, db.close);
  });

  testWidgets('viaggio senza categorie: aprendo la Checklist le due '
      'compaiono una volta sola, scritte una volta per viaggio', (
    tester,
  ) async {
    await openChecklist(tester, withoutCategories: true);

    expect(find.text(_prep), findsOneWidget);
    expect(find.text(_during), findsOneWidget);
    final saved = await savedCategories(tester);
    expect(
      [for (final c in saved) c.kind],
      [ChecklistCategoryKind.preparation, ChecklistCategoryKind.during],
    );
    // Il router è globale: può comparire anche il viaggio del test prima.
    expect(repo.ensuredTrips.where((id) => id == tripId), hasLength(1));

    // Ricostruzioni (una voce aggiunta) e un'uscita con ritorno: nessuna
    // nuova chiamata, nessun doppione.
    await tester.runAsync(
      () => repo.createItem(
        tripId: tripId,
        categoryId: saved.first.id,
        title: 'Hotel',
      ),
    );
    await settle(tester);
    appRouter.go('/trips');
    await settle(tester);
    appRouter.go('/trips/$tripId/checklist');
    await settle(tester);

    // Il router è globale: può comparire anche il viaggio del test prima.
    expect(repo.ensuredTrips.where((id) => id == tripId), hasLength(1));
    expect(await savedCategories(tester), hasLength(2));
    expect(find.text(_prep), findsOneWidget);
    await closeDatabase(tester, db.close);
  });

  testWidgets('modulo: la categoria si sceglie fra le due; spostata in '
      'Durante la voce va in fondo', (tester) async {
    await openChecklist(
      tester,
      items: [
        ('Hotel', ChecklistCategoryKind.preparation),
        ('Ombrello', ChecklistCategoryKind.during),
        ('Pranzo', ChecklistCategoryKind.during),
      ],
    );

    // Durante in ordine manuale, così "in fondo" si vede anche a schermo
    // (per scadenza, a pari data decide la creazione).
    final duringId = (await category(tester, ChecklistCategoryKind.during)).id;
    await tester.runAsync(
      () => repo.setSortMode(duringId, ChecklistSortMode.manual),
    );
    await settle(tester);

    await tester.tap(find.text('Hotel'));
    await settle(tester);
    expect(find.byType(ChecklistItemFormScreen), findsOneWidget);
    // La categoria si sceglie nel gruppo di pulsanti uniti.
    final group = find.descendant(
      of: find.byType(ChecklistItemFormScreen),
      matching: find.byType(ChoiceButtonGroup<String>),
    );
    expect(
      find.descendant(of: group, matching: find.text(_prep)),
      findsOneWidget,
    );
    expect(chosenCategory(tester), _prep);

    await tester.tap(find.text(_during));
    await settle(tester);
    expect(chosenCategory(tester), _during);
    await tester.tap(
      find.descendant(of: find.byType(AppBar), matching: find.text('Salva')),
    );
    await settle(tester);

    final during = await category(tester, ChecklistCategoryKind.during);
    final hotel = await savedItem(tester, 'Hotel');
    expect(hotel.categoryId, during.id);
    final pranzo = await savedItem(tester, 'Pranzo');
    expect(hotel.position, greaterThan(pranzo.position));
    final ys = [
      for (final t in [_during, 'Ombrello', 'Pranzo', 'Hotel'])
        tester.getTopLeft(find.text(t)).dy,
    ];
    for (var i = 1; i < ys.length; i++) {
      expect(ys[i - 1], lessThan(ys[i]));
    }
    expect(find.text('Nessuna voce'), findsOneWidget); // Preparazione vuota
    await closeDatabase(tester, db.close);
  });

  testWidgets('"Aggiungi voce qui" in Durante: il modulo parte da Durante', (
    tester,
  ) async {
    await openChecklist(tester);

    await tester.tap(
      find.descendant(
        of: sectionOf(_during),
        matching: find.byIcon(Icons.more_vert),
      ),
    );
    await settle(tester);
    await tester.tap(find.text('Aggiungi voce qui'));
    await settle(tester);

    expect(chosenCategory(tester), _during);
    await tester.enterText(find.byType(TextFormField), 'Museo');
    await tester.tap(
      find.descendant(of: find.byType(AppBar), matching: find.text('Salva')),
    );
    await settle(tester);

    final during = await category(tester, ChecklistCategoryKind.during);
    expect((await savedItem(tester, 'Museo')).categoryId, during.id);
    await closeDatabase(tester, db.close);
  });

  testWidgets('ordine, pieghe e Completate funzionano in entrambe', (
    tester,
  ) async {
    await openChecklist(
      tester,
      items: [
        ('Hotel', ChecklistCategoryKind.preparation),
        ('Ombrello', ChecklistCategoryKind.during),
      ],
    );

    // Durante in ordine manuale dal menu.
    await tester.tap(
      find.descendant(
        of: sectionOf(_during),
        matching: find.byIcon(Icons.more_vert),
      ),
    );
    await settle(tester);
    await tester.tap(find.text('Ordine manuale'));
    await settle(tester);
    expect(
      (await category(tester, ChecklistCategoryKind.during)).sortModeValue,
      ChecklistSortMode.manual,
    );
    expect(
      (await category(tester, ChecklistCategoryKind.preparation)).sortModeValue,
      ChecklistSortMode.due,
    );

    // Spunta in Durante: Completate (1) solo lì.
    final ombrello = await savedItem(tester, 'Ombrello');
    await tester.runAsync(() => repo.setDone(ombrello.id, true));
    await settle(tester);
    expect(
      find.descendant(
        of: sectionOf(_during),
        matching: find.text('Completata (1)'),
      ),
      findsOneWidget,
    );

    // Piega di Preparazione.
    await tester.tap(find.text(_prep));
    await settle(tester);
    expect(find.text('Hotel'), findsNothing);
    await tester.tap(find.text(_prep));
    await settle(tester);
    expect(find.text('Hotel'), findsOneWidget);
    await closeDatabase(tester, db.close);
  });
}
