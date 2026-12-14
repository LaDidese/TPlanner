import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/core/widgets/round_back_button.dart';
import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/core/utils/clock.dart';
import 'package:tplanner/features/itinerary/data/itinerary_items_table.dart';
import 'package:tplanner/features/itinerary/data/itinerary_providers.dart';
import 'package:tplanner/features/itinerary/data/itinerary_repository.dart';
import 'package:tplanner/features/itinerary/ui/item_form_screen.dart';
import 'package:tplanner/features/trips/data/trip_providers.dart';
import 'package:tplanner/features/trips/data/trip_repository.dart';

import '../../helpers/localized_app.dart';
import '../../helpers/settle.dart';

void main() {
  late AppDatabase db;
  late ItineraryRepository repo;
  late String tripId;

  /// Prepara il database con un viaggio dal 13 al 15 maggio 2027 e apre
  /// il modulo sopra una pagina vuota (così "indietro" ha dove tornare).
  Future<void> openForm(
    WidgetTester tester, {
    String? itemId,
    DateTime? initialDate,
    bool failingWrites = false,
    DateTime? today,
  }) async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    db = AppDatabase(NativeDatabase.memory());
    repo = ItineraryRepository(db);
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

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          if (today != null) clockProvider.overrideWithValue(() => today),
          if (failingWrites)
            itineraryRepositoryProvider.overrideWithValue(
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
            builder: (_) => ItemFormScreen(
              tripId: tripId,
              itemId: itemId,
              initialDate: initialDate,
            ),
          ),
        );
    await settle(tester);
  }

  Future<void> closeDb(WidgetTester tester) => closeDatabase(tester, db.close);

  Future<List<ItineraryItem>> savedItems(WidgetTester tester) async =>
      (await tester.runAsync(() => repo.watchItems(tripId).first))!;

  /// Il "Salva" nella barra in alto: quello in fondo al modulo può
  /// restare fuori dallo schermo di prova (800×600).
  Finder saveButton() =>
      find.descendant(of: find.byType(AppBar), matching: find.text('Salva'));

  testWidgets('titolo di soli spazi: errore e nessun salvataggio', (
    tester,
  ) async {
    await openForm(tester);

    await tester.enterText(find.widgetWithText(TextFormField, 'Titolo'), '   ');
    await tester.tap(saveButton());
    await settle(tester);

    expect(find.text('Campo obbligatorio'), findsOneWidget);
    expect(await savedItems(tester), isEmpty);
    expect(find.byType(ItemFormScreen), findsOneWidget);
    await closeDb(tester);
  });

  testWidgets('salva una voce nuova sul giorno preselezionato, senza orario', (
    tester,
  ) async {
    await openForm(tester, initialDate: DateTime.utc(2027, 5, 14));

    expect(find.text('Nuova voce'), findsOneWidget);
    // Si chiude con la X (tonda), non con la freccia.
    expect(find.widgetWithIcon(RoundBackButton, Icons.close), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Titolo'),
      'Piazzale Michelangelo',
    );
    await tester.tap(saveButton());
    await settle(tester);

    final items = await savedItems(tester);
    expect(items, hasLength(1));
    expect(items.single.title, 'Piazzale Michelangelo');
    expect(items.single.date, DateTime.utc(2027, 5, 14));
    expect(items.single.startMinutes, isNull);
    expect(items.single.kind, ItemKind.activity);
    // Il modulo si è chiuso.
    expect(find.byType(ItemFormScreen), findsNothing);
    expect(find.text('Pagina sotto'), findsOneWidget);
    await closeDb(tester);
  });

  testWidgets('in modifica carica i campi e salva le modifiche', (
    tester,
  ) async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    // Prima creo il viaggio e la voce, poi apro il modulo in modifica.
    await openForm(tester);
    final itemId = (await tester.runAsync(
      () => repo.createItem(
        tripId: tripId,
        date: DateTime(2027, 5, 13),
        startMinutes: 492,
        kind: ItemKind.transport,
        title: 'Treno',
        place: 'Roma Termini',
      ),
    ))!;
    Navigator.of(tester.element(find.byType(ItemFormScreen))).pop();
    await settle(tester);
    tester
        .state<NavigatorState>(find.byType(Navigator))
        .push(
          MaterialPageRoute<void>(
            builder: (_) => ItemFormScreen(tripId: tripId, itemId: itemId),
          ),
        );
    await settle(tester);

    expect(find.text('Modifica voce'), findsOneWidget);
    expect(find.text('Treno'), findsOneWidget);
    expect(find.text('Roma Termini'), findsOneWidget);
    expect(find.text('08:12'), findsOneWidget);

    // Tolgo l'orario e cambio il titolo.
    await tester.tap(find.byTooltip('Togli l\'orario'));
    await tester.pump();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Titolo'),
      'Treno regionale',
    );
    await tester.tap(saveButton());
    await settle(tester);

    final item = (await savedItems(tester)).single;
    expect(item.title, 'Treno regionale');
    expect(item.startMinutes, isNull);
    expect(item.kind, ItemKind.transport);
    expect(find.byType(ItemFormScreen), findsNothing);
    await closeDb(tester);
  });

  testWidgets('in modifica, Elimina e conferma: la voce sparisce', (
    tester,
  ) async {
    await openForm(tester);
    final itemId = (await tester.runAsync(
      () => repo.createItem(
        tripId: tripId,
        date: DateTime(2027, 5, 13),
        kind: ItemKind.stay,
        title: 'Hotel',
      ),
    ))!;
    Navigator.of(tester.element(find.byType(ItemFormScreen))).pop();
    await settle(tester);
    tester
        .state<NavigatorState>(find.byType(Navigator))
        .push(
          MaterialPageRoute<void>(
            builder: (_) => ItemFormScreen(tripId: tripId, itemId: itemId),
          ),
        );
    await settle(tester);

    await tester.scrollUntilVisible(
      find.text('Elimina'),
      200,
      scrollable: find
          .descendant(
            of: find.byType(ItemFormScreen),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(find.text('Elimina'));
    await tester.pump();
    expect(find.text('Eliminare questa voce?'), findsOneWidget);
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Elimina'),
      ),
    );
    await settle(tester);

    expect(await savedItems(tester), isEmpty);
    expect(find.byType(ItemFormScreen), findsNothing);
    await closeDb(tester);
  });

  testWidgets('scrivendo la data da tastiera le barre si aggiungono da sole', (
    tester,
  ) async {
    await openForm(tester, initialDate: DateTime.utc(2027, 5, 13));

    await tester.tap(find.text('Giorno'));
    await tester.pumpAndSettle();
    // Passa dal calendario all'inserimento da tastiera (icona matita).
    await tester.tap(find.byIcon(Icons.edit_outlined));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, '14052027');
    await tester.pump();

    expect(find.text('14/05/2027'), findsOneWidget);
    await closeDb(tester);
  });

  testWidgets('nuova voce senza giorno: propone oggi (orologio dell\'app)', (
    tester,
  ) async {
    await openForm(tester, today: DateTime(2027, 5, 14, 10));

    expect(find.text('venerdì 14 maggio 2027'), findsOneWidget);
    await closeDb(tester);
  });

  testWidgets('titolo troppo lungo per il database: errore e nessun '
      'salvataggio', (tester) async {
    await openForm(tester, initialDate: DateTime.utc(2027, 5, 14));

    // 30 emoji "famiglia": per il campo sono 30 caratteri, per il
    // database 240 (ognuna occupa 8 unità UTF-16), oltre il limite di 200.
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Titolo'),
      '👨‍👩‍👧' * 30,
    );
    await tester.tap(saveButton());
    await settle(tester);

    expect(find.text('Testo troppo lungo'), findsOneWidget);
    expect(await savedItems(tester), isEmpty);
    expect(find.byType(ItemFormScreen), findsOneWidget);
    await closeDb(tester);
  });

  testWidgets('se il salvataggio fallisce: messaggio e Salva di nuovo attivo', (
    tester,
  ) async {
    await openForm(
      tester,
      initialDate: DateTime.utc(2027, 5, 14),
      failingWrites: true,
    );

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Titolo'),
      'Uffizi',
    );
    await tester.tap(saveButton());
    await settle(tester);

    expect(find.textContaining('Salvataggio non riuscito'), findsOneWidget);
    expect(find.byType(ItemFormScreen), findsOneWidget);
    final save = tester.widget<TextButton>(
      find.ancestor(of: saveButton(), matching: find.byType(TextButton)),
    );
    expect(save.onPressed, isNotNull);
    await closeDb(tester);
  });
}

/// Repository che rifiuta ogni scrittura, per provare la gestione degli
/// errori del modulo.
class _FailingRepository extends ItineraryRepository {
  _FailingRepository(super.db);

  @override
  Future<String> createItem({
    required String tripId,
    required DateTime date,
    int? startMinutes,
    required ItemKind kind,
    required String title,
    String place = '',
    String notes = '',
  }) => Future.error(Exception('disco pieno'));
}
