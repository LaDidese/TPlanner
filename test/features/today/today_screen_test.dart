import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/core/widgets/round_back_button.dart';
import 'package:tplanner/app/app.dart';
import 'package:tplanner/app/router.dart';
import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/core/map/geo_point.dart';
import 'package:tplanner/core/map/radar_map.dart';
import 'package:tplanner/core/utils/clock.dart';
import 'package:tplanner/core/utils/external_links.dart';
import 'package:tplanner/core/widgets/app_navigation_bar.dart';
import 'package:tplanner/core/widgets/button_group.dart';
import 'package:tplanner/core/widgets/list_block.dart';
import 'package:tplanner/core/widgets/page_title.dart';
import 'package:tplanner/core/widgets/pill_label.dart';
import 'package:tplanner/features/checklist/data/checklist_repository.dart';
import 'package:tplanner/features/checklist/data/checklist_tables.dart';
import 'package:tplanner/features/checklist/ui/checklist_item_form_screen.dart';
import 'package:tplanner/features/documents/data/document_file_store.dart';
import 'package:tplanner/features/documents/data/document_providers.dart';
import 'package:tplanner/features/documents/data/document_repository.dart';
import 'package:tplanner/features/documents/data/document_source_picker.dart';
import 'package:tplanner/features/documents/data/screen_brightness_controller.dart';
import 'package:tplanner/features/documents/ui/document_form_screen.dart';
import 'package:tplanner/features/documents/ui/document_viewer_screen.dart';
import 'package:tplanner/features/itinerary/data/itinerary_items_table.dart';
import 'package:tplanner/features/itinerary/data/itinerary_repository.dart';
import 'package:tplanner/features/itinerary/ui/item_form_screen.dart';
import 'package:tplanner/features/itinerary/ui/stop_form_screen.dart';
import 'package:tplanner/features/today/data/radar_source.dart';
import 'package:tplanner/features/today/data/today_providers.dart';
import 'package:tplanner/features/today/ui/radar_card.dart';
import 'package:tplanner/features/today/ui/today_now_card.dart';
import 'package:tplanner/features/today/ui/today_screen.dart';
import 'package:tplanner/features/trips/data/trip_providers.dart';
import 'package:tplanner/features/trips/data/trip_repository.dart';

import '../../helpers/fixed_categories.dart';
import '../../helpers/settle.dart';
import '../documents/documents_test_helpers.dart';

/// Mappa del radar finta (niente MapLibre nei test).
Widget _fakeRadarMap(BuildContext context, RadarMapSpec spec) =>
    const SizedBox.expand(key: Key('fake-radar-map'));

/// Un solo fotogramma: l'animazione non parte e non lascia timer.
final _frames = RadarFrames(
  frames: [
    RadarFrame(
      time: DateTime.utc(2027, 3, 18, 9),
      tileUrlTemplate: 'https://tiles.example/{z}/{x}/{y}.png',
    ),
  ],
  maxZoom: 7,
  attribution: '© RainViewer',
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
  late Directory base;
  late DocumentRepository docs;
  late ChecklistRepository checklist;
  late ItineraryRepository itinerary;
  late FakeDocumentSourcePicker picker;
  late StreamController<DateTime> tick;
  late List<Uri> opened;
  late String tripId;
  late String categoryId;

  /// True finché il database del test è aperto.
  var dbOpen = false;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('tplanner_today_');
    base = Directory('${tmp.path}/app')..createSync();
    picker = FakeDocumentSourcePicker();
    opened = [];
    // Se un test fallisce prima di chiudere il database, lo chiudo qui:
    // altrimenti il processo dei test resta appeso.
    addTearDown(() async {
      if (dbOpen) await db.close();
      dbOpen = false;
    });
  });

  tearDown(() => tmp.deleteSync(recursive: true));

  /// Crea il database con il viaggio "Lazio" dal 15 al 28 marzo 2027
  /// (14 giorni). [setup] aggiunge tappe, voci e documenti.
  Future<void> createTrip(WidgetTester tester) async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    db = AppDatabase(NativeDatabase.memory());
    dbOpen = true;
    final store = DocumentFileStore(() async => base);
    docs = DocumentRepository(db, store);
    checklist = ChecklistRepository(db);
    itinerary = ItineraryRepository(db);
    tripId = (await tester.runAsync(
      () => TripRepository(db).createTrip(
        title: 'Lazio',
        destination: 'Italia',
        startDate: DateTime(2027, 3, 15),
        endDate: DateTime(2027, 3, 28),
        timeZone: 'Europe/Rome',
        baseCurrency: 'EUR',
      ),
    ))!;
    categoryId = (await tester.runAsync(
      () => fixedCategoryId(db, tripId, ChecklistCategoryKind.during),
    ))!;
  }

  Future<String> addStop(
    WidgetTester tester, {
    String name = 'Roma',
    GeoPoint? position = const GeoPoint(41.9, 12.5),
    DateTime? arrival,
    DateTime? departure,
  }) async => (await tester.runAsync(
    () => itinerary.createStop(
      tripId: tripId,
      name: name,
      arrivalDate: arrival ?? DateTime(2027, 3, 15),
      departureDate: departure ?? DateTime(2027, 3, 28),
      position: position,
    ),
  ))!;

  Future<String> addItem(
    WidgetTester tester,
    String title, {
    int? at,
    String place = '',
    DateTime? date,
    ItemKind kind = ItemKind.activity,
  }) async => (await tester.runAsync(
    () => itinerary.createItem(
      tripId: tripId,
      date: date ?? DateTime(2027, 3, 18),
      startMinutes: at,
      kind: kind,
      title: title,
      place: place,
    ),
  ))!;

  Future<String> addTodo(
    WidgetTester tester,
    String title,
    DateTime due,
  ) async => (await tester.runAsync(
    () => checklist.createItem(
      tripId: tripId,
      categoryId: categoryId,
      title: title,
      dueDate: due,
    ),
  ))!;

  /// Una voce della categoria "Preparazione viaggio", con o senza data.
  Future<String> addPrep(
    WidgetTester tester,
    String title, [
    DateTime? due,
  ]) async => (await tester.runAsync(() async {
    final prepId = await fixedCategoryId(
      db,
      tripId,
      ChecklistCategoryKind.preparation,
    );
    return checklist.createItem(
      tripId: tripId,
      categoryId: prepId,
      title: title,
      dueDate: due,
    );
  }))!;

  Future<String> addDocument(
    WidgetTester tester,
    String title, {
    String? itemId,
    String? checklistItemId,
  }) async {
    final path = writeSource(tmp, '$title.pdf');
    return (await tester.runAsync(
      () => docs.createDocument(
        tripId: tripId,
        sourcePath: path,
        title: title,
        itemId: itemId,
        checklistItemId: checklistItemId,
      ),
    ))!;
  }

  /// Apre l'app vera sulla scheda Oggi con l'ora [now].
  Future<void> openApp(
    WidgetTester tester,
    DateTime now, {
    double width = 400,
    double height = 900,
    double textScale = 1,
  }) async {
    tester.view.physicalSize = Size(width * 3, height * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    if (textScale != 1) {
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    }
    // Non broadcast: il primo valore aspetta che la pagina ascolti.
    tick = StreamController<DateTime>();
    // Senza aspettare: con l'app ancora montata (test fallito) la chiusura
    // non finirebbe mai.
    addTearDown(() {
      tick.close();
    });
    tick.add(now);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          clockProvider.overrideWithValue(() => now),
          todayTickProvider.overrideWith((ref) => tick.stream),
          radarMapProvider.overrideWithValue(_fakeRadarMap),
          radarFramesProvider.overrideWith((ref) => Stream.value(_frames)),
          externalLinkProvider.overrideWithValue((uri) async {
            opened.add(uri);
            return true;
          }),
          documentFileStoreProvider.overrideWithValue(
            DocumentFileStore(() async => base),
          ),
          documentSourcePickerProvider.overrideWithValue(picker),
          screenBrightnessControllerProvider.overrideWithValue(_NoBrightness()),
          documentPdfViewProvider.overrideWithValue(
            (file, onError) => const Text('Vista PDF'),
          ),
        ],
        child: const TPlannerApp(),
      ),
    );
    appRouter.go('/trips/$tripId/today');
    await settleIo(tester);
  }

  /// Smonta l'app e chiude il database (fine di ogni test riuscito).
  Future<void> closeDb(WidgetTester tester) async {
    await closeDatabase(tester, db.close);
    dbOpen = false;
  }

  String locationOf(WidgetTester tester, Finder page) =>
      GoRouterState.of(tester.element(page)).uri.toString();

  Finder snackButton(String label) => find.descendant(
    of: find.byType(SnackBar),
    matching: find.widgetWithText(TextButton, label),
  );

  /// Viaggio con la tappa Roma e tre voci il 18 marzo: Colosseo alle 10
  /// (con luogo), Pranzo alle 13 (senza luogo) e Hotel senza orario.
  Future<Map<String, String>> romeDay(WidgetTester tester) async {
    await createTrip(tester);
    await addStop(tester);
    return {
      'Colosseo': await addItem(
        tester,
        'Colosseo',
        at: 600,
        place: 'Piazza del Colosseo',
      ),
      'Pranzo': await addItem(tester, 'Pranzo', at: 780),
      'Hotel': await addItem(tester, 'Hotel', kind: ItemKind.stay),
    };
  }

  group('durante il viaggio', () {
    testWidgets('intestazione, radar, Adesso e Dopo', (tester) async {
      final ids = await romeDay(tester);
      await openApp(tester, DateTime(2027, 3, 18, 10, 30));

      expect(find.text('gio 18 mar · Giorno 4 di 14'), findsOneWidget);
      expect(find.text('Roma'), findsOneWidget);
      expect(find.byType(RadarCard), findsOneWidget);
      expect(tester.widget<RadarCard>(find.byType(RadarCard)).mapHeight, 200);

      expect(find.text('ADESSO · 10:00'), findsOneWidget);
      expect(find.text('Colosseo'), findsOneWidget);
      expect(find.text('Piazza del Colosseo'), findsOneWidget);
      // Nessun documento: niente "Apri il biglietto".
      expect(find.text('Apri il biglietto'), findsNothing);

      expect(find.text('Dopo'), findsOneWidget);
      expect(find.text('13:00'), findsOneWidget);
      expect(find.text('Pranzo'), findsOneWidget);
      expect(find.text('In giornata'), findsOneWidget);
      expect(find.text('Hotel'), findsOneWidget);

      // Tocco sulla card → la voce, sopra la scheda Oggi.
      await tester.tap(find.text('Colosseo'));
      await settleIo(tester);
      expect(find.byType(ItemFormScreen), findsOneWidget);
      expect(
        locationOf(tester, find.byType(ItemFormScreen)),
        '/trips/$tripId/today/items/${ids['Colosseo']}',
      );
      await closeDb(tester);
    });

    testWidgets('tocco su una riga di Dopo → la voce', (tester) async {
      final ids = await romeDay(tester);
      await openApp(tester, DateTime(2027, 3, 18, 10, 30));

      await tester.tap(find.text('Hotel'));
      await settleIo(tester);
      expect(
        locationOf(tester, find.byType(ItemFormScreen)),
        '/trips/$tripId/today/items/${ids['Hotel']}',
      );
      await closeDb(tester);
    });

    testWidgets('Apri il biglietto con un documento: visualizzatore, '
        'indietro torna a Oggi', (tester) async {
      final ids = await romeDay(tester);
      final docId = await addDocument(
        tester,
        'Biglietto Colosseo',
        itemId: ids['Colosseo'],
      );
      await openApp(tester, DateTime(2027, 3, 18, 10, 30));

      await tester.tap(find.text('Apri il biglietto'));
      await settleIo(tester);
      expect(find.byType(DocumentViewerScreen), findsOneWidget);
      expect(
        locationOf(tester, find.byType(DocumentViewerScreen)),
        '/trips/$tripId/today/documents/$docId',
      );

      await tester.tap(find.byType(RoundBackButton).hitTestable());
      await settleIo(tester);
      expect(find.byType(DocumentViewerScreen), findsNothing);
      expect(find.byType(TodayScreen), findsOneWidget);
      expect(find.text('ADESSO · 10:00'), findsOneWidget);
      await closeDb(tester);
    });

    testWidgets('Apri il biglietto con due documenti: si sceglie', (
      tester,
    ) async {
      final ids = await romeDay(tester);
      await addDocument(tester, 'Biglietto', itemId: ids['Colosseo']);
      await addDocument(tester, 'Mappa', itemId: ids['Colosseo']);
      await openApp(tester, DateTime(2027, 3, 18, 10, 30));

      await tester.tap(find.text('Apri il biglietto'));
      await settleIo(tester);
      expect(find.text('Quale documento?'), findsOneWidget);
      await tester.tap(find.text('Mappa'));
      await settleIo(tester);
      expect(find.byType(DocumentViewerScreen), findsOneWidget);
      await closeDb(tester);
    });

    testWidgets('Biglietto su una riga di Dopo', (tester) async {
      final ids = await romeDay(tester);
      final docId = await addDocument(
        tester,
        'Prenotazione',
        itemId: ids['Pranzo'],
      );
      await openApp(tester, DateTime(2027, 3, 18, 10, 30));

      await tester.tap(find.byTooltip('Biglietto'));
      await settleIo(tester);
      expect(
        locationOf(tester, find.byType(DocumentViewerScreen)),
        '/trips/$tripId/today/documents/$docId',
      );
      await closeDb(tester);
    });

    testWidgets('documento aperto dal modulo della voce: indietro torna al '
        'modulo e poi a Oggi', (tester) async {
      final ids = await romeDay(tester);
      final docId = await addDocument(
        tester,
        'Biglietto Colosseo',
        itemId: ids['Colosseo'],
      );
      await openApp(tester, DateTime(2027, 3, 18, 10, 30));

      await tester.tap(find.text('Colosseo'));
      await settleIo(tester);
      expect(find.byType(ItemFormScreen), findsOneWidget);
      final doc = find.descendant(
        of: find.byType(ItemFormScreen),
        matching: find.text('Biglietto Colosseo'),
      );
      await tester.ensureVisible(doc);
      await tester.tap(doc);
      await settleIo(tester);
      expect(
        locationOf(tester, find.byType(DocumentViewerScreen)),
        '/trips/$tripId/today/documents/$docId',
      );

      await tester.tap(find.byType(RoundBackButton).hitTestable());
      await settleIo(tester);
      expect(find.byType(DocumentViewerScreen), findsNothing);
      expect(find.byType(ItemFormScreen), findsOneWidget);

      await tester.tap(find.byType(RoundBackButton).hitTestable());
      await settleIo(tester);
      expect(find.byType(ItemFormScreen), findsNothing);
      expect(find.byType(TodayScreen), findsOneWidget);
      expect(find.text('ADESSO · 10:00'), findsOneWidget);
      await closeDb(tester);
    });

    testWidgets('documento aperto dal modulo della voce della checklist: '
        'resta sotto Oggi', (tester) async {
      await romeDay(tester);
      final id = await addTodo(tester, 'Comprare acqua', DateTime(2027, 3, 18));
      final docId = await addDocument(tester, 'Lista', checklistItemId: id);
      await openApp(tester, DateTime(2027, 3, 18, 10, 30));

      await tester.ensureVisible(find.text('Comprare acqua'));
      await tester.tap(find.text('Comprare acqua'));
      await settleIo(tester);
      final doc = find.descendant(
        of: find.byType(ChecklistItemFormScreen),
        matching: find.text('Lista'),
      );
      await tester.ensureVisible(doc);
      await tester.tap(doc);
      await settleIo(tester);
      expect(
        locationOf(tester, find.byType(DocumentViewerScreen)),
        '/trips/$tripId/today/documents/$docId',
      );
      await closeDb(tester);
    });

    testWidgets('Indicazioni apre Mappe; voce senza luogo: niente pulsante', (
      tester,
    ) async {
      await romeDay(tester);
      await openApp(tester, DateTime(2027, 3, 18, 10, 30));

      await tester.tap(find.text('Indicazioni'));
      await tester.pump();
      expect(opened, [
        Uri.parse('https://maps.apple.com/?daddr=Piazza%20del%20Colosseo'),
      ]);

      // Alle 13:30 Adesso è il Pranzo, che non ha luogo.
      tick.add(DateTime(2027, 3, 18, 13, 30));
      await settleIo(tester);
      expect(find.text('ADESSO · 13:00'), findsOneWidget);
      expect(find.text('Indicazioni'), findsNothing);
      await closeDb(tester);
    });

    testWidgets('prima della prima voce: Prossimo', (tester) async {
      await romeDay(tester);
      await openApp(tester, DateTime(2027, 3, 18, 9));

      expect(find.text('PROSSIMO · 10:00'), findsOneWidget);
      expect(find.textContaining('ADESSO'), findsNothing);
      await closeDb(tester);
    });

    testWidgets('oltre 3 ore dall\'ultima voce: nessuna card', (tester) async {
      await romeDay(tester);
      await openApp(tester, DateTime(2027, 3, 18, 16, 1));

      expect(find.textContaining('ADESSO'), findsNothing);
      expect(find.textContaining('PROSSIMO'), findsNothing);
      // Le voci senza orario restano in Dopo.
      expect(find.text('Hotel'), findsOneWidget);
      expect(find.text('Niente in programma oggi'), findsNothing);
      await closeDb(tester);
    });

    testWidgets('giorno senza voci: "Aggiungi una voce" con la data', (
      tester,
    ) async {
      await romeDay(tester);
      await openApp(tester, DateTime(2027, 3, 20, 9));

      expect(find.text('Niente in programma oggi'), findsOneWidget);
      await tester.tap(find.text('Aggiungi una voce'));
      await settleIo(tester);
      expect(
        locationOf(tester, find.byType(ItemFormScreen)),
        '/trips/$tripId/today/items/new?date=2027-03-20',
      );
      await closeDb(tester);
    });

    testWidgets('la voce di Adesso cancellata: si passa alla successiva', (
      tester,
    ) async {
      final ids = await romeDay(tester);
      await openApp(tester, DateTime(2027, 3, 18, 10, 30));
      expect(find.text('ADESSO · 10:00'), findsOneWidget);

      await tester.runAsync(() => itinerary.deleteItem(ids['Colosseo']!));
      await settleIo(tester);
      expect(tester.takeException(), isNull);
      expect(find.text('Colosseo'), findsNothing);
      expect(find.text('PROSSIMO · 13:00'), findsOneWidget);

      await tester.runAsync(() => itinerary.deleteItem(ids['Pranzo']!));
      await settleIo(tester);
      expect(tester.takeException(), isNull);
      expect(find.textContaining('PROSSIMO'), findsNothing);
      await closeDb(tester);
    });

    testWidgets('a mezzanotte la pagina passa al giorno dopo', (tester) async {
      await romeDay(tester);
      await openApp(tester, DateTime(2027, 3, 18, 23, 59));
      expect(find.text('gio 18 mar · Giorno 4 di 14'), findsOneWidget);

      tick.add(DateTime(2027, 3, 19));
      await settleIo(tester);
      expect(find.text('ven 19 mar · Giorno 5 di 14'), findsOneWidget);
      expect(find.text('Hotel'), findsNothing);
      await closeDb(tester);
    });
  });

  group('Da fare oggi', () {
    testWidgets('in ritardo con l\'avviso; spunta con Allega e Annulla', (
      tester,
    ) async {
      await romeDay(tester);
      await addTodo(tester, 'Prenotare cena', DateTime(2027, 3, 17));
      await addTodo(tester, 'Comprare acqua', DateTime(2027, 3, 18));
      await addTodo(tester, 'Domani', DateTime(2027, 3, 19));
      await openApp(tester, DateTime(2027, 3, 18, 10, 30));

      expect(find.text('Da fare oggi'), findsOneWidget);
      expect(find.text('Prenotare cena'), findsOneWidget);
      expect(find.text('Comprare acqua'), findsOneWidget);
      expect(find.text('Domani'), findsNothing);
      // Solo la voce in ritardo ha l'avviso.
      expect(find.byIcon(Icons.warning_amber), findsOneWidget);
      final late = find.ancestor(
        of: find.byIcon(Icons.warning_amber),
        matching: find.byType(ListTile),
      );
      expect(
        find.descendant(of: late, matching: find.text('Prenotare cena')),
        findsOneWidget,
      );

      final checkbox = find.descendant(
        of: find.ancestor(
          of: find.text('Prenotare cena'),
          matching: find.byType(ListTile),
        ),
        matching: find.byType(Checkbox),
      );
      await tester.ensureVisible(checkbox);
      await tester.tap(checkbox);
      await settleIo(tester);
      expect(find.text('Prenotare cena'), findsNothing);
      expect(find.text('«Prenotare cena» completata'), findsOneWidget);
      expect(snackButton('Allega'), findsOneWidget);
      expect(snackButton('Annulla'), findsOneWidget);

      await tester.tap(snackButton('Annulla'));
      await settleIo(tester);
      expect(find.text('Prenotare cena'), findsOneWidget);
      await closeDb(tester);
    });

    testWidgets('Allega apre il modulo sotto Oggi; tocco → la voce', (
      tester,
    ) async {
      await romeDay(tester);
      final id = await addTodo(tester, 'Comprare acqua', DateTime(2027, 3, 18));
      await openApp(tester, DateTime(2027, 3, 18, 10, 30));

      await tester.ensureVisible(find.text('Comprare acqua'));
      await tester.tap(find.text('Comprare acqua'));
      await settleIo(tester);
      expect(
        locationOf(tester, find.byType(ChecklistItemFormScreen)),
        '/trips/$tripId/today/checklist/$id',
      );
      await tester.tap(find.byType(RoundBackButton).hitTestable());
      await settleIo(tester);

      picker.file = writeSource(tmp, 'Scontrino.pdf');
      await tester.ensureVisible(find.byType(Checkbox));
      await tester.tap(find.byType(Checkbox));
      await settleIo(tester);
      await tester.tap(snackButton('Allega'));
      await settle(tester);
      await tester.tap(find.text('Da File'));
      await settleIo(tester);
      expect(
        locationOf(tester, find.byType(DocumentFormScreen)),
        '/trips/$tripId/today/documents/new?checklistItem=$id',
      );
      await closeDb(tester);
    });

    testWidgets('graffetta se la voce ha documenti', (tester) async {
      await romeDay(tester);
      final id = await addTodo(tester, 'Comprare acqua', DateTime(2027, 3, 18));
      final docId = await addDocument(tester, 'Lista', checklistItemId: id);
      await openApp(tester, DateTime(2027, 3, 18, 10, 30));

      await tester.ensureVisible(find.byTooltip('Documenti allegati'));
      await tester.tap(find.byTooltip('Documenti allegati'));
      await settleIo(tester);
      expect(
        locationOf(tester, find.byType(DocumentViewerScreen)),
        '/trips/$tripId/today/documents/$docId',
      );
      await closeDb(tester);
    });
  });

  group('Preparazione viaggio', () {
    testWidgets('prima della partenza: righe con ⚠, graffetta e casella; '
        'spunta con Allega e Annulla', (tester) async {
      await createTrip(tester);
      await addStop(tester);
      final passport = await addPrep(
        tester,
        'Passaporto',
        DateTime(2027, 3, 1),
      );
      await addPrep(tester, 'Valigia');
      await addDocument(tester, 'Copia', checklistItemId: passport);
      await openApp(tester, DateTime(2027, 3, 3, 9));

      expect(find.text('Preparazione viaggio'), findsOneWidget);
      // Nessuna voce di Durante: niente "Da fare oggi".
      expect(find.text('Da fare oggi'), findsNothing);
      expect(find.text('Passaporto'), findsOneWidget);
      expect(find.text('Valigia'), findsOneWidget);
      // La voce in ritardo ha l'avviso e la graffetta.
      final late = find.ancestor(
        of: find.byIcon(Icons.warning_amber),
        matching: find.byType(ListTile),
      );
      expect(
        find.descendant(of: late, matching: find.text('Passaporto')),
        findsOneWidget,
      );
      expect(find.byTooltip('Documenti allegati'), findsOneWidget);
      expect(find.byType(Checkbox), findsNWidgets(2));
      // In ritardo prima della voce senza data.
      expect(
        tester.getTopLeft(find.text('Passaporto')).dy,
        lessThan(tester.getTopLeft(find.text('Valigia')).dy),
      );

      final checkbox = find.descendant(
        of: find.ancestor(
          of: find.text('Valigia'),
          matching: find.byType(ListTile),
        ),
        matching: find.byType(Checkbox),
      );
      await tester.ensureVisible(checkbox);
      await tester.tap(checkbox);
      await settleIo(tester);
      expect(find.text('Valigia'), findsNothing);
      expect(find.text('«Valigia» completata'), findsOneWidget);
      expect(snackButton('Allega'), findsOneWidget);
      expect(snackButton('Annulla'), findsOneWidget);

      await tester.tap(snackButton('Annulla'));
      await settleIo(tester);
      expect(find.text('Valigia'), findsOneWidget);
      await closeDb(tester);
    });

    testWidgets('tocco → il modulo della voce sotto Oggi', (tester) async {
      await createTrip(tester);
      final id = await addPrep(tester, 'Valigia');
      await openApp(tester, DateTime(2027, 3, 3, 9));

      await tester.ensureVisible(find.text('Valigia'));
      await tester.tap(find.text('Valigia'));
      await settleIo(tester);
      expect(
        locationOf(tester, find.byType(ChecklistItemFormScreen)),
        '/trips/$tripId/today/checklist/$id',
      );
      await closeDb(tester);
    });

    testWidgets('Da fare oggi sta sopra Preparazione viaggio', (tester) async {
      await createTrip(tester);
      await addTodo(tester, 'Assicurazione', DateTime(2027, 3, 3));
      await addPrep(tester, 'Valigia');
      await openApp(tester, DateTime(2027, 3, 3, 9));

      expect(find.text('Da fare oggi'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Da fare oggi')).dy,
        lessThan(tester.getTopLeft(find.text('Preparazione viaggio')).dy),
      );
      await closeDb(tester);
    });

    testWidgets('durante il viaggio la sezione non c\'è', (tester) async {
      await romeDay(tester);
      await addPrep(tester, 'Valigia', DateTime(2027, 3, 10));
      await addPrep(tester, 'Ombrello');
      await openApp(tester, DateTime(2027, 3, 18, 10, 30));

      expect(find.text('Preparazione viaggio'), findsNothing);
      expect(find.text('Valigia'), findsNothing);
      expect(find.text('Ombrello'), findsNothing);
      await closeDb(tester);
    });
  });

  group('prima e dopo il viaggio', () {
    testWidgets('prima: "Mancano 12 giorni", radar e Da fare oggi', (
      tester,
    ) async {
      await createTrip(tester);
      await addStop(tester);
      await addTodo(tester, 'Passaporto', DateTime(2027, 3, 3));
      await openApp(tester, DateTime(2027, 3, 3, 9));

      expect(find.text('mer 3 mar · Mancano 12 giorni'), findsOneWidget);
      expect(find.text('Lazio'), findsWidgets);
      expect(find.byType(RadarCard), findsOneWidget);
      expect(find.text('Passaporto'), findsOneWidget);
      expect(find.textContaining('ADESSO'), findsNothing);
      await closeDb(tester);
    });

    testWidgets('il giorno prima: "Manca 1 giorno"', (tester) async {
      await createTrip(tester);
      await openApp(tester, DateTime(2027, 3, 14, 9));

      expect(find.text('dom 14 mar · Manca 1 giorno'), findsOneWidget);
      await closeDb(tester);
    });

    testWidgets('dopo: "Viaggio concluso"', (tester) async {
      await createTrip(tester);
      await openApp(tester, DateTime(2027, 3, 29, 9));

      expect(find.text('lun 29 mar · Viaggio concluso'), findsOneWidget);
      // Niente tappe, voci né cose da fare: lo stato vuoto.
      expect(find.byIcon(Icons.wb_sunny_outlined), findsWidgets);
      expect(find.text('Niente per oggi'), findsOneWidget);
      await closeDb(tester);
    });
  });

  group('radar', () {
    testWidgets('viaggio senza tappe: niente radar', (tester) async {
      await createTrip(tester);
      await addItem(tester, 'Colosseo', at: 600);
      await openApp(tester, DateTime(2027, 3, 18, 10, 30));

      expect(find.byType(RadarCard), findsNothing);
      expect(find.text('ADESSO · 10:00'), findsOneWidget);
      // Senza tappa il titolo è quello del viaggio.
      expect(find.text('Lazio'), findsWidgets);
      await closeDb(tester);
    });

    testWidgets(
      'tappa senza posizione: "Aggiungi la posizione" apre la tappa',
      (tester) async {
        await createTrip(tester);
        final stopId = await addStop(tester, position: null);
        await openApp(tester, DateTime(2027, 3, 18, 10, 30));

        await tester.tap(find.text('Aggiungi la posizione della tappa'));
        await settleIo(tester);
        expect(find.byType(StopFormScreen), findsOneWidget);
        expect(
          locationOf(tester, find.byType(StopFormScreen)),
          '/trips/$tripId/today/stops/$stopId',
        );
        await closeDb(tester);
      },
    );

    testWidgets('320 px e testo grande: niente overflow, radar alto 140', (
      tester,
    ) async {
      final ids = await romeDay(tester);
      await addDocument(tester, 'Biglietto', itemId: ids['Colosseo']);
      await addDocument(tester, 'Prenotazione', itemId: ids['Pranzo']);
      await addTodo(
        tester,
        'Prenotare la cena al ristorante',
        DateTime(2027, 3, 17),
      );
      await openApp(
        tester,
        DateTime(2027, 3, 18, 10, 30),
        width: 320,
        height: 900,
        textScale: 1.5,
      );

      expect(tester.takeException(), isNull);
      expect(tester.widget<RadarCard>(find.byType(RadarCard)).mapHeight, 140);
      await tester.scrollUntilVisible(
        find.text('Prenotare la cena al ristorante'),
        200,
        scrollable: find
            .descendant(
              of: find.byType(TodayScreen),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(tester.takeException(), isNull);
      await closeDb(tester);
    });

    testWidgets('iPhone SE con testo normale: radar 200 e Adesso visibile '
        'senza scorrere', (tester) async {
      await romeDay(tester);
      // Barra di stato di 20 punti, niente indicatore Home (come l'SE).
      tester.view.padding = const FakeViewPadding(top: 60);
      tester.view.viewPadding = const FakeViewPadding(top: 60);
      await openApp(
        tester,
        DateTime(2027, 3, 18, 10, 30),
        width: 375,
        height: 667,
      );

      expect(tester.widget<RadarCard>(find.byType(RadarCard)).mapHeight, 200);
      final card = tester.getRect(find.byType(TodayNowCard));
      final bar = tester.getRect(find.byType(AppNavigationBar));
      expect(card.bottom, lessThanOrEqualTo(bar.top));
      expect(tester.takeException(), isNull);
      await closeDb(tester);
    });

    testWidgets('schermo più basso di un SE: radar 140', (tester) async {
      await romeDay(tester);
      await openApp(tester, DateTime(2027, 3, 18, 10, 30), height: 600);

      expect(tester.widget<RadarCard>(find.byType(RadarCard)).mapHeight, 140);
      await closeDb(tester);
    });

    testWidgets('testo grande: radar 140', (tester) async {
      await romeDay(tester);
      await openApp(tester, DateTime(2027, 3, 18, 10, 30), textScale: 1.5);

      expect(tester.widget<RadarCard>(find.byType(RadarCard)).mapHeight, 140);
      await closeDb(tester);
    });
  });

  /// Il nome del viaggio nella barra in alto (non nel titolo grande).
  Finder barTitle(String text) =>
      find.descendant(of: find.byType(AppBar), matching: find.text(text));

  /// Una scheda della barra in basso.
  Finder tab(String label) => find.descendant(
    of: find.byType(AppNavigationBar),
    matching: find.text(label),
  );

  group('titolo grande e barra in alto', () {
    testWidgets('durante il viaggio: la tappa del giorno; la barra ha il '
        'nome del viaggio', (tester) async {
      await romeDay(tester);
      await openApp(tester, DateTime(2027, 3, 18, 10, 30));

      expect(find.widgetWithText(PageTitle, 'Roma'), findsOneWidget);
      expect(barTitle('Lazio'), findsOneWidget);
      // Niente più titolo del viaggio ripetuto sotto la barra.
      expect(find.text('Lazio'), findsOneWidget);
      await closeDb(tester);
    });

    testWidgets('prima del viaggio la prima tappa, dopo l\'ultima', (
      tester,
    ) async {
      await createTrip(tester);
      await addStop(
        tester,
        name: 'Firenze',
        arrival: DateTime(2027, 3, 22),
        departure: DateTime(2027, 3, 28),
      );
      await addStop(
        tester,
        name: 'Roma',
        arrival: DateTime(2027, 3, 15),
        departure: DateTime(2027, 3, 22),
      );
      await openApp(tester, DateTime(2027, 3, 3, 9));
      expect(find.widgetWithText(PageTitle, 'Roma'), findsOneWidget);
      expect(barTitle('Lazio'), findsOneWidget);

      tick.add(DateTime(2027, 3, 30, 9));
      await settleIo(tester);
      expect(find.widgetWithText(PageTitle, 'Firenze'), findsOneWidget);
      expect(barTitle('Lazio'), findsOneWidget);
      await closeDb(tester);
    });

    testWidgets('viaggio senza tappe: il nome del viaggio, e la barra non lo '
        'ripete (solo su Oggi)', (tester) async {
      await createTrip(tester);
      await addItem(tester, 'Colosseo', at: 600);
      await openApp(tester, DateTime(2027, 3, 18, 10, 30));

      expect(find.widgetWithText(PageTitle, 'Lazio'), findsOneWidget);
      expect(barTitle('Lazio'), findsNothing);
      expect(find.text('Lazio'), findsOneWidget);

      // Sulle altre schede la barra torna a mostrarlo.
      await tester.tap(tab('Itinerario'));
      await settleIo(tester);
      expect(barTitle('Lazio'), findsOneWidget);

      // Con una tappa, anche Oggi torna a mostrarlo.
      await tester.tap(tab('Oggi'));
      await settleIo(tester);
      expect(barTitle('Lazio'), findsNothing);
      await addStop(tester);
      await settleIo(tester);
      expect(find.widgetWithText(PageTitle, 'Roma'), findsOneWidget);
      expect(barTitle('Lazio'), findsOneWidget);
      await closeDb(tester);
    });
    testWidgets('giorno senza tappa durante il viaggio: il nome del viaggio, '
        'e la barra non lo ripete', (tester) async {
      await createTrip(tester);
      await addStop(
        tester,
        name: 'Roma',
        arrival: DateTime(2027, 3, 15),
        departure: DateTime(2027, 3, 17),
      );
      await addStop(
        tester,
        name: 'Firenze',
        arrival: DateTime(2027, 3, 22),
        departure: DateTime(2027, 3, 28),
      );
      await openApp(tester, DateTime(2027, 3, 19, 10, 30));

      expect(find.widgetWithText(PageTitle, 'Lazio'), findsOneWidget);
      expect(barTitle('Lazio'), findsNothing);
      expect(find.text('Lazio'), findsOneWidget);
      await closeDb(tester);
    });
  });

  group('aspetto', () {
    BorderRadius? radiusOf(Card card) =>
        (card.shape as RoundedRectangleBorder?)?.borderRadius as BorderRadius?;

    for (final brightness in Brightness.values) {
      testWidgets('radar, Adesso, Dopo e Da fare oggi (${brightness.name})', (
        tester,
      ) async {
        tester.platformDispatcher.platformBrightnessTestValue = brightness;
        addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
        final ids = await romeDay(tester);
        await addDocument(tester, 'Biglietto', itemId: ids['Colosseo']);
        await addTodo(tester, 'Comprare acqua', DateTime(2027, 3, 18));
        await openApp(tester, DateTime(2027, 3, 18, 10, 30));
        final colors = Theme.of(tester.element(find.byType(TodayScreen)))
            .colorScheme;
        expect(colors.brightness, brightness);

        // Radar: card surfaceContainer raggio 28, play 56 primary,
        // barra di avanzamento spessa 8.
        final radarCard = tester.widget<Card>(
          find.descendant(
            of: find.byType(RadarCard),
            matching: find.byType(Card),
          ),
        );
        expect(radarCard.color, colors.surfaceContainer);
        expect(radiusOf(radarCard), BorderRadius.circular(28));
        final play = find.ancestor(
          of: find.byIcon(Icons.pause_outlined),
          matching: find.byType(IconButton),
        );
        expect(tester.getSize(play), const Size(56, 56));
        final playStyle = tester.widget<IconButton>(play).style!;
        expect(playStyle.backgroundColor?.resolve(const {}), colors.primary);
        final progress = find.descendant(
          of: find.byType(RadarCard),
          matching: find.byType(LinearProgressIndicator),
        );
        expect(tester.getSize(progress).height, 8);
        final mapClip = tester.widget<ClipRRect>(
          find
              .ancestor(
                of: find.byKey(const Key('fake-radar-map')),
                matching: find.byType(ClipRRect),
              )
              .first,
        );
        expect(mapClip.borderRadius, BorderRadius.circular(20));

        // Adesso: card primary raggio 28 con il gruppo Biglietto |
        // Indicazioni.
        final now = tester.widget<Card>(
          find.descendant(
            of: find.byType(TodayNowCard),
            matching: find.byType(Card),
          ),
        );
        expect(now.color, colors.primary);
        expect(radiusOf(now), BorderRadius.circular(28));
        // L'etichetta "ADESSO · 10:00" è la pillola comune, con spazio
        // sopra e sotto il testo.
        final pill = find.descendant(
          of: find.byType(TodayNowCard),
          matching: find.byType(PillLabel),
        );
        expect(pill, findsOneWidget);
        expect(
          tester.widget<PillLabel>(pill).background,
          colors.primaryContainer,
        );
        expect(
          tester.widget<PillLabel>(pill).foreground,
          colors.onPrimaryContainer,
        );
        final pillText = find.descendant(of: pill, matching: find.byType(Text));
        expect(
          tester.getTopLeft(pillText).dy - tester.getTopLeft(pill).dy,
          greaterThan(0),
        );
        final group = find.descendant(
          of: find.byType(TodayNowCard),
          matching: find.byType(ActionButtonGroup),
        );
        expect(group, findsOneWidget);
        expect(
          find.descendant(of: group, matching: find.text('Apri il biglietto')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: group, matching: find.text('Indicazioni')),
          findsOneWidget,
        );

        // Dopo e Da fare oggi: intestazioni di sezione e blocchi di lista.
        expect(find.widgetWithText(SectionHeader, 'Dopo'), findsOneWidget);
        expect(
          find.widgetWithText(SectionHeader, 'Da fare oggi'),
          findsOneWidget,
        );
        for (final title in ['Pranzo', 'Hotel', 'Comprare acqua']) {
          expect(
            find.ancestor(
              of: find.text(title),
              matching: find.byType(ListBlock),
            ),
            findsOneWidget,
            reason: title,
          );
        }
        expect(tester.takeException(), isNull);
        await closeDb(tester);
      });
    }

    testWidgets('la casella di Da fare oggi: Checkbox da 48 con il titolo '
        'e lo stato per VoiceOver', (tester) async {
      final semantics = tester.ensureSemantics();
      await romeDay(tester);
      await addTodo(tester, 'Comprare acqua', DateTime(2027, 3, 18));
      await openApp(tester, DateTime(2027, 3, 18, 10, 30));

      final checkbox = find.byType(Checkbox);
      await tester.ensureVisible(checkbox);
      expect(tester.getSize(checkbox).width, greaterThanOrEqualTo(48));
      expect(tester.getSize(checkbox).height, greaterThanOrEqualTo(48));
      expect(
        tester.getSemantics(checkbox),
        isSemantics(
          label: 'Comprare acqua',
          hasCheckedState: true,
          isChecked: false,
          hasTapAction: true,
        ),
      );
      semantics.dispose();
      await closeDb(tester);
    });
  });
}
