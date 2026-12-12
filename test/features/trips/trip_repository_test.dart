import 'package:drift/drift.dart' show OrderingTerm, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/features/trips/data/trip_repository.dart';

void main() {
  late AppDatabase db;
  late TripRepository repo;

  // Prima di ogni test: un database nuovo, in memoria (nessun file su disco).
  setUp(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    db = AppDatabase(NativeDatabase.memory());
    repo = TripRepository(db);
  });

  tearDown(() => db.close());

  Future<String> createSample({String title = 'Giappone 2027'}) {
    return repo.createTrip(
      title: '  $title  ',
      destination: 'Tokyo',
      startDate: DateTime(2027, 4, 1, 15, 30),
      endDate: DateTime(2027, 4, 15),
      timeZone: 'Asia/Tokyo',
      baseCurrency: 'jpy',
      defaultCategoryNames: const [],
    );
  }

  test('crea un viaggio e lo ritrova nell\'elenco', () async {
    final id = await createSample();

    final trips = await repo.watchTrips().first;
    expect(trips, hasLength(1));

    final trip = trips.single;
    expect(trip.id, id);
    expect(trip.title, 'Giappone 2027'); // spazi tolti
    expect(trip.baseCurrency, 'JPY'); // maiuscolo
    expect(trip.timeZone, 'Asia/Tokyo');
    expect(trip.deletedAt, isNull);
  });

  test('l\'ID è un UUID v4', () async {
    final id = await createSample();
    final uuidV4 = RegExp(
      r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
    );
    expect(uuidV4.hasMatch(id), isTrue, reason: 'ID ricevuto: $id');
  });

  test('le date sono salvate e rilette come mezzanotte UTC', () async {
    await createSample();
    final trip = (await repo.watchTrips().first).single;

    expect(trip.startDate, DateTime.utc(2027, 4, 1));
    expect(trip.endDate, DateTime.utc(2027, 4, 15));
    expect(trip.startDate.isUtc, isTrue);
    expect(trip.createdAt.isUtc, isTrue);
    expect(trip.updatedAt.isUtc, isTrue);
  });

  Future<List<ChecklistCategory>> categoriesOf(String tripId) {
    return (db.select(db.checklistCategories)
          ..where((c) => c.tripId.equals(tripId))
          ..orderBy([(c) => OrderingTerm.asc(c.position)]))
        .get();
  }

  test('crea una categoria per nome, con position 0..n-1', () async {
    final id = await repo.createTrip(
      title: 'Con categorie',
      destination: '',
      startDate: DateTime(2027, 4, 1),
      endDate: DateTime(2027, 4, 5),
      timeZone: 'Europe/Rome',
      baseCurrency: 'EUR',
      defaultCategoryNames: const ['A', 'B', 'C'],
    );

    final categories = await categoriesOf(id);
    expect(categories.map((c) => c.name), ['A', 'B', 'C']);
    expect(categories.map((c) => c.position), [0, 1, 2]);
  });

  test('senza nomi non crea categorie', () async {
    final id = await createSample();
    expect(await categoriesOf(id), isEmpty);
  });

  test('se una categoria fallisce non resta nemmeno il viaggio', () async {
    await expectLater(
      repo.createTrip(
        title: 'Fallito',
        destination: '',
        startDate: DateTime(2027, 4, 1),
        endDate: DateTime(2027, 4, 5),
        timeZone: 'Europe/Rome',
        baseCurrency: 'EUR',
        defaultCategoryNames: const ['A', ''],
      ),
      throwsA(anything),
    );

    expect(await db.select(db.trips).get(), isEmpty);
    expect(await db.select(db.checklistCategories).get(), isEmpty);
  });

  test('rifiuta una data di fine prima dell\'inizio', () async {
    expect(
      () => repo.createTrip(
        title: 'Sbagliato',
        destination: '',
        startDate: DateTime(2027, 4, 10),
        endDate: DateTime(2027, 4, 1),
        timeZone: 'Europe/Rome',
        baseCurrency: 'EUR',
        defaultCategoryNames: const [],
      ),
      throwsArgumentError,
    );
  });

  test('i viaggi sono ordinati per data di inizio', () async {
    await repo.createTrip(
      title: 'Dopo',
      destination: '',
      startDate: DateTime(2027, 8, 1),
      endDate: DateTime(2027, 8, 5),
      timeZone: 'Europe/Rome',
      baseCurrency: 'EUR',
      defaultCategoryNames: const [],
    );
    await createSample(title: 'Prima');

    final titles = (await repo.watchTrips().first).map((t) => t.title);
    expect(titles, ['Prima', 'Dopo']);
  });

  test(
    'la cancellazione è morbida: sparisce dall\'elenco ma resta nel DB',
    () async {
      final id = await createSample();
      await repo.deleteTrip(id);

      expect(await repo.watchTrips().first, isEmpty);
      expect(await repo.watchTrip(id).first, isNull);

      final row = await (db.select(
        db.trips,
      )..where((t) => t.id.equals(id))).getSingle();
      expect(row.deletedAt, isNotNull);
    },
  );
}
