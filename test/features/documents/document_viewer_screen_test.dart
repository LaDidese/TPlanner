import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/core/widgets/round_back_button.dart';
import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/core/utils/clock.dart';
import 'package:tplanner/features/documents/data/document_file_store.dart';
import 'package:tplanner/features/documents/data/document_providers.dart';
import 'package:tplanner/features/documents/data/document_repository.dart';
import 'package:tplanner/features/documents/data/document_source_picker.dart';
import 'package:tplanner/features/documents/data/screen_brightness_controller.dart';
import 'package:tplanner/features/documents/ui/document_viewer_screen.dart';
import 'package:tplanner/features/trips/data/trip_providers.dart';
import 'package:tplanner/features/trips/data/trip_repository.dart';

import '../../helpers/localized_app.dart';
import '../../helpers/settle.dart';
import 'documents_test_helpers.dart';

/// Due immagini PNG vere di 1×1 pixel (rossa e blu): devono potersi
/// decodificare, altrimenti il visualizzatore le tratta come illeggibili.
final _redPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGP4z8AAAAMBAQDJ/pLvAAAAAElFTkSuQmCC',
);
final _bluePng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGNgYPgPAAEDAQAIicLsAAAAAElFTkSuQmCC',
);

/// Luminosità finta: registra le chiamate in ordine.
class FakeBrightness implements ScreenBrightnessController {
  final calls = <String>[];

  @override
  Future<void> setMax() async => calls.add('setMax');

  @override
  Future<void> reset() async => calls.add('reset');
}

void main() {
  late AppDatabase db;
  late Directory tmp;
  late Directory base;
  late DocumentRepository docs;
  late FakeDocumentSourcePicker picker;
  late FakeBrightness brightness;
  late String tripId;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('tplanner_doc_viewer_');
    base = Directory('${tmp.path}/app')..createSync();
    picker = FakeDocumentSourcePicker();
    brightness = FakeBrightness();
  });

  tearDown(() => tmp.deleteSync(recursive: true));

  Future<void> prepare(WidgetTester tester) async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    db = AppDatabase(NativeDatabase.memory());
    docs = DocumentRepository(db, DocumentFileStore(() async => base));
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
  }

  Future<String> addDocument(
    WidgetTester tester,
    String title, {
    String file = 'biglietto.png',
    List<int>? bytes,
  }) async {
    final path = writeSource(tmp, file, bytes ?? _redPng);
    return (await tester.runAsync(
      () => docs.createDocument(tripId: tripId, sourcePath: path, title: title),
    ))!;
  }

  /// Apre il visualizzatore sopra una pagina vuota. La vista PDF vera
  /// (PDFium) è sostituita da un testo.
  Future<void> openViewer(WidgetTester tester, String documentId) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          clockProvider.overrideWithValue(() => DateTime(2027, 5, 10, 9)),
          documentFileStoreProvider.overrideWithValue(
            DocumentFileStore(() async => base),
          ),
          documentSourcePickerProvider.overrideWithValue(picker),
          screenBrightnessControllerProvider.overrideWithValue(brightness),
          documentPdfViewProvider.overrideWithValue(
            (file, onError) => Text('PDF ${file.path.split('/').last}'),
          ),
        ],
        child: localizedApp(const Scaffold(body: Text('Pagina sotto'))),
      ),
    );
    tester
        .state<NavigatorState>(find.byType(Navigator))
        .push(
          MaterialPageRoute<void>(
            builder: (_) =>
                DocumentViewerScreen(tripId: tripId, documentId: documentId),
          ),
        );
    await settleIo(tester);
  }

  Finder qrButton() => find.byTooltip('Mostra QR');

  /// Passa per gli stati dell'app uno alla volta, come fa il telefono vero
  /// (da "resumed" a "paused" si passa per "inactive" e "hidden").
  void setLifecycle(WidgetTester tester, List<AppLifecycleState> states) {
    for (final state in states) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
  }

  /// Il file mostrato dall'immagine sullo schermo.
  File shownImageFile(WidgetTester tester) {
    final image = tester.widget<Image>(
      find.descendant(
        of: find.byType(InteractiveViewer),
        matching: find.byType(Image),
      ),
    );
    return (image.image as FileImage).file;
  }

  testWidgets('immagine: titolo in alto e immagine ingrandibile', (
    tester,
  ) async {
    await prepare(tester);
    final id = await addDocument(tester, 'Biglietto treno');
    await openViewer(tester, id);

    expect(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.text('Biglietto treno'),
      ),
      findsOneWidget,
    );
    expect(find.byType(InteractiveViewer), findsOneWidget);
    expect(shownImageFile(tester).path, endsWith('/documents/$id.png'));
    expect(find.text('Impossibile aprire il file'), findsNothing);
    await closeDatabase(tester, db.close);
  });

  testWidgets('PDF: si usa la vista PDF, non un\'immagine', (tester) async {
    await prepare(tester);
    final id = await addDocument(
      tester,
      'Prenotazione',
      file: 'hotel.pdf',
      bytes: const [1, 2, 3],
    );
    await openViewer(tester, id);

    expect(find.text('PDF $id.pdf'), findsOneWidget);
    expect(find.byType(Image), findsNothing);
    expect(qrButton(), findsOneWidget);
    await closeDatabase(tester, db.close);
  });

  testWidgets('Mostra QR: primo tocco al massimo, secondo ripristina', (
    tester,
  ) async {
    await prepare(tester);
    final id = await addDocument(tester, 'Biglietto');
    await openViewer(tester, id);

    await tester.tap(qrButton());
    await tester.pump();
    expect(brightness.calls, ['setMax']);
    await tester.tap(qrButton());
    await tester.pump();
    expect(brightness.calls, ['setMax', 'reset']);
    await closeDatabase(tester, db.close);
  });

  testWidgets('indietro con il QR acceso: luminosità ripristinata', (
    tester,
  ) async {
    await prepare(tester);
    final id = await addDocument(tester, 'Biglietto');
    await openViewer(tester, id);

    await tester.tap(qrButton());
    await tester.pump();
    await tester.tap(find.byType(RoundBackButton));
    await settle(tester);

    expect(find.text('Pagina sotto'), findsOneWidget);
    expect(brightness.calls, ['setMax', 'reset']);
    await closeDatabase(tester, db.close);
  });

  testWidgets('app in background: QR spento, al ritorno resta spento', (
    tester,
  ) async {
    await prepare(tester);
    final id = await addDocument(tester, 'Biglietto');
    // Nei test l'app parte senza stato: la metto in primo piano.
    setLifecycle(tester, const [AppLifecycleState.resumed]);
    addTearDown(
      () => tester.binding.handleAppLifecycleStateChanged(
        AppLifecycleState.resumed,
      ),
    );
    await openViewer(tester, id);

    await tester.tap(qrButton());
    await tester.pump();
    setLifecycle(tester, const [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]);
    await tester.pump();
    expect(brightness.calls, ['setMax', 'reset']);

    setLifecycle(tester, const [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]);
    await tester.pump();
    expect(brightness.calls, ['setMax', 'reset']);
    // Il pulsante è di nuovo spento: un tocco lo riaccende.
    await tester.tap(qrButton());
    await tester.pump();
    expect(brightness.calls, ['setMax', 'reset', 'setMax']);
    await closeDatabase(tester, db.close);
  });

  testWidgets(
    'file cancellato dal disco: "Impossibile aprire il file" e due pulsanti',
    (tester) async {
      await prepare(tester);
      final id = await addDocument(tester, 'Biglietto');
      File('${base.path}/documents/$id.png').deleteSync();
      await openViewer(tester, id);

      expect(find.text('Impossibile aprire il file'), findsOneWidget);
      expect(find.text('Sostituisci file'), findsOneWidget);
      expect(find.text('Elimina'), findsOneWidget);
      expect(find.byType(InteractiveViewer), findsNothing);
      await closeDatabase(tester, db.close);
    },
  );

  testWidgets('file illeggibile: "Impossibile aprire il file"', (tester) async {
    await prepare(tester);
    final id = await addDocument(tester, 'Rotto', bytes: const [1, 2, 3]);
    await openViewer(tester, id);

    expect(find.text('Impossibile aprire il file'), findsOneWidget);
    expect(find.text('Sostituisci file'), findsOneWidget);
    await closeDatabase(tester, db.close);
  });

  testWidgets('Sostituisci file: la pagina mostra il nuovo file', (
    tester,
  ) async {
    await prepare(tester);
    final id = await addDocument(tester, 'Biglietto');
    File('${base.path}/documents/$id.png').deleteSync();
    await openViewer(tester, id);
    picker.file = writeSource(tmp, 'nuovo.png', _bluePng);

    await tester.tap(find.text('Sostituisci file'));
    await settle(tester);
    await tester.tap(find.text('Da File'));
    await settleIo(tester);

    expect(find.text('Impossibile aprire il file'), findsNothing);
    expect(shownImageFile(tester).readAsBytesSync(), _bluePng);
    await closeDatabase(tester, db.close);
  });

  testWidgets('Sostituisci file non accettato: messaggio, resta la pagina', (
    tester,
  ) async {
    await prepare(tester);
    final id = await addDocument(tester, 'Biglietto');
    File('${base.path}/documents/$id.png').deleteSync();
    await openViewer(tester, id);
    picker.file = writeSource(tmp, 'note.txt');

    await tester.tap(find.text('Sostituisci file'));
    await settle(tester);
    await tester.tap(find.text('Da File'));
    await settleIo(tester);

    expect(find.textContaining('Formato non accettato'), findsOneWidget);
    expect(find.text('Impossibile aprire il file'), findsOneWidget);
    await closeDatabase(tester, db.close);
  });

  testWidgets('Elimina con conferma: la pagina si chiude', (tester) async {
    await prepare(tester);
    final id = await addDocument(tester, 'Biglietto');
    File('${base.path}/documents/$id.png').deleteSync();
    await openViewer(tester, id);

    await tester.tap(find.text('Elimina'));
    await settle(tester);
    await tester.tap(find.text('Elimina').last);
    await settleIo(tester);

    expect(find.byType(DocumentViewerScreen), findsNothing);
    expect(find.text('Pagina sotto'), findsOneWidget);
    expect(
      await tester.runAsync(() => docs.watchDocuments(tripId).first),
      isEmpty,
    );
    await closeDatabase(tester, db.close);
  });

  testWidgets(
    'documento cancellato altrove: luminosità ripristinata e pagina chiusa',
    (tester) async {
      await prepare(tester);
      final id = await addDocument(tester, 'Biglietto');
      await openViewer(tester, id);
      await tester.tap(qrButton());
      await tester.pump();

      await tester.runAsync(() => docs.deleteDocument(id));
      await settleIo(tester);

      expect(brightness.calls, ['setMax', 'reset']);
      expect(find.byType(DocumentViewerScreen), findsNothing);
      expect(find.text('Questo documento non esiste più'), findsNothing);
      expect(find.text('Pagina sotto'), findsOneWidget);
      await closeDatabase(tester, db.close);
    },
  );
}
