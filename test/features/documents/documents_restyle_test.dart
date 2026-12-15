import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/app/theme.dart';
import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/core/utils/clock.dart';
import 'package:tplanner/core/widgets/icon_square.dart';
import 'package:tplanner/core/widgets/list_block.dart';
import 'package:tplanner/core/widgets/page_title.dart';
import 'package:tplanner/core/widgets/round_back_button.dart';
import 'package:tplanner/features/documents/data/document_file_store.dart';
import 'package:tplanner/features/documents/data/document_providers.dart';
import 'package:tplanner/features/documents/data/document_repository.dart';
import 'package:tplanner/features/documents/data/document_source_picker.dart';
import 'package:tplanner/features/documents/data/screen_brightness_controller.dart';
import 'package:tplanner/features/documents/ui/add_document_sheet.dart';
import 'package:tplanner/features/documents/ui/document_form_screen.dart';
import 'package:tplanner/features/documents/ui/document_viewer_screen.dart';
import 'package:tplanner/features/documents/ui/documents_screen.dart';
import 'package:tplanner/features/documents/ui/item_documents_section.dart';
import 'package:tplanner/features/documents/ui/pick_trip_document_sheet.dart';
import 'package:tplanner/features/expenses/ui/expenses_screen.dart';
import 'package:tplanner/features/itinerary/data/itinerary_items_table.dart';
import 'package:tplanner/features/itinerary/data/itinerary_repository.dart';
import 'package:tplanner/features/trips/data/trip_providers.dart';
import 'package:tplanner/features/trips/data/trip_repository.dart';

import '../../helpers/settle.dart';
import '../../helpers/themed_app.dart';
import 'documents_test_helpers.dart';

final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGP4z8AAAAMBAQDJ/pLvAAAAAElFTkSuQmCC',
);

class _NoBrightness implements ScreenBrightnessController {
  @override
  Future<void> setMax() async {}
  @override
  Future<void> reset() async {}
}

void main() {
  late AppDatabase db;
  late Directory tmp;
  late DocumentRepository docs;
  late String tripId;
  late String itemId;
  late String docId;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('tplanner_doc_restyle_');
    Directory('${tmp.path}/app').createSync();
  });

  tearDown(() => tmp.deleteSync(recursive: true));

  /// Come testWidgets, ma alla fine chiude il database (Drift ha lavori in
  /// sospeso che il test non tollera).
  void dbTest(String description, Future<void> Function(WidgetTester) body) {
    testWidgets(description, (tester) async {
      await body(tester);
      await closeDatabase(tester, db.close);
    });
  }

  /// Viaggio con una voce e due documenti (un PDF collegato, un'immagine).
  Future<void> prepare(WidgetTester tester) async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    db = AppDatabase(NativeDatabase.memory());
    docs = DocumentRepository(
      db,
      DocumentFileStore(() async => Directory('${tmp.path}/app')),
    );
    await tester.runAsync(() async {
      tripId = await TripRepository(db).createTrip(
        title: 'Toscana',
        destination: 'Italia',
        startDate: DateTime(2027, 5, 13),
        endDate: DateTime(2027, 5, 15),
        timeZone: 'Europe/Rome',
        baseCurrency: 'EUR',
      );
      itemId = await ItineraryRepository(db).createItem(
        tripId: tripId,
        date: DateTime(2027, 5, 13),
        startMinutes: 9 * 60,
        kind: ItemKind.transport,
        title: 'Treno',
      );
      docId = await docs.createDocument(
        tripId: tripId,
        sourcePath: writeSource(tmp, 'a.png', _png),
        title: 'Biglietto del treno con un titolo molto molto lungo',
        itemId: itemId,
      );
      await docs.createDocument(
        tripId: tripId,
        sourcePath: writeSource(tmp, 'b.pdf'),
        title: 'Assicurazione',
      );
    });
  }

  /// Schermo di 320 px con testo 1,5×; [child] dentro il tema vero.
  Future<void> pumpNarrow(
    WidgetTester tester,
    Widget child, {
    Brightness brightness = Brightness.light,
  }) async {
    tester.view.physicalSize = const Size(320 * 3, 640 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          clockProvider.overrideWithValue(() => DateTime(2027, 5, 10, 9)),
          documentFileStoreProvider.overrideWithValue(
            DocumentFileStore(() async => Directory('${tmp.path}/app')),
          ),
          documentSourcePickerProvider.overrideWithValue(
            FakeDocumentSourcePicker(),
          ),
          screenBrightnessControllerProvider.overrideWithValue(_NoBrightness()),
          documentPdfViewProvider.overrideWithValue(
            (file, onError) => const Text('Vista PDF'),
          ),
        ],
        child: themedApp(
          MediaQuery.withClampedTextScaling(
            minScaleFactor: 1.5,
            maxScaleFactor: 1.5,
            child: child,
          ),
          brightness: brightness,
        ),
      ),
    );
    await settleIo(tester);
  }

  Color? squareColor(WidgetTester tester, Finder square) {
    return tester.widget<IconSquare>(square).background;
  }

  dbTest('elenco: titolo grande, blocco e icone tertiaryContainer, '
      '320 px 1,5x', (tester) async {
    await prepare(tester);
    await pumpNarrow(tester, DocumentsScreen(tripId: tripId));

    expect(find.widgetWithText(PageTitle, 'Documenti'), findsOneWidget);
    expect(find.byType(ListBlock), findsOneWidget);
    expect(find.byType(RoundBackButton), findsOneWidget);
    final squares = find.byKey(const ValueKey('document-icon-square'));
    expect(squares, findsNWidgets(2));
    final colors = Theme.of(tester.element(squares.first)).colorScheme;
    expect(squareColor(tester, squares.first), colors.tertiaryContainer);
    expect(tester.getSize(squares.first), const Size(48, 48));
    expect(tester.takeException(), isNull);
  });

  dbTest('elenco vuoto e scuro: titolo grande, nessun overflow', (
    tester,
  ) async {
    await prepare(tester);
    await tester.runAsync(() => docs.deleteDocument(docId));
    final all = await tester.runAsync(() => docs.watchDocuments(tripId).first);
    for (final d in all!) {
      await tester.runAsync(() => docs.deleteDocument(d.id));
    }
    await pumpNarrow(
      tester,
      DocumentsScreen(tripId: tripId),
      brightness: Brightness.dark,
    );
    expect(find.widgetWithText(PageTitle, 'Documenti'), findsOneWidget);
    expect(find.text('Aggiungi documento'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  dbTest('modulo nuovo: X tonda e Salva a tutta larghezza, 320 px 1,5x', (
    tester,
  ) async {
    await prepare(tester);
    await pumpNarrow(
      tester,
      DocumentFormScreen(
        tripId: tripId,
        sourcePath: writeSource(tmp, 'c.png', _png),
      ),
    );
    expect(find.byType(CloseButton), findsNothing);
    expect(find.byType(RoundBackButton), findsOneWidget);
    expect(find.byTooltip('Chiudi'), findsOneWidget);
    final save = find.widgetWithText(FilledButton, 'Salva');
    expect(save, findsOneWidget);
    expect(tester.getSize(save).height, greaterThanOrEqualTo(48));
    expect(tester.getSize(save).width, greaterThan(320 - 40));
    expect(tester.takeException(), isNull);
  });

  dbTest('modulo di modifica: Elimina in error, 320 px 1,5x', (tester) async {
    await prepare(tester);
    await pumpNarrow(
      tester,
      DocumentFormScreen(tripId: tripId, documentId: docId),
    );
    final delete = find.widgetWithText(TextButton, 'Elimina');
    expect(delete, findsOneWidget);
    final style = tester.widget<TextButton>(delete).style!;
    final colors = Theme.of(tester.element(delete)).colorScheme;
    expect(style.foregroundColor!.resolve({}), colors.error);
    expect(find.text('Sostituisci file'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  dbTest('visualizzatore: indietro tondo, 320 px 1,5x', (tester) async {
    await prepare(tester);
    await pumpNarrow(
      tester,
      DocumentViewerScreen(tripId: tripId, documentId: docId),
    );
    expect(find.byType(RoundBackButton), findsOneWidget);
    expect(find.byTooltip('Indietro'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  dbTest('visualizzatore con file mancante: pulsanti, 320 px 1,5x', (
    tester,
  ) async {
    await prepare(tester);
    final all = await tester.runAsync(() => docs.watchDocuments(tripId).first);
    for (final d in all!) {
      File('${tmp.path}/app/documents/${d.fileName}').deleteSync();
    }
    await pumpNarrow(
      tester,
      DocumentViewerScreen(tripId: tripId, documentId: docId),
    );
    expect(find.text('Impossibile aprire il file'), findsOneWidget);
    expect(find.byType(RoundBackButton), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  void expectSheetRadius28(WidgetTester tester) {
    final material = tester.widget<Material>(
      find
          .descendant(
            of: find.byType(BottomSheet),
            matching: find.byType(Material),
          )
          .first,
    );
    final shape = material.shape! as RoundedRectangleBorder;
    expect(
      shape.borderRadius,
      const BorderRadius.vertical(top: Radius.circular(AppShapes.extraLarge)),
    );
  }

  dbTest('foglio "Da File / Da Foto": raggio 28, 320 px 1,5x', (tester) async {
    await prepare(tester);
    await pumpNarrow(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => showAddDocumentSheet(context, onFromTrip: () {}),
          child: const Text('Apri'),
        ),
      ),
    );
    await tester.tap(find.text('Apri'));
    await settle(tester);
    expect(find.text('Già nel viaggio'), findsOneWidget);
    expectSheetRadius28(tester);
    // Le righe hanno l'icona nel quadrato tertiaryContainer.
    expect(
      find.byKey(const ValueKey('document-icon-square')),
      findsNothing,
      reason: 'le sorgenti non sono documenti',
    );
    expect(tester.takeException(), isNull);
  });

  dbTest('foglio di scelta documento: raggio 28, icone, 320 px 1,5x', (
    tester,
  ) async {
    await prepare(tester);
    final all = (await tester.runAsync(
      () => docs.watchDocuments(tripId).first,
    ))!;
    await pumpNarrow(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => showDocumentChoiceSheet(
            context,
            title: 'Scegli il documento',
            documents: all,
            places: {all.first.id: 'Giorno 1 · Treno con un nome lungo lungo'},
          ),
          child: const Text('Apri'),
        ),
      ),
    );
    await tester.tap(find.text('Apri'));
    await settle(tester);
    expect(find.text('Scegli il documento'), findsOneWidget);
    expectSheetRadius28(tester);
    final squares = find.byKey(const ValueKey('document-icon-square'));
    expect(squares, findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  dbTest('sezione Documenti della voce: blocco, icone, 320 px 1,5x', (
    tester,
  ) async {
    await prepare(tester);
    await pumpNarrow(
      tester,
      SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: ItemDocumentsSection(tripId: tripId, itemId: itemId),
      ),
    );
    expect(find.byType(ListBlock), findsOneWidget);
    expect(find.byKey(const ValueKey('document-icon-square')), findsOneWidget);
    expect(find.byTooltip('Scollega'), findsOneWidget);
    expect(find.text('Allega documento'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  dbTest('sezione Documenti senza documenti: solo Allega, scuro', (
    tester,
  ) async {
    await prepare(tester);
    await pumpNarrow(
      tester,
      SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: ItemDocumentsSection(tripId: tripId, itemId: 'nessuna'),
      ),
      brightness: Brightness.dark,
    );
    expect(find.byType(ListBlock), findsNothing);
    expect(find.text('Allega documento'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  dbTest('Spese: titolo grande, 320 px 1,5x', (tester) async {
    await prepare(tester);
    await pumpNarrow(tester, ExpensesScreen(tripId: tripId));
    expect(find.widgetWithText(PageTitle, 'Spese'), findsOneWidget);
    // "Spese" una volta sola: il segnaposto non ripete il titolo.
    expect(find.text('Spese'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
