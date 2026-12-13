import 'dart:io';

import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/core/utils/clock.dart';
import 'package:tplanner/features/checklist/data/checklist_repository.dart';
import 'package:tplanner/features/documents/data/document_file_store.dart';
import 'package:tplanner/features/documents/data/document_providers.dart';
import 'package:tplanner/features/documents/data/document_repository.dart';
import 'package:tplanner/features/documents/data/document_source_picker.dart';
import 'package:tplanner/features/documents/data/documents_table.dart';
import 'package:tplanner/features/documents/ui/document_form_screen.dart';
import 'package:tplanner/features/itinerary/data/itinerary_items_table.dart';
import 'package:tplanner/features/itinerary/data/itinerary_repository.dart';
import 'package:tplanner/features/trips/data/trip_providers.dart';
import 'package:tplanner/features/trips/data/trip_repository.dart';

import '../../helpers/localized_app.dart';
import '../../helpers/settle.dart';
import 'documents_test_helpers.dart';

void main() {
  late AppDatabase db;
  late Directory tmp;
  late Directory base;
  late DocumentRepository docs;
  late ItineraryRepository itinerary;
  late FakeDocumentSourcePicker picker;
  late String tripId;

  /// Categorie della checklist già create nel test: nome → ID.
  final categories = <String, String>{};

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('tplanner_doc_form_');
    base = Directory('${tmp.path}/app')..createSync();
    picker = FakeDocumentSourcePicker();
  });

  tearDown(() => tmp.deleteSync(recursive: true));

  /// Database con un viaggio dal 13 al 15 maggio 2027 ("oggi" è il 10).
  Future<void> prepare(WidgetTester tester) async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    categories.clear();
    db = AppDatabase(NativeDatabase.memory());
    docs = DocumentRepository(db, DocumentFileStore(() async => base));
    itinerary = ItineraryRepository(db);
    tripId = (await tester.runAsync(
      () => TripRepository(db).createTrip(
        title: 'Toscana',
        destination: 'Italia',
        startDate: DateTime(2027, 5, 13),
        endDate: DateTime(2027, 5, 15),
        timeZone: 'Europe/Rome',
        baseCurrency: 'EUR',
        defaultCategoryNames: const [],
      ),
    ))!;
  }

  /// Apre il modulo sopra una pagina vuota.
  Future<void> openForm(
    WidgetTester tester, {
    String? documentId,
    String? sourcePath,
    bool sourceIsPhoto = false,
    String? initialItemId,
    String? initialChecklistItemId,
    double width = 393,
  }) async {
    tester.view.physicalSize = Size(width * 3, 4000);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          clockProvider.overrideWithValue(() => DateTime(2027, 5, 10, 9)),
          documentFileStoreProvider.overrideWithValue(
            DocumentFileStore(() async => base),
          ),
          documentSourcePickerProvider.overrideWithValue(picker),
        ],
        child: localizedApp(const Scaffold(body: Text('Pagina sotto'))),
      ),
    );
    tester
        .state<NavigatorState>(find.byType(Navigator))
        .push(
          MaterialPageRoute<void>(
            builder: (_) => DocumentFormScreen(
              tripId: tripId,
              documentId: documentId,
              sourcePath: sourcePath,
              sourceIsPhoto: sourceIsPhoto,
              initialItemId: initialItemId,
              initialChecklistItemId: initialChecklistItemId,
            ),
          ),
        );
    await settleIo(tester);
  }

  Future<String> addItem(
    WidgetTester tester,
    String title,
    DateTime date, {
    int? startMinutes,
  }) async {
    return (await tester.runAsync(
      () => itinerary.createItem(
        tripId: tripId,
        date: date,
        startMinutes: startMinutes,
        kind: ItemKind.activity,
        title: title,
      ),
    ))!;
  }

  Future<String> addDocument(
    WidgetTester tester,
    String title, {
    String file = 'doc.pdf',
  }) async {
    final path = writeSource(tmp, file);
    return (await tester.runAsync(
      () => docs.createDocument(tripId: tripId, sourcePath: path, title: title),
    ))!;
  }

  Future<List<Document>> savedDocuments(WidgetTester tester) async =>
      (await tester.runAsync(() => docs.watchDocuments(tripId).first))!;

  Finder saveButton() =>
      find.descendant(of: find.byType(AppBar), matching: find.text('Salva'));

  Finder titleField() => find.widgetWithText(TextFormField, 'Titolo');

  Directory documentsDir() => Directory('${base.path}/documents');

  testWidgets('foto: titolo "Immagine", salvata come immagine', (tester) async {
    await prepare(tester);
    await openForm(
      tester,
      sourcePath: writeSource(tmp, 'image_picker_123.jpg'),
      sourceIsPhoto: true,
    );

    expect(find.text('Nuovo documento'), findsOneWidget);
    expect(find.widgetWithText(TextFormField, 'Immagine'), findsOneWidget);
    await tester.tap(saveButton());
    await settleIo(tester);

    final saved = (await savedDocuments(tester)).single;
    expect(saved.title, 'Immagine');
    expect(saved.kind, DocumentKind.image);
    expect(find.byType(DocumentFormScreen), findsNothing);
    await closeDatabase(tester, db.close);
  });

  testWidgets('titolo vuoto: errore e nessun file copiato', (tester) async {
    await prepare(tester);
    await openForm(tester, sourcePath: writeSource(tmp, 'Visto.pdf'));

    await tester.enterText(titleField(), '   ');
    await tester.tap(saveButton());
    await settleIo(tester);

    expect(find.text('Campo obbligatorio'), findsOneWidget);
    expect(await savedDocuments(tester), isEmpty);
    final dir = documentsDir();
    expect(dir.existsSync() ? dir.listSync() : const [], isEmpty);
    await closeDatabase(tester, db.close);
  });

  testWidgets('formato non accettato: messaggio chiaro', (tester) async {
    await prepare(tester);
    await openForm(tester, sourcePath: writeSource(tmp, 'note.txt'));

    await tester.tap(saveButton());
    await settleIo(tester);

    expect(find.textContaining('Formato non accettato'), findsOneWidget);
    expect(await savedDocuments(tester), isEmpty);
    await closeDatabase(tester, db.close);
  });

  testWidgets('voce collegata: menu per giorno con "Nessuna", poi salvata', (
    tester,
  ) async {
    await prepare(tester);
    await addItem(tester, 'Hotel', DateTime(2027, 5, 13));
    final train = await addItem(
      tester,
      'Treno',
      DateTime(2027, 5, 14),
      startMinutes: 480,
    );
    await openForm(tester, sourcePath: writeSource(tmp, 'Biglietto.pdf'));

    await tester.tap(find.byType(DropdownButtonFormField<String?>).first);
    await settle(tester);
    expect(find.textContaining('Giorno 1'), findsWidgets);
    expect(find.textContaining('Giorno 2'), findsWidgets);
    expect(find.text('Nessuna'), findsWidgets);
    await tester.tap(find.text('08:00 Treno').last);
    await settle(tester);
    await tester.tap(saveButton());
    await settleIo(tester);

    expect((await savedDocuments(tester)).single.itemId, train);
    await closeDatabase(tester, db.close);
  });

  testWidgets('voce indicata all\'apertura: già scelta', (tester) async {
    await prepare(tester);
    final hotel = await addItem(tester, 'Hotel', DateTime(2027, 5, 13));
    await openForm(
      tester,
      sourcePath: writeSource(tmp, 'Prenotazione.pdf'),
      initialItemId: hotel,
    );

    await tester.tap(saveButton());
    await settleIo(tester);

    expect((await savedDocuments(tester)).single.itemId, hotel);
    await closeDatabase(tester, db.close);
  });

  testWidgets('modifica: il modulo non ha la scadenza e salvando la tiene', (
    tester,
  ) async {
    await prepare(tester);
    final id = await addDocument(tester, 'Passaporto');
    // La scadenza non si imposta più dall'app: la scrivo direttamente.
    await tester.runAsync(
      () => (db.update(db.documents)..where((d) => d.id.equals(id))).write(
        DocumentsCompanion(expiresAt: Value(DateTime.utc(2027, 5, 20))),
      ),
    );
    await openForm(tester, documentId: id);

    expect(find.text('Modifica documento'), findsOneWidget);
    expect(find.text('Scadenza'), findsNothing);
    await tester.tap(saveButton());
    await settleIo(tester);
    expect(
      (await savedDocuments(tester)).single.expiresAt,
      DateTime.utc(2027, 5, 20),
    );
    await closeDatabase(tester, db.close);
  });

  /// Crea una voce della checklist nella categoria [category] (creata se
  /// serve) e ne restituisce l'ID.
  Future<String> addChecklistItem(
    WidgetTester tester,
    String title, {
    String category = 'Altro',
    bool done = false,
  }) async {
    return (await tester.runAsync(() async {
      final repo = ChecklistRepository(db);
      final categoryId = categories[category] ??= await repo.createCategory(
        tripId: tripId,
        name: category,
      );
      final id = await repo.createItem(
        tripId: tripId,
        categoryId: categoryId,
        title: title,
      );
      if (done) await repo.setDone(id, true);
      return id;
    }))!;
  }

  Finder checklistField() => find.widgetWithText(
    DropdownButtonFormField<String?>,
    'Voce della checklist',
  );

  /// Il testo mostrato nel menu della checklist chiuso.
  Finder inChecklistField(String text) =>
      find.descendant(of: checklistField(), matching: find.text(text));

  Future<void> chooseChecklist(WidgetTester tester, String label) async {
    await tester.tap(checklistField());
    await settle(tester);
    await tester.tap(find.text(label).last);
    await settle(tester);
  }

  testWidgets('nuovo da Altro: menu della checklist per categoria, salvato', (
    tester,
  ) async {
    await prepare(tester);
    await addChecklistItem(tester, 'Passaporto', category: 'Documenti');
    final flights = await addChecklistItem(
      tester,
      'Biglietti aerei',
      category: 'Viaggio',
    );
    await openForm(tester, sourcePath: writeSource(tmp, 'Biglietto.pdf'));

    expect(inChecklistField('Nessuna'), findsOneWidget);
    await tester.tap(checklistField());
    await settle(tester);
    expect(find.text('Documenti'), findsWidgets);
    expect(find.text('Viaggio'), findsWidgets);
    // Le intestazioni delle categorie non si possono scegliere.
    await tester.tap(find.text('Viaggio').last);
    await settle(tester);
    await tester.tap(find.text('Biglietti aerei').last);
    await settle(tester);
    expect(inChecklistField('Biglietti aerei'), findsOneWidget);
    await tester.tap(saveButton());
    await settleIo(tester);

    expect((await savedDocuments(tester)).single.checklistItemId, flights);
    await closeDatabase(tester, db.close);
  });

  testWidgets('nuovo da "Allega": la voce della checklist è già scelta', (
    tester,
  ) async {
    await prepare(tester);
    final checklistId = await addChecklistItem(tester, 'Biglietti aerei');
    await openForm(
      tester,
      sourcePath: writeSource(tmp, 'Biglietto.pdf'),
      initialChecklistItemId: checklistId,
    );

    expect(inChecklistField('Biglietti aerei'), findsOneWidget);
    expect(find.text('Checklist · Biglietti aerei'), findsNothing);
    expect(find.byTooltip('Scollega'), findsNothing);
    await tester.tap(saveButton());
    await settleIo(tester);

    expect((await savedDocuments(tester)).single.checklistItemId, checklistId);
    await closeDatabase(tester, db.close);
  });

  testWidgets('nuovo: voce di checklist cancellata, il menu dice "Nessuna"', (
    tester,
  ) async {
    await prepare(tester);
    final checklistId = await addChecklistItem(tester, 'Biglietti aerei');
    await tester.runAsync(
      () => ChecklistRepository(db).deleteItem(checklistId),
    );
    await openForm(
      tester,
      sourcePath: writeSource(tmp, 'Biglietto.pdf'),
      initialChecklistItemId: checklistId,
    );

    expect(inChecklistField('Nessuna'), findsOneWidget);
    await tester.tap(saveButton());
    await settleIo(tester);

    expect((await savedDocuments(tester)).single.checklistItemId, isNull);
    await closeDatabase(tester, db.close);
  });

  testWidgets('modifica: altra voce della checklist, salvata con Salva', (
    tester,
  ) async {
    await prepare(tester);
    final id = await addDocument(tester, 'Biglietto');
    final first = await addChecklistItem(tester, 'Biglietti aerei');
    final second = await addChecklistItem(tester, 'Assicurazione');
    await tester.runAsync(() => docs.linkToChecklistItem(id, first));
    await openForm(tester, documentId: id);

    expect(inChecklistField('Biglietti aerei'), findsOneWidget);
    await chooseChecklist(tester, 'Assicurazione');
    // Prima del Salva non cambia nulla.
    expect((await savedDocuments(tester)).single.checklistItemId, first);
    await tester.tap(saveButton());
    await settleIo(tester);

    expect((await savedDocuments(tester)).single.checklistItemId, second);
    await closeDatabase(tester, db.close);
  });

  testWidgets('modifica: "Nessuna" scollega la voce al Salva', (tester) async {
    await prepare(tester);
    final id = await addDocument(tester, 'Biglietto');
    final checklistId = await addChecklistItem(tester, 'Biglietti aerei');
    await tester.runAsync(() => docs.linkToChecklistItem(id, checklistId));
    await openForm(tester, documentId: id);

    await chooseChecklist(tester, 'Nessuna');
    await tester.tap(saveButton());
    await settleIo(tester);

    expect((await savedDocuments(tester)).single.checklistItemId, isNull);
    await closeDatabase(tester, db.close);
  });

  testWidgets('modifica: uscendo senza salvare la voce resta com\'era', (
    tester,
  ) async {
    await prepare(tester);
    final id = await addDocument(tester, 'Biglietto');
    final checklistId = await addChecklistItem(tester, 'Biglietti aerei');
    await tester.runAsync(() => docs.linkToChecklistItem(id, checklistId));
    await openForm(tester, documentId: id);

    await chooseChecklist(tester, 'Nessuna');
    await tester.tap(find.byType(CloseButton));
    await settleIo(tester);

    expect(find.text('Pagina sotto'), findsOneWidget);
    expect((await savedDocuments(tester)).single.checklistItemId, checklistId);
    await closeDatabase(tester, db.close);
  });

  testWidgets('modifica: voce collegata cancellata, "Nessuna" e collegamento '
      'tenuto se non si tocca il menu', (tester) async {
    await prepare(tester);
    final id = await addDocument(tester, 'Biglietto');
    final checklistId = await addChecklistItem(tester, 'Biglietti aerei');
    await tester.runAsync(() async {
      await docs.linkToChecklistItem(id, checklistId);
      await ChecklistRepository(db).deleteItem(checklistId);
    });
    await openForm(tester, documentId: id);

    expect(inChecklistField('Nessuna'), findsOneWidget);
    await tester.enterText(titleField(), 'Biglietto aereo');
    await tester.tap(saveButton());
    await settleIo(tester);

    final saved = (await savedDocuments(tester)).single;
    expect(saved.title, 'Biglietto aereo');
    expect(saved.checklistItemId, checklistId);
    await closeDatabase(tester, db.close);
  });

  testWidgets('modifica: voce della checklist cancellata a modulo aperto, '
      '"Nessuna" senza errori e collegamento tenuto', (tester) async {
    await prepare(tester);
    final id = await addDocument(tester, 'Biglietto');
    final checklistId = await addChecklistItem(tester, 'Biglietti aerei');
    await tester.runAsync(() => docs.linkToChecklistItem(id, checklistId));
    await openForm(tester, documentId: id);
    expect(inChecklistField('Biglietti aerei'), findsOneWidget);

    await tester.runAsync(
      () => ChecklistRepository(db).deleteItem(checklistId),
    );
    await settleIo(tester);

    expect(tester.takeException(), isNull);
    expect(inChecklistField('Nessuna'), findsOneWidget);
    await tester.tap(saveButton());
    await settleIo(tester);

    expect((await savedDocuments(tester)).single.checklistItemId, checklistId);
    await closeDatabase(tester, db.close);
  });

  testWidgets('voce dell\'itinerario cancellata a modulo aperto: "Nessuna" '
      'senza errori', (tester) async {
    await prepare(tester);
    final hotel = await addItem(tester, 'Hotel', DateTime(2027, 5, 13));
    await openForm(
      tester,
      sourcePath: writeSource(tmp, 'Prenotazione.pdf'),
      initialItemId: hotel,
    );
    final itemField = find.byType(DropdownButtonFormField<String?>).first;
    expect(
      find.descendant(of: itemField, matching: find.text('Giorno 1 · Hotel')),
      findsOneWidget,
    );

    await tester.runAsync(() => itinerary.deleteItem(hotel));
    await settleIo(tester);

    expect(tester.takeException(), isNull);
    expect(
      find.descendant(of: itemField, matching: find.text('Nessuna')),
      findsOneWidget,
    );
    await tester.tap(saveButton());
    await settleIo(tester);

    expect((await savedDocuments(tester)).single.itemId, isNull);
    await closeDatabase(tester, db.close);
  });

  testWidgets('voce della checklist spuntata: nel menu ha il segno ✓', (
    tester,
  ) async {
    await prepare(tester);
    await addChecklistItem(tester, 'Passaporto');
    await addChecklistItem(tester, 'Biglietti aerei', done: true);
    await openForm(tester, sourcePath: writeSource(tmp, 'Biglietto.pdf'));

    expect(find.byIcon(Icons.done), findsNothing);
    await tester.tap(checklistField());
    await settle(tester);

    expect(find.byIcon(Icons.done), findsOneWidget);
    final row = find.ancestor(
      of: find.byIcon(Icons.done),
      matching: find.byType(Row),
    );
    expect(
      find.descendant(of: row.first, matching: find.text('Biglietti aerei')),
      findsOneWidget,
    );
    await closeDatabase(tester, db.close);
  });

  testWidgets('320 px: titolo lungo nella checklist senza overflow', (
    tester,
  ) async {
    await prepare(tester);
    final long = 'Biglietti aerei di andata e ritorno ' * 4;
    final checklistId = await addChecklistItem(
      tester,
      long.trim(),
      category: 'Una categoria dal nome davvero molto lungo per il menu',
      done: true,
    );
    await openForm(
      tester,
      sourcePath: writeSource(tmp, 'Biglietto.pdf'),
      initialChecklistItemId: checklistId,
      width: 320,
    );

    await tester.tap(checklistField());
    await settle(tester);
    expect(tester.takeException(), isNull);
    await closeDatabase(tester, db.close);
  });

  testWidgets('modifica: nuovo titolo salvato', (tester) async {
    await prepare(tester);
    final id = await addDocument(tester, 'Biglietto');
    await openForm(tester, documentId: id);

    expect(find.widgetWithText(TextFormField, 'Biglietto'), findsOneWidget);
    await tester.enterText(titleField(), 'Biglietto aereo');
    await tester.tap(saveButton());
    await settleIo(tester);

    expect((await savedDocuments(tester)).single.title, 'Biglietto aereo');
    await closeDatabase(tester, db.close);
  });

  testWidgets('Sostituisci file da Foto: nuovo file, vecchio tolto', (
    tester,
  ) async {
    await prepare(tester);
    final id = await addDocument(tester, 'Biglietto');
    await openForm(tester, documentId: id);
    picker.photo = writeSource(tmp, 'qr.png', [7, 7]);

    await tester.tap(find.text('Sostituisci file'));
    await settle(tester);
    await tester.tap(find.text('Da Foto'));
    await settleIo(tester);

    final saved = (await savedDocuments(tester)).single;
    expect(saved.kind, DocumentKind.image);
    expect(saved.fileName, '$id.png');
    expect(saved.title, 'Biglietto');
    expect(File('${documentsDir().path}/$id.png').readAsBytesSync(), [7, 7]);
    expect(File('${documentsDir().path}/$id.pdf').existsSync(), isFalse);
    expect(find.text('File sostituito'), findsOneWidget);
    await closeDatabase(tester, db.close);
  });

  testWidgets('documento che non esiste più: messaggio', (tester) async {
    await prepare(tester);
    await openForm(tester, documentId: 'sparito');

    expect(find.text('Questo documento non esiste più'), findsOneWidget);
    await closeDatabase(tester, db.close);
  });
}
