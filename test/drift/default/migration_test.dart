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
import 'generated/schema_v4.dart' as v4;
import 'generated/schema_v5.dart' as v5;
import 'generated/schema_v6.dart' as v6;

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
          // Il database attuale sa migrare solo verso l'ultima versione:
          // le tabelle create passando da qui hanno già le colonne nuove.
          if (toVersion != versions.last) continue;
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

  // Migrazione v2 -> v4 (passa dalla 3): i viaggi esistenti (non cancellati) ricevono le
  // sei categorie pronte; quelli cancellati no.
  test('da v2 a v4 i viaggi attivi ricevono le categorie pronte', () async {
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
      newVersion: 4,
      createOld: v2.DatabaseAtV2.new,
      createNew: v4.DatabaseAtV4.new,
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

  // Migrazione v3 -> v4: ogni categoria resta "per scadenza" e le voci
  // ricevono 0, 1, 2... nell'ordine di creazione.
  test(
    'da v3 a v4 le voci ricevono la posizione in ordine di creazione',
    () async {
      const tripId = '0b6f6f0e-3c1a-4d2e-9f3a-1a2b3c4d5e6f';
      const catA = '2d8b8b2a-5e3c-4f40-9b5c-3c4d5e6f7081';
      const catB = '3e9c9c3b-6f4d-4051-8c6d-4d5e6f708192';

      v3.ChecklistItemsData item(String id, String category, String created) =>
          v3.ChecklistItemsData(
            id: id,
            createdAt: created,
            updatedAt: created,
            tripId: tripId,
            categoryId: category,
            title: 'voce $id',
            done: 0,
          );

      v3.ChecklistCategoriesData category(String id, int position) =>
          v3.ChecklistCategoriesData(
            id: id,
            createdAt: '2026-12-01T10:00:00.000Z',
            updatedAt: '2026-12-01T10:00:00.000Z',
            tripId: tripId,
            name: 'Cat $id',
            position: position,
          );

      await verifier.testWithDataIntegrity(
        oldVersion: 3,
        newVersion: 4,
        createOld: v3.DatabaseAtV3.new,
        createNew: v4.DatabaseAtV4.new,
        openTestedDatabase: AppDatabase.new,
        createItems: (batch, oldDb) {
          batch.insert(oldDb.checklistCategories, category(catA, 0));
          batch.insert(oldDb.checklistCategories, category(catB, 1));
          // Inserite in ordine B, A, C ma con createdAt crescente.
          batch.insert(
            oldDb.checklistItems,
            item('b', catA, '2026-12-01T10:00:01.000Z'),
          );
          batch.insert(
            oldDb.checklistItems,
            item('a', catA, '2026-12-01T10:00:02.000Z'),
          );
          batch.insert(
            oldDb.checklistItems,
            item('c', catA, '2026-12-01T10:00:03.000Z'),
          );
          batch.insert(
            oldDb.checklistItems,
            item('z', catB, '2026-12-01T10:00:09.000Z'),
          );
        },
        validateItems: (newDb) async {
          final categories = await newDb
              .select(newDb.checklistCategories)
              .get();
          expect(categories.map((c) => c.sortMode).toSet(), {'due'});
          expect(categories.map((c) => c.name).toSet(), {
            'Cat $catA',
            'Cat $catB',
          });
          final items = await (newDb.select(
            newDb.checklistItems,
          )..orderBy([(i) => OrderingTerm.asc(i.createdAt)])).get();
          expect(items.map((i) => i.id), ['b', 'a', 'c', 'z']);
          expect(items.map((i) => i.position), [0, 1, 2, 0]);
          expect(items.map((i) => i.title), [
            'voce b',
            'voce a',
            'voce c',
            'voce z',
          ]);
        },
      );
    },
  );

  // Migrazione v4 -> v6 (passa dalla 5): arriva la tabella dei documenti,
  // vuota e già con il collegamento alla checklist; viaggi, voci
  // dell'itinerario e checklist restano identici.
  test('da v4 a v6 i dati esistenti restano intatti', () async {
    const tripId = '0b6f6f0e-3c1a-4d2e-9f3a-1a2b3c4d5e6f';
    const catId = '2d8b8b2a-5e3c-4f40-9b5c-3c4d5e6f7081';
    const stamp = '2026-12-01T10:00:00.000Z';

    await verifier.testWithDataIntegrity(
      oldVersion: 4,
      newVersion: 6,
      createOld: v4.DatabaseAtV4.new,
      createNew: v6.DatabaseAtV6.new,
      openTestedDatabase: AppDatabase.new,
      createItems: (batch, oldDb) {
        batch.insert(
          oldDb.trips,
          v4.TripsData(
            id: tripId,
            createdAt: stamp,
            updatedAt: stamp,
            title: 'Giappone 2027',
            destination: 'Tokyo',
            startDate: '2027-04-01T00:00:00.000Z',
            endDate: '2027-04-15T00:00:00.000Z',
            timeZone: 'Asia/Tokyo',
            baseCurrency: 'JPY',
          ),
        );
        batch.insert(
          oldDb.itineraryItems,
          v4.ItineraryItemsData(
            id: 'voce',
            createdAt: stamp,
            updatedAt: stamp,
            tripId: tripId,
            date: '2027-04-02T00:00:00.000Z',
            startMinutes: 492,
            kind: 'transport',
            title: 'Shinkansen',
            place: 'Tokyo',
            notes: '',
          ),
        );
        batch.insert(
          oldDb.checklistCategories,
          v4.ChecklistCategoriesData(
            id: catId,
            createdAt: stamp,
            updatedAt: stamp,
            tripId: tripId,
            name: 'Documenti',
            position: 0,
            sortMode: 'manual',
          ),
        );
        batch.insert(
          oldDb.checklistItems,
          v4.ChecklistItemsData(
            id: 'passaporto',
            createdAt: stamp,
            updatedAt: stamp,
            tripId: tripId,
            categoryId: catId,
            title: 'Passaporto',
            done: 1,
            position: 3,
          ),
        );
      },
      validateItems: (newDb) async {
        final trip = (await newDb.select(newDb.trips).get()).single;
        expect(trip.id, tripId);
        expect(trip.title, 'Giappone 2027');
        expect(trip.endDate, '2027-04-15T00:00:00.000Z');
        final item = (await newDb.select(newDb.itineraryItems).get()).single;
        expect(item.id, 'voce');
        expect(item.startMinutes, 492);
        expect(item.kind, 'transport');
        expect(item.title, 'Shinkansen');
        final category =
            (await newDb.select(newDb.checklistCategories).get()).single;
        expect(category.sortMode, 'manual');
        expect(category.name, 'Documenti');
        final check = (await newDb.select(newDb.checklistItems).get()).single;
        expect(check.title, 'Passaporto');
        expect(check.done, 1);
        expect(check.position, 3);
        expect(await newDb.select(newDb.documents).get(), isEmpty);
      },
    );
  });

  // Migrazione v5 -> v6: i documenti esistenti restano identici e la nuova
  // colonna del collegamento alla checklist è null.
  test(
    'da v5 a v6 i documenti restano intatti, checklistItemId null',
    () async {
      const tripId = '0b6f6f0e-3c1a-4d2e-9f3a-1a2b3c4d5e6f';
      const stamp = '2026-12-01T10:00:00.000Z';

      await verifier.testWithDataIntegrity(
        oldVersion: 5,
        newVersion: 6,
        createOld: v5.DatabaseAtV5.new,
        createNew: v6.DatabaseAtV6.new,
        openTestedDatabase: AppDatabase.new,
        createItems: (batch, oldDb) {
          batch.insert(
            oldDb.trips,
            v5.TripsData(
              id: tripId,
              createdAt: stamp,
              updatedAt: stamp,
              title: 'Giappone 2027',
              destination: 'Tokyo',
              startDate: '2027-04-01T00:00:00.000Z',
              endDate: '2027-04-15T00:00:00.000Z',
              timeZone: 'Asia/Tokyo',
              baseCurrency: 'JPY',
            ),
          );
          batch.insert(
            oldDb.documents,
            v5.DocumentsData(
              id: 'doc',
              createdAt: stamp,
              updatedAt: stamp,
              tripId: tripId,
              title: 'Biglietto',
              kind: 'pdf',
              fileName: 'doc.pdf',
              itemId: 'voce',
            ),
          );
        },
        validateItems: (newDb) async {
          final trip = (await newDb.select(newDb.trips).get()).single;
          expect(trip.title, 'Giappone 2027');
          final doc = (await newDb.select(newDb.documents).get()).single;
          expect(doc.id, 'doc');
          expect(doc.title, 'Biglietto');
          expect(doc.fileName, 'doc.pdf');
          expect(doc.itemId, 'voce');
          expect(doc.checklistItemId, equals(null));
        },
      );
    },
  );
}
