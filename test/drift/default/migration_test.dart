// dart format width=80
// ignore_for_file: unused_local_variable, unused_import
import 'package:drift/drift.dart';
import 'package:drift_dev/api/migrations_native.dart';
import 'package:tplanner/core/database/app_database.dart';
import 'package:flutter_test/flutter_test.dart';

import 'generated/schema.dart';

import 'generated/schema_v1.dart' as v1;
import 'generated/schema_v2.dart' as v2;
import 'generated/schema_v3.dart' as v3;

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late SchemaVerifier verifier;

  setUpAll(() {
    verifier = SchemaVerifier(GeneratedHelper());
  });

  group('simple database migrations', () {
    // These simple tests verify all possible schema updates with a simple (no
    // data) migration. This is a quick way to ensure that written database
    // migrations properly alter the schema.
    const versions = GeneratedHelper.versions;
    for (final (i, fromVersion) in versions.indexed) {
      group('from $fromVersion', () {
        for (final toVersion in versions.skip(i + 1)) {
          test('to $toVersion', () async {
            final schema = await verifier.schemaAt(fromVersion);
            final db = AppDatabase(schema.newConnection());
            await verifier.migrateAndValidate(db, toVersion);
            await db.close();
          });
        }
      });
    }
  });

  // Migrazione con dati: un viaggio salvato con la versione 1 deve
  // esserci ancora, identico, dopo il passaggio alla versione 2.
  // Le nuove tabelle partono vuote.
  test('da v1 a v2 i viaggi esistenti restano intatti', () async {
    const trip = (
      id: '0b6f6f0e-3c1a-4d2e-9f3a-1a2b3c4d5e6f',
      createdAt: '2026-12-01T10:00:00.000Z',
      updatedAt: '2026-12-01T10:00:00.000Z',
      title: 'Giappone 2027',
      destination: 'Tokyo',
      startDate: '2027-04-01T00:00:00.000Z',
      endDate: '2027-04-15T00:00:00.000Z',
      timeZone: 'Asia/Tokyo',
      baseCurrency: 'JPY',
    );

    await verifier.testWithDataIntegrity(
      oldVersion: 1,
      newVersion: 2,
      createOld: v1.DatabaseAtV1.new,
      createNew: v2.DatabaseAtV2.new,
      openTestedDatabase: AppDatabase.new,
      createItems: (batch, oldDb) {
        batch.insert(
          oldDb.trips,
          v1.TripsData(
            id: trip.id,
            createdAt: trip.createdAt,
            updatedAt: trip.updatedAt,
            title: trip.title,
            destination: trip.destination,
            startDate: trip.startDate,
            endDate: trip.endDate,
            timeZone: trip.timeZone,
            baseCurrency: trip.baseCurrency,
          ),
        );
      },
      validateItems: (newDb) async {
        expect(await newDb.select(newDb.trips).get(), [
          v2.TripsData(
            id: trip.id,
            createdAt: trip.createdAt,
            updatedAt: trip.updatedAt,
            title: trip.title,
            destination: trip.destination,
            startDate: trip.startDate,
            endDate: trip.endDate,
            timeZone: trip.timeZone,
            baseCurrency: trip.baseCurrency,
          ),
        ]);
        expect(await newDb.select(newDb.stops).get(), isEmpty);
        expect(await newDb.select(newDb.itineraryItems).get(), isEmpty);
      },
    );
  });

  // Migrazione v2 -> v3: i viaggi esistenti (non cancellati) ricevono le
  // sei categorie pronte; quelli cancellati no.
  test('da v2 a v3 i viaggi attivi ricevono le categorie pronte', () async {
    const liveId = '0b6f6f0e-3c1a-4d2e-9f3a-1a2b3c4d5e6f';
    const deletedId = '1c7a7a1f-4d2b-4e3f-8a4b-2b3c4d5e6f70';

    v2.TripsData trip(String id, {String? deletedAt}) => v2.TripsData(
      id: id,
      createdAt: '2026-12-01T10:00:00.000Z',
      updatedAt: '2026-12-01T10:00:00.000Z',
      deletedAt: deletedAt,
      title: 'Giappone 2027',
      destination: 'Tokyo',
      startDate: '2027-04-01T00:00:00.000Z',
      endDate: '2027-04-15T00:00:00.000Z',
      timeZone: 'Asia/Tokyo',
      baseCurrency: 'JPY',
    );

    await verifier.testWithDataIntegrity(
      oldVersion: 2,
      newVersion: 3,
      createOld: v2.DatabaseAtV2.new,
      createNew: v3.DatabaseAtV3.new,
      openTestedDatabase: AppDatabase.new,
      createItems: (batch, oldDb) {
        batch.insert(oldDb.trips, trip(liveId));
        batch.insert(
          oldDb.trips,
          trip(deletedId, deletedAt: '2026-12-05T10:00:00.000Z'),
        );
      },
      validateItems: (newDb) async {
        final categories = await (newDb.select(
          newDb.checklistCategories,
        )..orderBy([(c) => OrderingTerm.asc(c.position)])).get();
        expect(categories.map((c) => c.tripId).toSet(), {liveId});
        expect(categories.map((c) => c.name), [
          'Da prenotare',
          'Documenti',
          'Vestiti',
          'Igiene',
          'Elettronica',
          'Varie',
        ]);
        expect(categories.map((c) => c.position), [0, 1, 2, 3, 4, 5]);
        expect(categories.every((c) => c.id.isNotEmpty), isTrue);
        expect(categories.map((c) => c.id).toSet(), hasLength(6));
        expect(await newDb.select(newDb.checklistItems).get(), isEmpty);
      },
    );
  });
}
