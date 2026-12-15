import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/gestures.dart' show kLongPressTimeout;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/app/app.dart';
import 'package:tplanner/app/router.dart';
import 'package:tplanner/core/widgets/round_back_button.dart';
import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/core/utils/clock.dart';
import 'package:tplanner/features/checklist/data/checklist_repository.dart';
import 'package:tplanner/features/checklist/data/checklist_tables.dart';
import 'package:tplanner/features/checklist/ui/checklist_checkbox.dart';
import 'package:tplanner/features/checklist/ui/checklist_item_form_screen.dart';
import 'package:tplanner/features/checklist/ui/checklist_item_row.dart';
import 'package:tplanner/features/checklist/ui/checklist_screen.dart';
import 'package:tplanner/features/documents/data/document_file_store.dart';
import 'package:tplanner/features/documents/data/document_providers.dart';
import 'package:tplanner/features/documents/data/document_repository.dart';
import 'package:tplanner/features/documents/data/document_source_picker.dart';
import 'package:tplanner/features/documents/data/screen_brightness_controller.dart';
import 'package:tplanner/features/documents/ui/document_form_screen.dart';
import 'package:tplanner/features/documents/ui/document_viewer_screen.dart';
import 'package:tplanner/features/trips/data/trip_providers.dart';
import 'package:tplanner/features/trips/data/trip_repository.dart';
import 'package:tplanner/features/trips/ui/trip_shell.dart';

import '../../helpers/fixed_categories.dart';
import '../../helpers/settle.dart';
import '../documents/documents_test_helpers.dart';

void main() {
  late AppDatabase db;
  late Directory tmp;
  late Directory base;
  late DocumentRepository docs;
  late ChecklistRepository checklist;
  late FakeDocumentSourcePicker picker;
  late String tripId;

  /// ID delle voci per titolo.
  late Map<String, String> itemIds;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('tplanner_checklist_docs_');
    base = Directory('${tmp.path}/app')..createSync();
    picker = FakeDocumentSourcePicker();
  });

  tearDown(() => tmp.deleteSync(recursive: true));

  /// Viaggio con le voci [items] in "Preparazione viaggio", nell'ordine;
  /// apre l'app vera sulla scheda Checklist.
  Future<void> openApp(
    WidgetTester tester, {
    List<String> items = const ['Voli', 'Hotel'],
    bool manual = false,
    DateTime? dueDate,
    double width = 400,
  }) async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    db = AppDatabase(NativeDatabase.memory());
    final store = DocumentFileStore(() async => base);
    docs = DocumentRepository(db, store);
    checklist = ChecklistRepository(db);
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
    final categoryId = (await tester.runAsync(
      () => fixedCategoryId(db, tripId),
    ))!;
    if (manual) {
      await tester.runAsync(
        () => checklist.setSortMode(categoryId, ChecklistSortMode.manual),
      );
    }
    itemIds = {};
    for (final title in items) {
      itemIds[title] = (await tester.runAsync(
        () => checklist.createItem(
          tripId: tripId,
          categoryId: categoryId,
          title: title,
          dueDate: dueDate,
        ),
      ))!;
    }

    tester.view.physicalSize = Size(width * 3, 3600);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          clockProvider.overrideWithValue(() => DateTime(2027, 5, 10, 9)),
          documentFileStoreProvider.overrideWithValue(store),
          documentSourcePickerProvider.overrideWithValue(picker),
          screenBrightnessControllerProvider.overrideWithValue(_NoBrightness()),
          documentPdfViewProvider.overrideWithValue(
            (file, onError) => const Text('Vista PDF'),
          ),
        ],
        child: const TPlannerApp(),
      ),
    );
    appRouter.go('/trips/$tripId/checklist');
    await settleIo(tester);
  }

  Future<String> addDocument(
    WidgetTester tester,
    String title, {
    String file = 'doc.pdf',
    String? checklistItemId,
  }) async {
    final path = writeSource(tmp, file);
    return (await tester.runAsync(
      () => docs.createDocument(
        tripId: tripId,
        sourcePath: path,
        title: title,
        checklistItemId: checklistItemId,
      ),
    ))!;
  }

  Future<List<Document>> savedDocuments(WidgetTester tester) async =>
      (await tester.runAsync(() => docs.watchDocuments(tripId).first))!;

  /// La riga della voce [title].
  Finder rowOf(String title) => find.ancestor(
    of: find.text(title),
    matching: find.byType(ChecklistItemRow),
  );

  /// La graffetta della voce [title].
  Finder clipOf(String title) => find.descendant(
    of: rowOf(title),
    matching: find.byTooltip('Documenti allegati'),
  );

  /// La casella da spuntare della voce [title].
  Finder circleOf(String title) => find.descendant(
    of: rowOf(title),
    matching: find.byType(ChecklistCheckbox),
  );

  /// Il pulsante [label] nella barra in basso.
  Finder snackButton(String label) => find.descendant(
    of: find.byType(SnackBar),
    matching: find.widgetWithText(TextButton, label),
  );

  String locationOf(WidgetTester tester, Finder page) =>
      GoRouterState.of(tester.element(page)).uri.toString();

  group('barra dopo la spunta', () {
    testWidgets('spunta: "completata" con Allega e Annulla', (tester) async {
      await openApp(tester);
      await tester.tap(circleOf('Voli'));
      await settleIo(tester);

      expect(find.text('«Voli» completata'), findsOneWidget);
      expect(snackButton('Allega'), findsOneWidget);
      expect(snackButton('Annulla'), findsOneWidget);

      // Annulla come prima: la voce torna da fare.
      await tester.tap(snackButton('Annulla'));
      await settleIo(tester);
      final items = (await tester.runAsync(
        () => checklist.watchItems(tripId).first,
      ))!;
      expect(items.firstWhere((i) => i.title == 'Voli').done, isFalse);
      expect(find.byType(SnackBar), findsNothing);
      await closeDatabase(tester, db.close);
    });

    testWidgets('Allega dopo essere usciti dal viaggio: niente errori, '
        'non si apre niente', (tester) async {
      await openApp(tester);
      await tester.tap(circleOf('Voli'));
      await settleIo(tester);
      expect(snackButton('Allega'), findsOneWidget);

      // La barra sta nel ScaffoldMessenger dell'app: sopravvive alla
      // Checklist per qualche secondo.
      appRouter.go('/trips');
      await settleIo(tester);
      expect(find.byType(ChecklistScreen), findsNothing);
      expect(snackButton('Allega'), findsOneWidget);

      await tester.tap(snackButton('Allega'));
      await settleIo(tester);
      expect(tester.takeException(), isNull);
      expect(find.text('Da File'), findsNothing);
      expect(find.byType(DocumentFormScreen), findsNothing);
      await closeDatabase(tester, db.close);
    });

    testWidgets('togliere la spunta: niente Allega', (tester) async {
      await openApp(tester);
      await tester.runAsync(() => checklist.setDone(itemIds['Voli']!, true));
      await settleIo(tester);
      await tester.tap(find.text('Completata (1)'));
      await settleIo(tester);

      await tester.tap(circleOf('Voli'));
      await settleIo(tester);

      expect(find.text('Allega'), findsNothing);
      await closeDatabase(tester, db.close);
    });

    testWidgets('Allega → Da File → Salva: documento collegato alla voce e '
        'graffetta sulla riga', (tester) async {
      await openApp(tester);
      picker.file = writeSource(tmp, 'Biglietti aerei.pdf');
      await tester.tap(circleOf('Voli'));
      await settleIo(tester);

      await tester.tap(snackButton('Allega'));
      await settle(tester);
      // La barra se ne va subito.
      expect(find.byType(SnackBar), findsNothing);
      expect(find.text('Da File'), findsOneWidget);
      expect(find.text('Da Foto'), findsOneWidget);
      expect(find.text('Già nel viaggio'), findsNothing);
      await tester.tap(find.text('Da File'));
      await settleIo(tester);

      expect(find.byType(DocumentFormScreen), findsOneWidget);
      // Il percorso del file non finisce nell'indirizzo, la voce sì.
      expect(
        locationOf(tester, find.byType(DocumentFormScreen)),
        '/trips/$tripId/checklist/documents/new'
        '?checklistItem=${itemIds['Voli']}',
      );
      await tester.tap(
        find.descendant(of: find.byType(AppBar), matching: find.text('Salva')),
      );
      await settleIo(tester);

      expect(find.byType(DocumentFormScreen), findsNothing);
      expect(find.byType(ChecklistScreen), findsOneWidget);
      final saved = (await savedDocuments(tester)).single;
      expect(saved.title, 'Biglietti aerei');
      expect(saved.checklistItemId, itemIds['Voli']);
      expect(saved.itemId, isNull);

      // La voce è tra le Completate: aperto il gruppo, ha la graffetta.
      await tester.tap(find.text('Completata (1)'));
      await settleIo(tester);
      expect(clipOf('Voli'), findsOneWidget);
      expect(clipOf('Hotel'), findsNothing);
      await closeDatabase(tester, db.close);
    });

    testWidgets('due spunte di seguito: Allega collega alla seconda voce', (
      tester,
    ) async {
      await openApp(tester);
      picker.file = writeSource(tmp, 'Conferma.pdf');
      await tester.tap(circleOf('Voli'));
      await settleIo(tester);
      await tester.tap(circleOf('Hotel'));
      await settleIo(tester);

      expect(find.text('«Hotel» completata'), findsOneWidget);
      expect(snackButton('Allega'), findsOneWidget);
      await tester.tap(snackButton('Allega'));
      await settle(tester);
      await tester.tap(find.text('Da File'));
      await settleIo(tester);
      expect(
        locationOf(tester, find.byType(DocumentFormScreen)),
        endsWith('?checklistItem=${itemIds['Hotel']}'),
      );
      await tester.tap(
        find.descendant(of: find.byType(AppBar), matching: find.text('Salva')),
      );
      await settleIo(tester);

      expect(
        (await savedDocuments(tester)).single.checklistItemId,
        itemIds['Hotel'],
      );
      await closeDatabase(tester, db.close);
    });

    testWidgets('Allega e poi chiudere il foglio: nessun modulo', (
      tester,
    ) async {
      await openApp(tester);
      await tester.tap(circleOf('Voli'));
      await settleIo(tester);
      await tester.tap(snackButton('Allega'));
      await settle(tester);
      picker.file = null;
      await tester.tap(find.text('Da File'));
      await settleIo(tester);

      expect(find.byType(DocumentFormScreen), findsNothing);
      expect(await savedDocuments(tester), isEmpty);
      await closeDatabase(tester, db.close);
    });
  });

  group('graffetta sulla riga', () {
    testWidgets('un documento: apre il visualizzatore, indietro torna alla '
        'Checklist', (tester) async {
      await openApp(tester);
      await addDocument(
        tester,
        'Biglietti aerei',
        checklistItemId: itemIds['Voli'],
      );
      await settleIo(tester);

      expect(clipOf('Voli'), findsOneWidget);
      expect(clipOf('Hotel'), findsNothing);
      await tester.tap(clipOf('Voli'));
      await settleIo(tester);

      expect(find.byType(DocumentViewerScreen), findsOneWidget);
      expect(
        locationOf(tester, find.byType(DocumentViewerScreen)),
        startsWith('/trips/$tripId/checklist/documents/'),
      );
      // Il tocco non è arrivato alla riga: la voce non è cambiata.
      final items = (await tester.runAsync(
        () => checklist.watchItems(tripId).first,
      ))!;
      expect(items.every((i) => !i.done), isTrue);

      await tester.tap(find.byType(RoundBackButton));
      await settleIo(tester);
      expect(find.byType(DocumentViewerScreen), findsNothing);
      expect(find.byType(ChecklistScreen), findsOneWidget);
      final shell = tester.widget<TripShell>(
        find.byType(TripShell, skipOffstage: false),
      );
      expect(shell.navigationShell.currentIndex, 2);
      await closeDatabase(tester, db.close);
    });

    testWidgets('schermo stretto (320): titolo lungo, scadenza passata, '
        'graffetta e maniglia senza sforare', (tester) async {
      const long =
          'Prenotare i biglietti aerei di andata e ritorno per tutto il '
          'gruppo con bagaglio in stiva';
      await openApp(
        tester,
        items: const [long, 'Hotel'],
        manual: true,
        dueDate: DateTime.utc(2027, 5, 1),
        width: 320,
      );
      await addDocument(tester, 'Biglietto', checklistItemId: itemIds[long]);
      await settleIo(tester);

      expect(clipOf(long), findsOneWidget);
      expect(find.byIcon(Icons.warning_amber), findsNWidgets(2));
      expect(tester.takeException(), isNull);

      // Anche la barra con due azioni sta nello schermo.
      await tester.tap(circleOf(long));
      await settleIo(tester);
      expect(snackButton('Allega'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await closeDatabase(tester, db.close);
    });

    testWidgets('due documenti: foglio di scelta', (tester) async {
      await openApp(tester);
      await addDocument(tester, 'Andata', checklistItemId: itemIds['Voli']);
      await addDocument(
        tester,
        'Ritorno',
        file: 'r.png',
        checklistItemId: itemIds['Voli'],
      );
      await settleIo(tester);

      await tester.tap(clipOf('Voli'));
      await settleIo(tester);
      expect(find.byType(DocumentViewerScreen), findsNothing);
      expect(find.text('Quale documento?'), findsOneWidget);
      await tester.tap(find.text('Ritorno'));
      await settleIo(tester);
      expect(find.byType(DocumentViewerScreen), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.text('Ritorno'),
        ),
        findsOneWidget,
      );
      await closeDatabase(tester, db.close);
    });

    testWidgets('voce nel gruppo Completate: graffetta che apre il documento', (
      tester,
    ) async {
      await openApp(tester);
      await addDocument(tester, 'Biglietto', checklistItemId: itemIds['Voli']);
      await tester.runAsync(() => checklist.setDone(itemIds['Voli']!, true));
      await settleIo(tester);
      await tester.tap(find.text('Completata (1)'));
      await settleIo(tester);

      expect(clipOf('Voli'), findsOneWidget);
      await tester.tap(clipOf('Voli'));
      await settleIo(tester);
      expect(find.byType(DocumentViewerScreen), findsOneWidget);
      await closeDatabase(tester, db.close);
    });

    testWidgets('swipe a sinistra e Annulla: la graffetta torna', (
      tester,
    ) async {
      await openApp(tester);
      await addDocument(tester, 'Biglietto', checklistItemId: itemIds['Voli']);
      await settleIo(tester);

      await tester.drag(find.text('Voli'), const Offset(-600, 0));
      await settleIo(tester);
      expect(find.text('Voli'), findsNothing);
      expect(find.text('«Voli» eliminata'), findsOneWidget);
      // Nella barra dell'eliminazione non c'è Allega.
      expect(find.text('Allega'), findsNothing);

      await tester.tap(find.text('Annulla'));
      await settleIo(tester);
      expect(clipOf('Voli'), findsOneWidget);
      expect(
        (await savedDocuments(tester)).single.checklistItemId,
        itemIds['Voli'],
      );
      expect(tester.takeException(), isNull);
      await closeDatabase(tester, db.close);
    });

    testWidgets('swipe a destra su una riga con graffetta: spunta', (
      tester,
    ) async {
      await openApp(tester);
      await addDocument(tester, 'Biglietto', checklistItemId: itemIds['Voli']);
      await settleIo(tester);

      await tester.drag(find.text('Voli'), const Offset(600, 0));
      await settleIo(tester);
      final items = (await tester.runAsync(
        () => checklist.watchItems(tripId).first,
      ))!;
      expect(items.firstWhere((i) => i.title == 'Voli').done, isTrue);
      expect(find.text('«Voli» completata'), findsOneWidget);
      await closeDatabase(tester, db.close);
    });

    testWidgets('swipe partendo dalla graffetta: elimina, non apre', (
      tester,
    ) async {
      await openApp(tester);
      await addDocument(tester, 'Biglietto', checklistItemId: itemIds['Voli']);
      await settleIo(tester);

      await tester.drag(clipOf('Voli'), const Offset(-600, 0));
      await settleIo(tester);
      expect(find.byType(DocumentViewerScreen), findsNothing);
      expect(find.text('«Voli» eliminata'), findsOneWidget);
      await closeDatabase(tester, db.close);
    });

    // Anche la pressione lunga sulla graffetta solleva la riga.
    for (final fromClip in [false, true]) {
      testWidgets('trascinare una riga con graffetta la sposta '
          '(${fromClip ? 'dalla graffetta' : 'dal titolo'})', (tester) async {
        await openApp(tester, manual: true);
        await addDocument(
          tester,
          'Biglietto',
          checklistItemId: itemIds['Voli'],
        );
        await settleIo(tester);

        final from = tester.getCenter(
          fromClip ? clipOf('Voli') : find.text('Voli'),
        );
        final to = tester.getBottomLeft(rowOf('Hotel')) + const Offset(100, -4);
        final gesture = await tester.startGesture(from);
        await tester.pump(
          kLongPressTimeout + const Duration(milliseconds: 100),
        );
        for (var i = 0; i < 12; i++) {
          await gesture.moveBy((to - from) / 12);
          await tester.pump(const Duration(milliseconds: 16));
        }
        await gesture.up();
        await settleIo(tester);

        final items = (await tester.runAsync(
          () => checklist.watchItems(tripId).first,
        ))!..sort((a, b) => a.position.compareTo(b.position));
        expect([for (final i in items) i.title], ['Hotel', 'Voli']);
        expect(clipOf('Voli'), findsOneWidget);
        expect(find.byType(DocumentViewerScreen), findsNothing);
        expect(tester.takeException(), isNull);
        await closeDatabase(tester, db.close);
      });
    }

    testWidgets('documento eliminato: pagina chiusa e graffetta sparita', (
      tester,
    ) async {
      await openApp(tester);
      await addDocument(tester, 'Biglietto', checklistItemId: itemIds['Voli']);
      await settleIo(tester);
      await tester.tap(clipOf('Voli'));
      await settleIo(tester);

      await tester.tap(find.byTooltip('Modifica'));
      await settleIo(tester);
      expect(
        locationOf(tester, find.byType(DocumentFormScreen)),
        startsWith('/trips/$tripId/checklist/documents/'),
      );
      await tester.tap(find.text('Elimina'));
      await settle(tester);
      await tester.tap(find.text('Elimina').last);
      await settleIo(tester);

      expect(find.byType(DocumentFormScreen), findsNothing);
      expect(find.byType(DocumentViewerScreen), findsNothing);
      expect(find.byType(ChecklistScreen), findsOneWidget);
      expect(clipOf('Voli'), findsNothing);
      await closeDatabase(tester, db.close);
    });
  });

  group('sezione Documenti nel modulo della voce', () {
    Future<void> openItemForm(WidgetTester tester, String title) async {
      await tester.tap(find.text(title));
      await settleIo(tester);
      expect(find.byType(ChecklistItemFormScreen), findsOneWidget);
    }

    testWidgets('voce nuova: la sezione non c\'è', (tester) async {
      await openApp(tester);
      await tester.tap(find.text('Nuova voce'));
      await settleIo(tester);

      expect(find.byType(ChecklistItemFormScreen), findsOneWidget);
      expect(find.text('Allega documento'), findsNothing);
      await closeDatabase(tester, db.close);
    });

    testWidgets('Allega → Già nel viaggio collega; Scollega toglie', (
      tester,
    ) async {
      await openApp(tester);
      await addDocument(tester, 'Già qui', checklistItemId: itemIds['Voli']);
      final otherId = await addDocument(tester, 'Prenotazione');
      await openItemForm(tester, 'Voli');

      expect(find.text('Documenti'), findsOneWidget);
      expect(find.text('Già qui'), findsOneWidget);
      await tester.tap(find.text('Allega documento'));
      await settle(tester);
      expect(find.text('Da File'), findsOneWidget);
      await tester.tap(find.text('Già nel viaggio'));
      await settle(tester);

      // Solo i documenti non ancora collegati a questa voce.
      expect(find.text('Prenotazione'), findsOneWidget);
      expect(find.text('Già qui'), findsOneWidget);
      await tester.tap(find.text('Prenotazione'));
      await settleIo(tester);

      var saved = await savedDocuments(tester);
      expect(
        saved.firstWhere((d) => d.id == otherId).checklistItemId,
        itemIds['Voli'],
      );
      expect(find.byType(ChecklistItemFormScreen), findsOneWidget);
      expect(find.text('Prenotazione'), findsOneWidget);

      await tester.tap(
        find.descendant(
          of: find.widgetWithText(ListTile, 'Prenotazione'),
          matching: find.byTooltip('Scollega'),
        ),
      );
      await settleIo(tester);
      saved = await savedDocuments(tester);
      expect(saved.firstWhere((d) => d.id == otherId).checklistItemId, isNull);
      expect(find.text('Prenotazione'), findsNothing);
      expect(find.byType(ChecklistItemFormScreen), findsOneWidget);
      await closeDatabase(tester, db.close);
    });

    testWidgets('Già nel viaggio: un documento di un\'altra voce mostra '
        'dove è collegato', (tester) async {
      await openApp(tester);
      await addDocument(tester, 'Conferma', checklistItemId: itemIds['Hotel']);
      await openItemForm(tester, 'Voli');

      await tester.tap(find.text('Allega documento'));
      await settle(tester);
      await tester.tap(find.text('Già nel viaggio'));
      await settle(tester);

      expect(find.text('Checklist · Hotel'), findsOneWidget);
      await closeDatabase(tester, db.close);
    });

    testWidgets('Allega → Da File: modulo con la voce collegata, tocco sul '
        'documento resta nella Checklist', (tester) async {
      await openApp(tester);
      await openItemForm(tester, 'Voli');
      picker.file = writeSource(tmp, 'Biglietti.pdf');

      await tester.tap(find.text('Allega documento'));
      await settle(tester);
      await tester.tap(find.text('Da File'));
      await settleIo(tester);
      expect(
        locationOf(tester, find.byType(DocumentFormScreen)),
        '/trips/$tripId/checklist/documents/new'
        '?checklistItem=${itemIds['Voli']}',
      );
      await tester.tap(
        find.descendant(of: find.byType(AppBar), matching: find.text('Salva')),
      );
      await settleIo(tester);

      expect(find.byType(ChecklistItemFormScreen), findsOneWidget);
      expect(
        (await savedDocuments(tester)).single.checklistItemId,
        itemIds['Voli'],
      );
      await tester.tap(find.text('Biglietti'));
      await settleIo(tester);
      expect(find.byType(DocumentViewerScreen), findsOneWidget);
      expect(
        locationOf(tester, find.byType(DocumentViewerScreen)),
        startsWith('/trips/$tripId/checklist/documents/'),
      );
      await tester.tap(find.byType(RoundBackButton));
      await settleIo(tester);
      expect(find.byType(ChecklistItemFormScreen), findsOneWidget);
      await closeDatabase(tester, db.close);
    });
  });
}

/// Luminosità che non fa niente.
class _NoBrightness implements ScreenBrightnessController {
  @override
  Future<void> setMax() async {}

  @override
  Future<void> reset() async {}
}
