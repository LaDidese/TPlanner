import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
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
import 'package:tplanner/features/itinerary/ui/item_form_screen.dart';
import 'package:tplanner/features/itinerary/ui/itinerary_day_screen.dart';
import 'package:tplanner/features/trips/data/trip_providers.dart';
import 'package:tplanner/features/trips/data/trip_repository.dart';
import 'package:tplanner/features/trips/ui/trip_shell.dart';

import '../../helpers/fixed_categories.dart';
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
  late String itemId;
  late _NoBrightness brightness;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('tplanner_item_docs_');
    base = Directory('${tmp.path}/app')..createSync();
    picker = FakeDocumentSourcePicker();
    brightness = _NoBrightness();
  });

  tearDown(() => tmp.deleteSync(recursive: true));

  /// Viaggio dal 13 al 15 maggio 2027 con la voce "Treno" il 13 alle 9:00.
  /// Avvia l'app vera sulla scheda Itinerario.
  Future<void> openApp(WidgetTester tester) async {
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
      ),
    ))!;
    itemId = (await tester.runAsync(
      () => itinerary.createItem(
        tripId: tripId,
        date: DateTime(2027, 5, 13),
        startMinutes: 9 * 60,
        kind: ItemKind.transport,
        title: 'Treno',
      ),
    ))!;

    // Schermo alto come un telefono: il modulo della voce sta tutto.
    tester.view.physicalSize = const Size(1200, 3600);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          clockProvider.overrideWithValue(() => DateTime(2027, 5, 10, 9)),
          documentFileStoreProvider.overrideWithValue(store),
          documentSourcePickerProvider.overrideWithValue(picker),
          screenBrightnessControllerProvider.overrideWithValue(brightness),
          documentPdfViewProvider.overrideWithValue(
            (file, onError) => const Text('Vista PDF'),
          ),
        ],
        child: const TPlannerApp(),
      ),
    );
    appRouter.go('/trips/$tripId/itinerary');
    await settleIo(tester);
  }

  /// Dalla scheda Itinerario apre il Giorno 1, come farebbe l'utente.
  Future<void> openDay(WidgetTester tester) async {
    await tester.tap(find.textContaining('Giorno 1'));
    await settleIo(tester);
    expect(find.byType(ItineraryDayScreen), findsOneWidget);
  }

  /// Dal Giorno 1 apre il modulo della voce "Treno".
  Future<void> openItemForm(WidgetTester tester) async {
    await openDay(tester);
    await tester.tap(find.text('Treno'));
    await settleIo(tester);
    expect(find.byType(ItemFormScreen), findsOneWidget);
  }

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

  Future<List<Document>> savedDocuments(WidgetTester tester) async =>
      (await tester.runAsync(() => docs.watchDocuments(tripId).first))!;

  Finder ticketButton() => find.byTooltip('Apri il biglietto');

  /// L'indirizzo della pagina [page] (quello con cui è stata aperta).
  String locationOf(WidgetTester tester, Finder page) =>
      GoRouterState.of(tester.element(page)).uri.toString();

  group('pulsante biglietto nella riga della voce', () {
    testWidgets('senza documenti non c\'è', (tester) async {
      await openApp(tester);
      await addDocument(tester, 'Non collegato');
      await openDay(tester);

      expect(find.text('Treno'), findsOneWidget);
      expect(ticketButton(), findsNothing);
      await closeDatabase(tester, db.close);
    });

    testWidgets(
      'un documento: apre il visualizzatore, indietro torna al giorno',
      (tester) async {
        await openApp(tester);
        await addDocument(tester, 'Biglietto Frecciarossa', itemId: itemId);
        await openDay(tester);

        expect(ticketButton(), findsOneWidget);
        await tester.tap(ticketButton());
        await settleIo(tester);

        expect(find.byType(DocumentViewerScreen), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(AppBar),
            matching: find.text('Biglietto Frecciarossa'),
          ),
          findsOneWidget,
        );
        // Si resta nella scheda Itinerario: niente salto ad Altro.
        expect(
          locationOf(tester, find.byType(DocumentViewerScreen)),
          startsWith('/trips/$tripId/itinerary/documents/'),
        );

        await tester.tap(find.byType(RoundBackButton));
        await settleIo(tester);

        expect(find.byType(DocumentViewerScreen), findsNothing);
        expect(find.byType(ItineraryDayScreen), findsOneWidget);
        expect(
          locationOf(tester, find.byType(ItineraryDayScreen)),
          startsWith('/trips/$tripId/itinerary/days/'),
        );
        // Sotto, la barra in basso è ancora sulla scheda Itinerario.
        final shell = tester.widget<TripShell>(
          find.byType(TripShell, skipOffstage: false),
        );
        expect(shell.navigationShell.currentIndex, 1);
        await closeDatabase(tester, db.close);
      },
    );

    testWidgets(
      'due documenti: foglio con i due titoli, tocco → visualizzatore',
      (tester) async {
        await openApp(tester);
        await addDocument(tester, 'Andata', itemId: itemId);
        await addDocument(tester, 'Ricevuta', file: 'r.png', itemId: itemId);
        await openDay(tester);

        expect(ticketButton(), findsOneWidget);
        await tester.tap(ticketButton());
        await settleIo(tester);

        expect(find.byType(DocumentViewerScreen), findsNothing);
        expect(find.text('Andata'), findsOneWidget);
        expect(find.text('Ricevuta'), findsOneWidget);
        // Titolo e tipo.
        expect(find.text('PDF'), findsOneWidget);
        expect(find.text('Immagine'), findsOneWidget);

        await tester.tap(find.text('Andata'));
        await settleIo(tester);
        expect(find.byType(DocumentViewerScreen), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(AppBar),
            matching: find.text('Andata'),
          ),
          findsOneWidget,
        );
        await closeDatabase(tester, db.close);
      },
    );
  });

  group('sezione Documenti nel modulo della voce', () {
    testWidgets('voce nuova: la sezione non c\'è', (tester) async {
      await openApp(tester);
      await tester.tap(find.text('Nuova voce'));
      await settleIo(tester);

      expect(find.byType(ItemFormScreen), findsOneWidget);
      expect(find.text('Allega documento'), findsNothing);
      await closeDatabase(tester, db.close);
    });

    testWidgets('voce esistente: Allega → Già nel viaggio collega', (
      tester,
    ) async {
      await openApp(tester);
      await addDocument(tester, 'Già collegato', itemId: itemId);
      final otherId = await addDocument(tester, 'Prenotazione');
      await openItemForm(tester);

      expect(find.text('Documenti'), findsOneWidget);
      expect(find.text('Già collegato'), findsOneWidget);
      await tester.tap(find.text('Allega documento'));
      await settle(tester);
      expect(find.text('Da File'), findsOneWidget);
      expect(find.text('Da Foto'), findsOneWidget);
      await tester.tap(find.text('Già nel viaggio'));
      await settle(tester);

      // Il foglio propone solo i documenti non ancora collegati qui.
      expect(find.text('Prenotazione'), findsOneWidget);
      expect(find.text('Già collegato'), findsOneWidget);
      await tester.tap(find.text('Prenotazione'));
      await settleIo(tester);

      final saved = await savedDocuments(tester);
      expect(saved.firstWhere((d) => d.id == otherId).itemId, itemId);
      // Il modulo resta aperto e mostra il nuovo collegato.
      expect(find.byType(ItemFormScreen), findsOneWidget);
      expect(find.text('Prenotazione'), findsOneWidget);
      await closeDatabase(tester, db.close);
    });

    testWidgets('Scollega toglie il collegamento', (tester) async {
      await openApp(tester);
      await addDocument(tester, 'Biglietto', itemId: itemId);
      await openItemForm(tester);

      await tester.tap(find.byTooltip('Scollega'));
      await settleIo(tester);

      expect((await savedDocuments(tester)).single.itemId, isNull);
      expect(find.text('Biglietto'), findsNothing);
      expect(find.byType(ItemFormScreen), findsOneWidget);
      await closeDatabase(tester, db.close);
    });

    testWidgets('tocco su un documento collegato: visualizzatore e Modifica '
        'restano nell\'Itinerario', (tester) async {
      await openApp(tester);
      final docId = await addDocument(tester, 'Biglietto', itemId: itemId);
      await openItemForm(tester);

      await tester.tap(find.text('Biglietto'));
      await settleIo(tester);
      expect(find.byType(DocumentViewerScreen), findsOneWidget);

      await tester.tap(find.byTooltip('Modifica'));
      await settleIo(tester);
      expect(find.byType(DocumentFormScreen), findsOneWidget);
      expect(
        locationOf(tester, find.byType(DocumentFormScreen)),
        '/trips/$tripId/itinerary/documents/$docId/edit',
      );
      await tester.tap(find.byType(RoundBackButton).last);
      await settleIo(tester);
      expect(find.byType(DocumentViewerScreen), findsOneWidget);

      await tester.tap(find.byType(RoundBackButton));
      await settleIo(tester);
      expect(find.byType(ItemFormScreen), findsOneWidget);
      await closeDatabase(tester, db.close);
    });

    testWidgets('Già nel viaggio: un documento di un\'altra voce mostra '
        'dove è collegato', (tester) async {
      await openApp(tester);
      final otherItem = (await tester.runAsync(
        () => itinerary.createItem(
          tripId: tripId,
          date: DateTime(2027, 5, 14),
          startMinutes: 10 * 60,
          kind: ItemKind.activity,
          title: 'Museo',
        ),
      ))!;
      await addDocument(tester, 'Ingresso', itemId: otherItem);
      await addDocument(tester, 'Libero');
      await openItemForm(tester);

      await tester.tap(find.text('Allega documento'));
      await settle(tester);
      await tester.tap(find.text('Già nel viaggio'));
      await settle(tester);

      expect(find.text('Giorno 2 · Museo'), findsOneWidget);
      await closeDatabase(tester, db.close);
    });

    testWidgets('Già nel viaggio: un documento solo della checklist mostra '
        '"Checklist · titolo"', (tester) async {
      await openApp(tester);
      final checklistItem = (await tester.runAsync(() async {
        final repo = ChecklistRepository(db);
        final category = await fixedCategoryId(db, tripId);
        return repo.createItem(
          tripId: tripId,
          categoryId: category,
          title: 'Hotel',
        );
      }))!;
      final docId = await addDocument(tester, 'Conferma');
      await tester.runAsync(
        () => docs.linkToChecklistItem(docId, checklistItem),
      );
      await openItemForm(tester);

      await tester.tap(find.text('Allega documento'));
      await settle(tester);
      await tester.tap(find.text('Già nel viaggio'));
      await settle(tester);

      expect(find.text('Checklist · Hotel'), findsOneWidget);
      await closeDatabase(tester, db.close);
    });

    testWidgets('Modifica dal visualizzatore con il QR acceso: luminosità '
        'ripristinata', (tester) async {
      await openApp(tester);
      await addDocument(tester, 'Biglietto', itemId: itemId);
      await openItemForm(tester);
      await tester.tap(find.text('Biglietto'));
      await settleIo(tester);

      await tester.tap(find.byTooltip('Mostra QR'));
      await tester.pump();
      expect(brightness.calls, ['setMax']);
      await tester.tap(find.byTooltip('Modifica'));
      await settleIo(tester);

      expect(find.byType(DocumentFormScreen), findsOneWidget);
      expect(brightness.calls, ['setMax', 'reset']);
      await closeDatabase(tester, db.close);
    });

    testWidgets('Allega → Da File: modulo con la voce già scelta', (
      tester,
    ) async {
      await openApp(tester);
      await openItemForm(tester);
      picker.file = writeSource(tmp, 'Biglietto treno.pdf');

      await tester.tap(find.text('Allega documento'));
      await settle(tester);
      await tester.tap(find.text('Da File'));
      await settleIo(tester);

      expect(find.byType(DocumentFormScreen), findsOneWidget);
      // Il percorso del file non finisce nell'indirizzo, la voce sì.
      expect(
        locationOf(tester, find.byType(DocumentFormScreen)),
        '/trips/$tripId/itinerary/documents/new?item=$itemId',
      );
      await tester.tap(
        find.descendant(of: find.byType(AppBar), matching: find.text('Salva')),
      );
      await settleIo(tester);

      expect(find.byType(DocumentFormScreen), findsNothing);
      expect(find.byType(ItemFormScreen), findsOneWidget);
      expect(find.text('Biglietto treno'), findsOneWidget);
      expect((await savedDocuments(tester)).single.itemId, itemId);
      await closeDatabase(tester, db.close);
    });

    testWidgets(
      'voce cancellata: il documento resta in Documenti senza collegamento',
      (tester) async {
        await openApp(tester);
        await addDocument(tester, 'Biglietto', itemId: itemId);
        await openItemForm(tester);

        await tester.tap(find.text('Elimina'));
        await settle(tester);
        await tester.tap(find.text('Elimina').last);
        await settleIo(tester);

        final saved = (await savedDocuments(tester)).single;
        expect(saved.title, 'Biglietto');
        expect(saved.itemId, isNull);

        appRouter.go('/trips/$tripId/more/documents');
        await settleIo(tester);
        expect(find.byType(DocumentsScreen), findsOneWidget);
        final tile = tester.widget<ListTile>(
          find.widgetWithText(ListTile, 'Biglietto'),
        );
        expect(tile.subtitle, isNull);
        await closeDatabase(tester, db.close);
      },
    );
  });
}

/// Luminosità che non fa niente.
class _NoBrightness implements ScreenBrightnessController {
  final calls = <String>[];

  @override
  Future<void> setMax() async => calls.add('setMax');

  @override
  Future<void> reset() async => calls.add('reset');
}
