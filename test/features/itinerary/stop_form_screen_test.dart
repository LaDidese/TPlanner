import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/core/map/geo_point.dart';
import 'package:tplanner/features/itinerary/data/itinerary_providers.dart';
import 'package:tplanner/features/itinerary/data/itinerary_repository.dart';
import 'package:tplanner/features/itinerary/ui/stop_form_screen.dart';
import 'package:tplanner/features/trips/data/trip_providers.dart';
import 'package:tplanner/features/trips/data/trip_repository.dart';

import '../../helpers/localized_app.dart';
import '../../helpers/settle.dart';

void main() {
  late AppDatabase db;
  late ItineraryRepository repo;
  late String tripId;

  /// Database con un viaggio dal 13 al 17 maggio 2027 e le tappe
  /// [stops] (nome, giorno di arrivo, giorno di partenza). Apre il modulo
  /// sopra una pagina vuota: in modifica della tappa [edit], se indicata.
  /// Restituisce gli ID delle tappe create.
  Future<List<String>> openForm(
    WidgetTester tester, {
    List<(String, int, int)> stops = const [],
    int? edit,
    bool failingWrites = false,
  }) async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    db = AppDatabase(NativeDatabase.memory());
    repo = ItineraryRepository(db);
    tripId = (await tester.runAsync(
      () => TripRepository(db).createTrip(
        title: 'Toscana',
        destination: 'Firenze',
        startDate: DateTime(2027, 5, 13),
        endDate: DateTime(2027, 5, 17),
        timeZone: 'Europe/Rome',
        baseCurrency: 'EUR',
      ),
    ))!;
    final ids = <String>[];
    for (final (name, arrival, departure) in stops) {
      ids.add(
        (await tester.runAsync(
          () => repo.createStop(
            tripId: tripId,
            name: name,
            arrivalDate: DateTime(2027, 5, arrival),
            departureDate: DateTime(2027, 5, departure),
          ),
        ))!,
      );
    }

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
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
            builder: (_) => StopFormScreen(
              tripId: tripId,
              stopId: edit == null ? null : ids[edit],
            ),
          ),
        );
    await settle(tester);
    return ids;
  }

  Future<List<Stop>> savedStops(WidgetTester tester) async =>
      (await tester.runAsync(() => repo.watchStops(tripId).first))!;

  Finder saveButton() =>
      find.descendant(of: find.byType(AppBar), matching: find.text('Salva'));

  Finder nameField() => find.widgetWithText(TextFormField, 'Nome della tappa');

  testWidgets('nome vuoto: errore e nessun salvataggio', (tester) async {
    await openForm(tester);

    expect(find.text('Nuova tappa'), findsOneWidget);
    await tester.tap(saveButton());
    await settle(tester);

    expect(find.text('Campo obbligatorio'), findsOneWidget);
    expect(await savedStops(tester), isEmpty);
    expect(find.byType(StopFormScreen), findsOneWidget);
    await closeDatabase(tester, db.close);
  });

  testWidgets('nuova tappa: propone il primo giorno libero, una notte', (
    tester,
  ) async {
    await openForm(tester, stops: [('Firenze', 13, 15)]);

    await tester.enterText(nameField(), 'Siena');
    await tester.tap(saveButton());
    await settle(tester);

    final siena = (await savedStops(tester)).last;
    expect(siena.name, 'Siena');
    expect(siena.arrivalDate, DateTime.utc(2027, 5, 15));
    expect(siena.departureDate, DateTime.utc(2027, 5, 16));
    await closeDatabase(tester, db.close);
  });

  testWidgets('se un\'altra tappa occupa le date, il salvataggio lo dice', (
    tester,
  ) async {
    // Il modulo propone 13–14; nel frattempo un'altra tappa occupa il 13.
    await openForm(tester);
    await tester.runAsync(
      () => repo.createStop(
        tripId: tripId,
        name: 'Pisa',
        arrivalDate: DateTime(2027, 5, 13),
        departureDate: DateTime(2027, 5, 14),
      ),
    );

    await tester.enterText(nameField(), 'Siena');
    await tester.tap(saveButton());
    await settle(tester);

    expect(
      find.text('Le date si sovrappongono alla tappa «Pisa»'),
      findsOneWidget,
    );
    expect(find.byType(StopFormScreen), findsOneWidget);
    expect((await savedStops(tester)).map((s) => s.name), ['Pisa']);
    await closeDatabase(tester, db.close);
  });

  testWidgets('viaggio senza giorni liberi: messaggio Scegli le date', (
    tester,
  ) async {
    await openForm(tester, stops: [('Firenze', 13, 17), ('Lucca', 17, 17)]);

    await tester.enterText(nameField(), 'Siena');
    await tester.tap(saveButton());
    await settle(tester);

    expect(find.text('Scegli le date della tappa'), findsOneWidget);
    expect(await savedStops(tester), hasLength(2));
    await closeDatabase(tester, db.close);
  });

  testWidgets('in modifica carica i campi e salva il nuovo nome', (
    tester,
  ) async {
    await openForm(tester, stops: [('Firenze', 13, 15)], edit: 0);

    expect(find.text('Modifica tappa'), findsOneWidget);
    expect(find.text('Firenze'), findsOneWidget);
    await tester.enterText(nameField(), 'Firenze centro');
    await tester.tap(saveButton());
    await settle(tester);

    final stop = (await savedStops(tester)).single;
    expect(stop.name, 'Firenze centro');
    expect(stop.arrivalDate, DateTime.utc(2027, 5, 13));
    expect(stop.departureDate, DateTime.utc(2027, 5, 15));
    expect(find.byType(StopFormScreen), findsNothing);
    await closeDatabase(tester, db.close);
  });

  testWidgets('in modifica, Elimina e conferma: la tappa sparisce', (
    tester,
  ) async {
    await openForm(tester, stops: [('Firenze', 13, 15)], edit: 0);

    await tester.scrollUntilVisible(
      find.text('Elimina'),
      200,
      scrollable: find
          .descendant(
            of: find.byType(StopFormScreen),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(find.text('Elimina'));
    await tester.pump();
    expect(
      find.text('Eliminare questa tappa? Le voci dell\'itinerario restano.'),
      findsOneWidget,
    );
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Elimina'),
      ),
    );
    await settle(tester);

    expect(await savedStops(tester), isEmpty);
    expect(find.byType(StopFormScreen), findsNothing);
    await closeDatabase(tester, db.close);
  });

  testWidgets('nome troppo lungo per il database: errore e nessun '
      'salvataggio', (tester) async {
    await openForm(tester);

    // 15 emoji "famiglia": 15 caratteri a schermo, 120 unità per il
    // database, oltre il limite di 100.
    await tester.enterText(nameField(), '👨‍👩‍👧' * 15);
    await tester.tap(saveButton());
    await settle(tester);

    expect(find.text('Testo troppo lungo'), findsOneWidget);
    expect(await savedStops(tester), isEmpty);
    expect(find.byType(StopFormScreen), findsOneWidget);
    await closeDatabase(tester, db.close);
  });

  testWidgets('se il salvataggio fallisce: messaggio e Salva di nuovo attivo', (
    tester,
  ) async {
    await openForm(tester, failingWrites: true);

    await tester.enterText(nameField(), 'Siena');
    await tester.tap(saveButton());
    await settle(tester);

    expect(find.textContaining('Salvataggio non riuscito'), findsOneWidget);
    expect(find.byType(StopFormScreen), findsOneWidget);
    final save = tester.widget<TextButton>(
      find.ancestor(of: saveButton(), matching: find.byType(TextButton)),
    );
    expect(save.onPressed, isNotNull);
    await closeDatabase(tester, db.close);
  });
}

/// Repository che rifiuta ogni scrittura, per provare la gestione degli
/// errori del modulo.
class _FailingRepository extends ItineraryRepository {
  _FailingRepository(super.db);

  @override
  Future<String> createStop({
    required String tripId,
    required String name,
    required DateTime arrivalDate,
    required DateTime departureDate,
    String notes = '',
    GeoPoint? position,
  }) => Future.error(Exception('disco pieno'));
}
