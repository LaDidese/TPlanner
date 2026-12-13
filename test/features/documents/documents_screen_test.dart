import 'dart:io';

import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/app/app.dart';
import 'package:tplanner/app/router.dart';
import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/core/utils/clock.dart';
import 'package:tplanner/features/checklist/data/checklist_repository.dart';
import 'package:tplanner/features/documents/data/document_file_store.dart';
import 'package:tplanner/features/documents/data/document_providers.dart';
import 'package:tplanner/features/documents/data/document_repository.dart';
import 'package:tplanner/features/documents/data/document_source_picker.dart';
import 'package:tplanner/features/documents/data/screen_brightness_controller.dart';
import 'package:tplanner/features/documents/ui/document_form_screen.dart';
import 'package:tplanner/features/documents/ui/document_viewer_screen.dart';
import 'package:tplanner/features/documents/ui/documents_screen.dart';
import 'package:tplanner/features/itinerary/data/itinerary_items_table.dart';
import 'package:tplanner/features/itinerary/data/itinerary_repository.dart';
import 'package:tplanner/features/trips/data/trip_providers.dart';
import 'package:tplanner/features/trips/data/trip_repository.dart';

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

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('tplanner_docs_ui_');
    base = Directory('${tmp.path}/app')..createSync();
    picker = FakeDocumentSourcePicker();
  });

  tearDown(() => tmp.deleteSync(recursive: true));

  /// Viaggio dal 13 al 15 maggio 2027; "oggi" è il 10 maggio 2027.
  /// Apre la scheda Altro nell'app vera.
  Future<void> openMore(WidgetTester tester) async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    db = AppDatabase(NativeDatabase.memory());
    final store = DocumentFileStore(() async => base);
    docs = DocumentRepository(db, store);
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

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          clockProvider.overrideWithValue(() => DateTime(2027, 5, 10, 9)),
          documentFileStoreProvider.overrideWithValue(store),
          documentSourcePickerProvider.overrideWithValue(picker),
          // Niente luminosità vera né PDFium nei test.
          screenBrightnessControllerProvider.overrideWithValue(_NoBrightness()),
          documentPdfViewProvider.overrideWithValue(
            (file, onError) => const Text('Vista PDF'),
          ),
        ],
        child: const TPlannerApp(),
      ),
    );
    appRouter.go('/trips/$tripId/more');
    await settle(tester);
  }

  Future<void> openDocuments(WidgetTester tester) async {
    await tester.tap(find.text('Documenti'));
    await settleIo(tester);
  }

  /// Crea un documento direttamente nel repository.
  Future<String> addDocument(
    WidgetTester tester,
    String title, {
    String file = 'doc.pdf',
    String? itemId,
  }) async {
    final path = writeSource(tmp, file);
    return (await tester.runAsync(
      () => docs.createDocument(
        tripId: tripId,
        sourcePath: path,
        title: title,
        itemId: itemId,
      ),
    ))!;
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
        kind: ItemKind.transport,
        title: title,
      ),
    ))!;
  }

  Future<List<Document>> savedDocuments(WidgetTester tester) async =>
      (await tester.runAsync(() => docs.watchDocuments(tripId).first))!;

  /// I titoli dei documenti nell'elenco, dall'alto in basso.
  List<String> listedTitles(WidgetTester tester) => tester
      .widgetList<ListTile>(
        find.descendant(
          of: find.byType(DocumentsScreen),
          matching: find.byType(ListTile),
        ),
      )
      .map((tile) => (tile.title! as Text).data!)
      .toList();

  Finder saveButton() =>
      find.descendant(of: find.byType(AppBar), matching: find.text('Salva'));

  Future<String> addChecklistItem(WidgetTester tester, String title) async {
    return (await tester.runAsync(() async {
      final repo = ChecklistRepository(db);
      final category = await repo.createCategory(tripId: tripId, name: 'Altro');
      return repo.createItem(
        tripId: tripId,
        categoryId: category,
        title: title,
      );
    }))!;
  }

  List<String?> listedSubtitles(WidgetTester tester) => tester
      .widgetList<ListTile>(
        find.descendant(
          of: find.byType(DocumentsScreen),
          matching: find.byType(ListTile),
        ),
      )
      .map((tile) => (tile.subtitle as Text?)?.data)
      .toList();

  testWidgets('collegato solo alla checklist: "Checklist · titolo"', (
    tester,
  ) async {
    await openMore(tester);
    final doc = await addDocument(tester, 'Biglietto');
    final checklistId = await addChecklistItem(tester, 'Biglietti aerei');
    await tester.runAsync(() => docs.linkToChecklistItem(doc, checklistId));
    await openDocuments(tester);

    expect(listedSubtitles(tester), ['Checklist · Biglietti aerei']);
    await closeDatabase(tester, db.close);
  });

  testWidgets('collegato a itinerario e checklist: vince l\'itinerario', (
    tester,
  ) async {
    await openMore(tester);
    final item = await addItem(tester, 'Treno', DateTime(2027, 5, 14));
    final doc = await addDocument(tester, 'Biglietto', itemId: item);
    final checklistId = await addChecklistItem(tester, 'Biglietti aerei');
    await tester.runAsync(() => docs.linkToChecklistItem(doc, checklistId));
    await openDocuments(tester);

    expect(listedSubtitles(tester), ['Giorno 2 · Treno']);
    await closeDatabase(tester, db.close);
  });

  testWidgets('voce di checklist cancellata: nessun sottotitolo', (
    tester,
  ) async {
    await openMore(tester);
    final doc = await addDocument(tester, 'Biglietto');
    final checklistId = await addChecklistItem(tester, 'Biglietti aerei');
    await tester.runAsync(() async {
      await docs.linkToChecklistItem(doc, checklistId);
      await ChecklistRepository(db).deleteItem(checklistId);
    });
    await openDocuments(tester);

    expect(listedSubtitles(tester), [null]);
    await closeDatabase(tester, db.close);
  });

  testWidgets('Altro → Documenti apre l\'elenco vuoto con il pulsante', (
    tester,
  ) async {
    await openMore(tester);
    await openDocuments(tester);

    expect(find.byType(DocumentsScreen), findsOneWidget);
    expect(find.textContaining('Nessun documento'), findsOneWidget);
    expect(find.text('Aggiungi documento'), findsWidgets);
    await closeDatabase(tester, db.close);
  });

  testWidgets(
    'Da File: modulo con il titolo dal nome del file, poi in elenco',
    (tester) async {
      await openMore(tester);
      await openDocuments(tester);
      picker.file = writeSource(tmp, 'Biglietto treno.pdf', [1, 2, 3]);

      await tester.tap(find.text('Aggiungi documento').first);
      await settle(tester);
      await tester.tap(find.text('Da File'));
      await settleIo(tester);

      expect(find.byType(DocumentFormScreen), findsOneWidget);
      expect(
        find.widgetWithText(TextFormField, 'Biglietto treno'),
        findsOneWidget,
      );
      await tester.tap(saveButton());
      await settleIo(tester);

      expect(find.byType(DocumentFormScreen), findsNothing);
      expect(listedTitles(tester), ['Biglietto treno']);
      final saved = (await savedDocuments(tester)).single;
      expect(saved.title, 'Biglietto treno');
      final copy = File('${base.path}/documents/${saved.fileName}');
      expect(copy.readAsBytesSync(), [1, 2, 3]);
      await closeDatabase(tester, db.close);
    },
  );

  testWidgets('Da Foto dall\'elenco: titolo "Immagine"', (tester) async {
    await openMore(tester);
    await openDocuments(tester);
    picker.photo = writeSource(tmp, 'image_picker_42.jpg');

    await tester.tap(find.text('Aggiungi documento').first);
    await settle(tester);
    await tester.tap(find.text('Da Foto'));
    await settleIo(tester);

    expect(tester.takeException(), isNull);
    expect(find.widgetWithText(TextFormField, 'Immagine'), findsOneWidget);
    await closeDatabase(tester, db.close);
  });

  testWidgets('scelta annullata: nessun modulo', (tester) async {
    await openMore(tester);
    await openDocuments(tester);
    picker.file = null;

    await tester.tap(find.text('Aggiungi documento').first);
    await settle(tester);
    await tester.tap(find.text('Da File'));
    await settleIo(tester);

    expect(picker.fileCalls, 1);
    expect(find.byType(DocumentFormScreen), findsNothing);
    expect(find.byType(DocumentsScreen), findsOneWidget);
    await closeDatabase(tester, db.close);
  });

  testWidgets('file troppo grande: messaggio e nessun documento', (
    tester,
  ) async {
    await openMore(tester);
    await openDocuments(tester);
    picker.file = writeBigSource(tmp, 'Enorme.pdf', maxDocumentBytes + 1);

    await tester.tap(find.text('Aggiungi documento').first);
    await settle(tester);
    await tester.tap(find.text('Da File'));
    await settleIo(tester);
    await tester.tap(saveButton());
    await settleIo(tester);

    expect(find.textContaining('troppo grande'), findsOneWidget);
    expect(find.byType(DocumentFormScreen), findsOneWidget);
    expect(await savedDocuments(tester), isEmpty);
    await closeDatabase(tester, db.close);
  });

  testWidgets('documento collegato: sottotitolo "Giorno N · voce"', (
    tester,
  ) async {
    await openMore(tester);
    final item = await addItem(
      tester,
      'Treno per Siena',
      DateTime(2027, 5, 14),
      startMinutes: 480,
    );
    await addDocument(tester, 'Biglietto', itemId: item);
    await openDocuments(tester);

    expect(find.text('Giorno 2 · Treno per Siena'), findsOneWidget);
    await closeDatabase(tester, db.close);
  });

  testWidgets('ordine: collegati per data e ora, poi gli altri per titolo', (
    tester,
  ) async {
    await openMore(tester);
    final late = await addItem(
      tester,
      'Museo',
      DateTime(2027, 5, 14),
      startMinutes: 900,
    );
    final early = await addItem(
      tester,
      'Treno',
      DateTime(2027, 5, 14),
      startMinutes: 480,
    );
    final first = await addItem(tester, 'Hotel', DateTime(2027, 5, 13));
    await addDocument(tester, 'Zaino');
    await addDocument(tester, 'Assicurazione');
    await addDocument(tester, 'Ingresso museo', itemId: late);
    await addDocument(tester, 'Biglietto treno', itemId: early);
    await addDocument(tester, 'Prenotazione', itemId: first);
    await openDocuments(tester);

    expect(listedTitles(tester), [
      'Prenotazione',
      'Biglietto treno',
      'Ingresso museo',
      'Assicurazione',
      'Zaino',
    ]);
    await closeDatabase(tester, db.close);
  });

  testWidgets('scadenza passata: nessun testo di scadenza nella riga', (
    tester,
  ) async {
    await openMore(tester);
    final id = await addDocument(tester, 'Passaporto');
    // La scadenza non si imposta più dall'app: la scrivo direttamente.
    await tester.runAsync(
      () => (db.update(db.documents)..where((d) => d.id.equals(id))).write(
        DocumentsCompanion(expiresAt: Value(DateTime.utc(2020, 1, 1))),
      ),
    );
    await openDocuments(tester);

    expect(find.text('Passaporto'), findsOneWidget);
    expect(find.text('Scaduto'), findsNothing);
    expect(find.textContaining('Scade'), findsNothing);
    expect(find.byIcon(Icons.warning_amber), findsNothing);
    await closeDatabase(tester, db.close);
  });

  testWidgets('tocco: si apre il visualizzatore del documento', (tester) async {
    await openMore(tester);
    await addDocument(tester, 'Biglietto');
    await openDocuments(tester);

    await tester.tap(find.text('Biglietto'));
    await settleIo(tester);

    expect(find.byType(DocumentViewerScreen), findsOneWidget);
    expect(find.byTooltip('Mostra QR'), findsOneWidget);
    await closeDatabase(tester, db.close);
  });

  testWidgets(
    'Visualizzatore → Modifica → Elimina: torna all\'elenco, file tolto',
    (tester) async {
      await openMore(tester);
      await addDocument(tester, 'Biglietto');
      final fileName = (await savedDocuments(tester)).single.fileName;
      final copy = File('${base.path}/documents/$fileName');
      expect(copy.existsSync(), isTrue);
      await openDocuments(tester);

      await tester.tap(find.text('Biglietto'));
      await settleIo(tester);
      await tester.tap(find.byTooltip('Modifica'));
      await settleIo(tester);
      expect(find.byType(DocumentFormScreen), findsOneWidget);
      await tester.tap(find.text('Elimina'));
      await settle(tester);
      // Il dialogo di conferma: il secondo "Elimina" è il suo pulsante.
      await tester.tap(find.text('Elimina').last);
      await settleIo(tester);

      expect(find.byType(DocumentFormScreen), findsNothing);
      // Anche il visualizzatore del documento cancellato si chiude.
      expect(find.byType(DocumentViewerScreen), findsNothing);
      expect(find.byType(DocumentsScreen), findsOneWidget);
      expect(find.text('Questo documento non esiste più'), findsNothing);
      expect(find.text('Biglietto'), findsNothing);
      expect(await savedDocuments(tester), isEmpty);
      expect(copy.existsSync(), isFalse);
      await closeDatabase(tester, db.close);
    },
  );
}

/// Luminosità che non fa niente.
class _NoBrightness implements ScreenBrightnessController {
  @override
  Future<void> setMax() async {}

  @override
  Future<void> reset() async {}
}
