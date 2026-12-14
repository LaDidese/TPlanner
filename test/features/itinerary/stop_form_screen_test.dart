import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/core/widgets/round_back_button.dart';
import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/core/map/app_map.dart';
import 'package:tplanner/core/map/geo_point.dart';
import 'package:tplanner/core/places/place_search.dart';
import 'package:tplanner/features/itinerary/data/itinerary_providers.dart';
import 'package:tplanner/features/itinerary/data/itinerary_repository.dart';
import 'package:tplanner/features/itinerary/ui/map_picker_screen.dart';
import 'package:tplanner/features/itinerary/ui/stop_form_screen.dart';
import 'package:tplanner/features/trips/data/trip_providers.dart';
import 'package:tplanner/features/trips/data/trip_repository.dart';

import '../../helpers/fake_map.dart';
import '../../helpers/localized_app.dart';
import '../../helpers/settle.dart';

void main() {
  late AppDatabase db;
  late ItineraryRepository repo;
  late String tripId;

  /// Ricerche finte: nessuna rete vera nei test. Ogni test può cambiare
  /// le risposte prima di aprire il modulo.
  late _FakeSearch photon;
  late _FakeSearch nominatim;

  setUp(() {
    photon = _FakeSearch((_) async => const []);
    nominatim = _FakeSearch((_) async => const []);
  });

  /// Database con un viaggio dal 13 al 17 maggio 2027 e le tappe
  /// [stops] (nome, giorno di arrivo, giorno di partenza). Apre il modulo
  /// sopra una pagina vuota: in modifica della tappa [edit], se indicata.
  /// Restituisce gli ID delle tappe create.
  Future<List<String>> openForm(
    WidgetTester tester, {
    List<(String, int, int)> stops = const [],
    int? edit,
    GeoPoint? firstPosition,
    bool failingWrites = false,
    AppMapBuilder mapBuilder = fakeMapBuilder,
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
            position: ids.isEmpty ? firstPosition : null,
          ),
        ))!,
      );
    }

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          placeSearchProvider.overrideWithValue(photon),
          explicitPlaceSearchProvider.overrideWithValue(nominatim),
          appMapProvider.overrideWithValue(mapBuilder),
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

  /// Scrive [text] nel nome e lascia passare l'attesa dei suggerimenti
  /// (500 ms dopo l'ultimo tasto).
  Future<void> typeName(WidgetTester tester, String text) async {
    await tester.enterText(nameField(), text);
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump();
  }

  Finder suggestion(String name) => find.widgetWithText(ListTile, name);

  const sendai = Place(
    name: 'Sendai',
    detail: 'Miyagi Prefecture, Japan',
    position: GeoPoint(38.2677554, 140.8691498),
  );
  const londraUk = Place(
    name: 'Londra',
    detail: 'Inghilterra, Regno Unito',
    position: GeoPoint(51.5074, -0.1278),
  );
  const londraBr = Place(
    name: 'Londra',
    detail: 'Brazil',
    position: GeoPoint(-26.0, -49.0),
  );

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

  testWidgets('scrivendo compaiono i suggerimenti e sceglierne uno imposta '
      'nome e posizione', (tester) async {
    photon = _FakeSearch((_) async => const [sendai]);
    await openForm(tester);

    await typeName(tester, 'Send');
    expect(photon.calls, ['Send']);
    expect(find.text('Miyagi Prefecture, Japan'), findsOneWidget);
    await tester.tap(suggestion('Miyagi Prefecture, Japan'));
    await tester.pump();

    // Il nome scritto dal codice non fa partire un'altra ricerca.
    await tester.pump(const Duration(seconds: 2));
    expect(photon.calls, ['Send']);
    expect(find.text('Miyagi Prefecture, Japan'), findsNothing);
    expect(find.text('38.2677554,140.8691498'), findsOneWidget);

    await tester.tap(saveButton());
    await settle(tester);

    final stop = (await savedStops(tester)).single;
    expect(stop.name, 'Sendai');
    expect(stop.lat, 38.2677554);
    expect(stop.lng, 140.8691498);
    await closeDatabase(tester, db.close);
  });

  testWidgets('correggere il nome dopo la scelta non toglie la posizione', (
    tester,
  ) async {
    photon = _FakeSearch((_) async => const [sendai]);
    await openForm(tester);

    await typeName(tester, 'Sendai');
    await tester.tap(suggestion('Miyagi Prefecture, Japan'));
    await tester.pump();
    await tester.enterText(nameField(), 'Sendai centro');
    await tester.tap(saveButton());
    await settle(tester);

    final stop = (await savedStops(tester)).single;
    expect(stop.name, 'Sendai centro');
    expect(stop.position, sendai.position);
    await closeDatabase(tester, db.close);
  });

  testWidgets('senza rete: messaggio discreto e salvataggio senza posizione', (
    tester,
  ) async {
    photon = _FakeSearch(
      (_) async => throw const PlaceSearchException('offline'),
    );
    await openForm(tester);

    await typeName(tester, 'Sendai');
    expect(
      find.text(
        'Ricerca non disponibile: puoi salvare la tappa e aggiungere la '
        'posizione più tardi',
      ),
      findsOneWidget,
    );
    await tester.tap(saveButton());
    await settle(tester);

    final stop = (await savedStops(tester)).single;
    expect(stop.name, 'Sendai');
    expect(stop.lat, isNull);
    expect(stop.lng, isNull);
    expect(find.byType(StopFormScreen), findsNothing);
    await closeDatabase(tester, db.close);
  });

  testWidgets('nessun risultato', (tester) async {
    await openForm(tester);

    await typeName(tester, 'Londra');

    expect(find.text('Nessun luogo trovato'), findsOneWidget);
    expect(find.text('Cerca «Londra»'), findsOneWidget);
    expect(find.text('Scegli sulla mappa'), findsOneWidget);
    await closeDatabase(tester, db.close);
  });

  testWidgets('Cerca «…» usa Nominatim e il risultato si sceglie', (
    tester,
  ) async {
    photon = _FakeSearch((_) async => const [londraBr]);
    nominatim = _FakeSearch((_) async => const [londraUk]);
    await openForm(tester);

    await typeName(tester, 'Londra');
    expect(find.text('Brazil'), findsOneWidget);
    expect(nominatim.calls, isEmpty);
    await tester.tap(find.text('Cerca «Londra»'));
    await tester.pump();

    expect(nominatim.calls, ['Londra']);
    expect(find.text('Brazil'), findsNothing);
    await tester.tap(suggestion('Inghilterra, Regno Unito'));
    await tester.pump();
    await tester.tap(saveButton());
    await settle(tester);

    final stop = (await savedStops(tester)).single;
    expect(stop.name, 'Londra');
    expect(stop.lat, 51.5074);
    expect(stop.lng, -0.1278);
    await closeDatabase(tester, db.close);
  });

  testWidgets('Cerca «…» in corso: riga disattivata, un secondo tocco non '
      'fa un\'altra richiesta', (tester) async {
    final answer = Completer<List<Place>>();
    nominatim = _FakeSearch((_) => answer.future);
    await openForm(tester);

    await typeName(tester, 'Londra');
    await tester.tap(find.text('Cerca «Londra»'));
    await tester.pump();
    expect(
      find.descendant(
        of: find.widgetWithText(ListTile, 'Cerca «Londra»'),
        matching: find.byType(CircularProgressIndicator),
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Cerca «Londra»'));
    // Anche passato il secondo minimo, il tocco sulla riga disattivata
    // non ha messo in coda nessuna richiesta.
    await tester.pump(const Duration(milliseconds: 1100));
    expect(nominatim.calls, ['Londra']);

    answer.complete(const [londraUk]);
    await tester.pump();
    expect(find.text('Inghilterra, Regno Unito'), findsOneWidget);
    await closeDatabase(tester, db.close);
  });

  testWidgets('Cerca «…» due volte di fila: la seconda richiesta parte '
      'dopo un secondo dalla prima', (tester) async {
    nominatim = _FakeSearch((_) async => const [londraUk]);
    await openForm(tester);

    await typeName(tester, 'Londra');
    await tester.tap(find.text('Cerca «Londra»'));
    await tester.pump();
    expect(nominatim.calls, hasLength(1));

    await tester.tap(find.text('Cerca «Londra»'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(nominatim.calls, hasLength(1));
    await tester.pump(const Duration(milliseconds: 600));
    expect(nominatim.calls, hasLength(2));
    await closeDatabase(tester, db.close);
  });

  testWidgets('dopo Cerca «…» un nuovo tasto torna ai suggerimenti', (
    tester,
  ) async {
    photon = _FakeSearch((_) async => const [londraBr]);
    nominatim = _FakeSearch((_) async => const [londraUk]);
    await openForm(tester);

    await typeName(tester, 'Londra');
    await tester.tap(find.text('Cerca «Londra»'));
    await tester.pump();
    expect(find.text('Inghilterra, Regno Unito'), findsOneWidget);

    await typeName(tester, 'Londrin');
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Inghilterra, Regno Unito'), findsNothing);
    expect(find.text('Brazil'), findsOneWidget);
    await closeDatabase(tester, db.close);
  });

  testWidgets('Scegli sulla mappa imposta la posizione', (tester) async {
    await openForm(tester);

    expect(find.text('Posizione da aggiungere'), findsOneWidget);
    await tester.tap(find.text('Scegli sulla mappa'));
    await settle(tester);
    await tester.tap(find.byKey(const Key('fake-map-tap')));
    await tester.pump();
    await tester.tap(find.text('Usa questo punto'));
    await settle(tester);

    expect(find.text('38.0,140.0'), findsOneWidget);
    expect(find.text('Posizione da aggiungere'), findsNothing);
    await tester.enterText(nameField(), 'Zao');
    await tester.tap(saveButton());
    await settle(tester);

    final stop = (await savedStops(tester)).single;
    expect(stop.position, const GeoPoint(38.0, 140.0));
    await closeDatabase(tester, db.close);
  });

  testWidgets('toccare l\'anteprima apre la mappa; chiusa con la X e salvando '
      'la posizione non cambia', (tester) async {
    await openForm(
      tester,
      stops: [('Sendai', 13, 15)],
      edit: 0,
      firstPosition: sendai.position,
    );

    // Tocco al centro della mappa: lo strato trasparente sopra di lei lo
    // intercetta (se non ci fosse, il tocco andrebbe al pulsante finto).
    await tester.tap(find.byKey(const Key('fake-map')));
    await settle(tester);
    expect(find.byType(MapPickerScreen), findsOneWidget);

    await tester.tap(find.byType(RoundBackButton).hitTestable());
    await settle(tester);
    expect(find.byType(MapPickerScreen), findsNothing);

    await tester.tap(saveButton());
    await settle(tester);
    final stop = (await savedStops(tester)).single;
    expect(stop.lat, sendai.position.lat);
    expect(stop.lng, sendai.position.lng);
    await closeDatabase(tester, db.close);
  });

  testWidgets('aprire i suggerimenti non ricrea la mappa di anteprima', (
    tester,
  ) async {
    _probeInits = 0;
    await openForm(
      tester,
      stops: [('Sendai', 13, 15)],
      edit: 0,
      firstPosition: sendai.position,
      mapBuilder: (context, spec) => const _MapProbe(),
    );
    expect(_probeInits, 1);

    photon.respond = (_) async => [sendai];
    await typeName(tester, 'Sendaix');
    expect(suggestion('Sendai'), findsOneWidget); // pannello aperto
    expect(_probeInits, 1, reason: 'la mappa non deve essere ricreata');
    await closeDatabase(tester, db.close);
  });

  testWidgets('in modifica: anteprima della posizione e Rimuovi posizione', (
    tester,
  ) async {
    await openForm(
      tester,
      stops: [('Sendai', 13, 15)],
      edit: 0,
      firstPosition: sendai.position,
    );

    expect(find.text('38.2677554,140.8691498'), findsOneWidget);
    await tester.tap(find.text('Rimuovi posizione'));
    await tester.pump();
    expect(find.text('38.2677554,140.8691498'), findsNothing);
    expect(find.text('Posizione da aggiungere'), findsOneWidget);
    await tester.tap(saveButton());
    await settle(tester);

    final stop = (await savedStops(tester)).single;
    expect(stop.lat, isNull);
    expect(stop.lng, isNull);
    expect(photon.calls, isEmpty);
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

/// Ricerca di luoghi finta: risponde con [respond] e ricorda i testi
/// cercati, così il test può contare le richieste.
class _FakeSearch implements PlaceSearch {
  _FakeSearch(this.respond);

  Future<List<Place>> Function(String text) respond;
  final calls = <String>[];

  @override
  Future<List<Place>> search(String text) {
    calls.add(text);
    return respond(text);
  }
}

/// Quante volte è stato creato lo State della mappa di prova.
int _probeInits = 0;

/// Mappa finta che conta le creazioni: se Flutter la ricrea (come farebbe
/// con la vera mappa nativa) il contatore sale.
class _MapProbe extends StatefulWidget {
  const _MapProbe();

  @override
  State<_MapProbe> createState() => _MapProbeState();
}

class _MapProbeState extends State<_MapProbe> {
  @override
  void initState() {
    super.initState();
    _probeInits++;
  }

  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}
