import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/core/database/app_database.dart';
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

  /// Database con un viaggio dal 13 al 17 maggio 2027 e, se [withStop],
  /// una tappa "Firenze" dal 13 al 15. Apre il modulo sopra una pagina
  /// vuota; in modifica se [withStop].
  Future<String?> openForm(WidgetTester tester, {bool withStop = false}) async {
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
    final stopId = withStop
        ? await tester.runAsync(
            () => repo.createStop(
              tripId: tripId,
              name: 'Firenze',
              arrivalDate: DateTime(2027, 5, 13),
              departureDate: DateTime(2027, 5, 15),
            ),
          )
        : null;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: localizedApp(const Scaffold(body: Text('Pagina sotto'))),
      ),
    );
    tester
        .state<NavigatorState>(find.byType(Navigator))
        .push(
          MaterialPageRoute<void>(
            builder: (_) => StopFormScreen(tripId: tripId, stopId: stopId),
          ),
        );
    await settle(tester);
    return stopId;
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

  testWidgets('senza date: messaggio Scegli le date della tappa', (
    tester,
  ) async {
    await openForm(tester);

    await tester.enterText(nameField(), 'Siena');
    await tester.tap(saveButton());
    await settle(tester);

    expect(find.text('Scegli le date della tappa'), findsOneWidget);
    expect(await savedStops(tester), isEmpty);
    await closeDatabase(tester, db.close);
  });

  testWidgets('in modifica carica i campi e salva il nuovo nome', (
    tester,
  ) async {
    await openForm(tester, withStop: true);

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
    await openForm(tester, withStop: true);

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
}
