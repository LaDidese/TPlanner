import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/core/utils/clock.dart';
import 'package:tplanner/features/checklist/data/checklist_providers.dart';
import 'package:tplanner/features/checklist/data/checklist_repository.dart';
import 'package:tplanner/features/checklist/ui/checklist_item_form_screen.dart';
import 'package:tplanner/features/trips/data/trip_providers.dart';
import 'package:tplanner/features/trips/data/trip_repository.dart';

import '../../helpers/localized_app.dart';
import '../../helpers/named_categories.dart';
import '../../helpers/settle.dart';

void main() {
  late AppDatabase db;
  late ChecklistRepository repo;
  late String tripId;
  late String docs;
  late String clothes;

  /// Database con un viaggio e due categorie (Documenti, Vestiti), più le
  /// voci [items] (titolo, categoria 0/1, scadenza). Apre il modulo sopra
  /// una pagina vuota; in modifica della voce [edit] se indicata.
  Future<List<String>> openForm(
    WidgetTester tester, {
    List<(String, int, DateTime?)> items = const [],
    int? edit,
    bool preselectClothes = false,
    bool failingWrites = false,
    List<String> categoryNames = const ['Documenti', 'Vestiti'],
    String? editItemId,
    bool phoneScreen = false,
    DateTime? now,
  }) async {
    if (phoneScreen) {
      tester.view.physicalSize = const Size(1179, 2556);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
    }
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    db = AppDatabase(NativeDatabase.memory());
    repo = ChecklistRepository(db);
    tripId = (await tester.runAsync(
      () => TripRepository(db).createTrip(
        title: 'Toscana',
        destination: 'Firenze',
        startDate: DateTime(2027, 5, 13),
        endDate: DateTime(2027, 5, 15),
        timeZone: 'Europe/Rome',
        baseCurrency: 'EUR',
      ),
    ))!;
    await tester.runAsync(() => useNamedCategories(db, tripId, categoryNames));
    final cats = (await tester.runAsync(
      () => repo.watchCategories(tripId).first,
    ))!;
    docs = cats[0].id;
    clothes = cats[1].id;
    final ids = <String>[];
    for (final (title, cat, due) in items) {
      ids.add(
        (await tester.runAsync(
          () => repo.createItem(
            tripId: tripId,
            categoryId: cat == 0 ? docs : clothes,
            title: title,
            dueDate: due,
          ),
        ))!,
      );
    }

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          clockProvider.overrideWithValue(() => now ?? DateTime(2027, 5, 10)),
          if (failingWrites)
            checklistRepositoryProvider.overrideWithValue(
              _FailingRepository(db),
            ),
        ],
        child: localizedApp(const Scaffold(body: Text('Pagina sotto'))),
      ),
    );
    tester
        .state<NavigatorState>(find.byType(Navigator))
        .push(
          MaterialPageRoute<void>(
            builder: (_) => ChecklistItemFormScreen(
              tripId: tripId,
              itemId: editItemId ?? (edit == null ? null : ids[edit]),
              categoryId: preselectClothes ? clothes : null,
            ),
          ),
        );
    await settle(tester);
    return ids;
  }

  Future<List<ChecklistItem>> savedItems(WidgetTester tester) async =>
      (await tester.runAsync(() => repo.watchItems(tripId).first))!;

  Finder saveButton() =>
      find.descendant(of: find.byType(AppBar), matching: find.text('Salva'));

  Finder titleField() => find.widgetWithText(TextFormField, 'Cosa');

  Future<void> chooseCategory(WidgetTester tester, String name) async {
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await settle(tester);
    await tester.tap(find.text(name).last);
    await settle(tester);
  }

  testWidgets('nuova voce: titolo e categoria dal menu, senza scadenza', (
    tester,
  ) async {
    await openForm(tester);

    expect(find.text('Nuova voce'), findsOneWidget);
    expect(find.text('Nessuna scadenza'), findsOneWidget);
    await tester.enterText(titleField(), '  Passaporto ');
    await chooseCategory(tester, 'Documenti');
    await tester.tap(saveButton());
    await settle(tester);

    final items = await savedItems(tester);
    expect(items, hasLength(1));
    expect(items.single.title, 'Passaporto');
    expect(items.single.categoryId, docs);
    expect(items.single.dueDate, isNull);
    expect(find.byType(ChecklistItemFormScreen), findsNothing);
    await closeDatabase(tester, db.close);
  });

  testWidgets('categoryId passato: il menu mostra quella categoria', (
    tester,
  ) async {
    await openForm(tester, preselectClothes: true);

    expect(
      find.descendant(
        of: find.byType(DropdownButtonFormField<String>),
        matching: find.text('Vestiti'),
      ),
      findsOneWidget,
    );
    await tester.enterText(titleField(), 'Giacca');
    await tester.tap(saveButton());
    await settle(tester);
    expect((await savedItems(tester)).single.categoryId, clothes);
    await closeDatabase(tester, db.close);
  });

  testWidgets('senza categoryId, la prima categoria', (tester) async {
    await openForm(tester);
    await tester.enterText(titleField(), 'Biglietti');
    await tester.tap(saveButton());
    await settle(tester);
    expect((await savedItems(tester)).single.categoryId, docs);
    await closeDatabase(tester, db.close);
  });

  testWidgets('scadenza scelta e poi tolta: dueDate null', (tester) async {
    await openForm(tester);

    await tester.tap(find.text('Nessuna scadenza'));
    await settle(tester);
    await tester.tap(find.text('OK'));
    await settle(tester);
    expect(find.text('Nessuna scadenza'), findsNothing);
    expect(find.widgetWithText(ChoiceChip, 'Scegli…'), findsOneWidget);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Nessuna'));
    await settle(tester);
    expect(find.text('Nessuna scadenza'), findsOneWidget);

    await tester.enterText(titleField(), 'Visto');
    await tester.tap(saveButton());
    await settle(tester);
    expect((await savedItems(tester)).single.dueDate, isNull);
    await closeDatabase(tester, db.close);
  });

  group('date rapide', () {
    final now = DateTime(2027, 1, 10, 9);

    Finder chip(String label) => find.widgetWithText(ChoiceChip, label);

    Future<void> quickAndSave(
      WidgetTester tester,
      String label,
      DateTime? expected,
    ) async {
      await openForm(tester, now: now);
      await tester.enterText(titleField(), 'Visto');
      await tester.tap(chip(label));
      await settle(tester);
      await tester.tap(saveButton());
      await settle(tester);
      expect((await savedItems(tester)).single.dueDate, expected);
      await closeDatabase(tester, db.close);
    }

    testWidgets('Oggi', (tester) async {
      await quickAndSave(tester, 'Oggi', DateTime.utc(2027, 1, 10));
    });

    testWidgets('Domani', (tester) async {
      await quickAndSave(tester, 'Domani', DateTime.utc(2027, 1, 11));
    });

    testWidgets('Tra una settimana', (tester) async {
      await quickAndSave(
        tester,
        'Tra una settimana',
        DateTime.utc(2027, 1, 17),
      );
    });

    testWidgets('Nessuna toglie la scadenza', (tester) async {
      await quickAndSave(tester, 'Nessuna', null);
    });

    testWidgets('voce con scadenza domani: chip Domani selezionato', (
      tester,
    ) async {
      await openForm(
        tester,
        now: now,
        items: [('Passaporto', 0, DateTime.utc(2027, 1, 11))],
        edit: 0,
      );
      expect(tester.widget<ChoiceChip>(chip('Domani')).selected, isTrue);
      expect(tester.widget<ChoiceChip>(chip('Oggi')).selected, isFalse);
      expect(tester.widget<ChoiceChip>(chip('Scegli…')).selected, isFalse);
      await closeDatabase(tester, db.close);
    });

    testWidgets('data qualunque: selezionato Scegli…', (tester) async {
      await openForm(
        tester,
        now: now,
        items: [('Passaporto', 0, DateTime.utc(2027, 3, 1))],
        edit: 0,
      );
      expect(tester.widget<ChoiceChip>(chip('Scegli…')).selected, isTrue);
      await closeDatabase(tester, db.close);
    });

    testWidgets('senza scadenza: selezionato Nessuna', (tester) async {
      await openForm(tester, now: now);
      expect(tester.widget<ChoiceChip>(chip('Nessuna')).selected, isTrue);
      await closeDatabase(tester, db.close);
    });
  });

  testWidgets('scadenza scelta: salvata come data di calendario', (
    tester,
  ) async {
    await openForm(tester);

    await tester.tap(find.text('Nessuna scadenza'));
    await settle(tester);
    await tester.tap(find.text('OK'));
    await settle(tester);
    await tester.enterText(titleField(), 'Visto');
    await tester.tap(saveButton());
    await settle(tester);

    // Il selettore parte dalla data di "oggi" (10 maggio 2027).
    expect(
      (await savedItems(tester)).single.dueDate,
      DateTime.utc(2027, 5, 10),
    );
    await closeDatabase(tester, db.close);
  });

  testWidgets('modifica: campi precompilati, cambio categoria salvato', (
    tester,
  ) async {
    final ids = await openForm(
      tester,
      items: [('Passaporto', 0, DateTime.utc(2027, 5, 1))],
      edit: 0,
    );

    expect(find.text('Modifica voce'), findsOneWidget);
    expect(find.text('Passaporto'), findsOneWidget);
    expect(find.text('Nessuna scadenza'), findsNothing);
    await chooseCategory(tester, 'Vestiti');
    await tester.tap(saveButton());
    await settle(tester);

    final item = (await savedItems(tester)).single;
    expect(item.id, ids[0]);
    expect(item.categoryId, clothes);
    expect(item.dueDate, DateTime.utc(2027, 5, 1));
    await closeDatabase(tester, db.close);
  });

  testWidgets('modifica: Elimina e conferma, la voce sparisce', (tester) async {
    await openForm(tester, items: [('Passaporto', 0, null)], edit: 0);

    await tester.scrollUntilVisible(
      find.text('Elimina'),
      200,
      scrollable: find
          .descendant(
            of: find.byType(ChecklistItemFormScreen),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    // Con la sezione Documenti il modulo è più lungo: "Elimina" può essere
    // già costruito ma ancora sotto il bordo dello schermo.
    await tester.ensureVisible(find.text('Elimina'));
    await tester.pump();
    await tester.tap(find.text('Elimina'));
    await tester.pump();
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Elimina'),
      ),
    );
    await settle(tester);

    expect(await savedItems(tester), isEmpty);
    expect(find.byType(ChecklistItemFormScreen), findsNothing);
    await closeDatabase(tester, db.close);
  });

  testWidgets('modifica: Elimina chiude la barra "completata" ancora '
      'aperta', (tester) async {
    await openForm(tester, items: [('Passaporto', 0, null)], edit: 0);
    // La barra che la Checklist mostra dopo una spunta, ancora sullo schermo.
    tester
        .state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger).first)
        .showSnackBar(
          const SnackBar(
            content: Text('Passaporto completata'),
            duration: Duration(days: 1),
          ),
        );
    await tester.pump();
    expect(find.text('Passaporto completata'), findsOneWidget);

    await tester.ensureVisible(find.text('Elimina'));
    await tester.pump();
    await tester.tap(find.text('Elimina'));
    await tester.pump();
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Elimina'),
      ),
    );
    await settle(tester);

    expect(find.text('Passaporto completata'), findsNothing);
    await closeDatabase(tester, db.close);
  });

  testWidgets('titolo vuoto: errore e niente salvataggio', (tester) async {
    await openForm(tester);

    await tester.enterText(titleField(), '   ');
    await tester.tap(saveButton());
    await settle(tester);

    expect(find.text('Campo obbligatorio'), findsOneWidget);
    expect(await savedItems(tester), isEmpty);
    expect(find.byType(ChecklistItemFormScreen), findsOneWidget);
    await closeDatabase(tester, db.close);
  });

  testWidgets('titolo di 201 caratteri: errore', (tester) async {
    await openForm(tester);

    // maxLength ferma la digitazione, ma il validatore va comunque provato:
    // imposto il testo direttamente.
    final field = tester.widget<TextFormField>(titleField());
    field.controller!.text = 'a' * 201;
    await tester.tap(saveButton());
    await settle(tester);

    expect(await savedItems(tester), isEmpty);
    expect(find.byType(ChecklistItemFormScreen), findsOneWidget);
    await closeDatabase(tester, db.close);
  });

  testWidgets('errore del repository: messaggio e modulo aperto', (
    tester,
  ) async {
    await openForm(tester, failingWrites: true);

    await tester.enterText(titleField(), 'Passaporto');
    await tester.tap(saveButton());
    await settle(tester);

    expect(find.textContaining('Salvataggio non riuscito'), findsOneWidget);
    expect(find.byType(ChecklistItemFormScreen), findsOneWidget);
    await closeDatabase(tester, db.close);
  });

  testWidgets('nome di categoria lunghissimo: il menu non va in overflow', (
    tester,
  ) async {
    await openForm(
      tester,
      categoryNames: ['Categoria ${'molto ' * 14}lunga', 'Vestiti'],
      phoneScreen: true,
    );

    expect(tester.takeException(), isNull);
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await settle(tester);
    expect(tester.takeException(), isNull);
    await closeDatabase(tester, db.close);
  });

  testWidgets('voce che non esiste più: messaggio al posto del modulo', (
    tester,
  ) async {
    await openForm(tester, editItemId: 'non-esiste');

    expect(find.text('Questa voce non esiste più'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byType(TextFormField), findsNothing);
    await tester.tap(find.byType(CloseButton));
    await settle(tester);
    expect(find.byType(ChecklistItemFormScreen), findsNothing);
    await closeDatabase(tester, db.close);
  });
}

class _FailingRepository extends ChecklistRepository {
  _FailingRepository(super.db);

  @override
  Future<String> createItem({
    required String tripId,
    required String categoryId,
    required String title,
    DateTime? dueDate,
  }) => Future.error(Exception('disco pieno'));
}
