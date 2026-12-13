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
import 'generated/schema_v7.dart' as v7;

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

  // Migrazione v2 -> v7 (passa dalla 3): i viaggi esistenti (non
  // cancellati) ricevono subito le due categorie fisse, e nient'altro.
  test('da v2 a v7 i viaggi attivi ricevono le due categorie fisse', () async {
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
      newVersion: 7,
      createOld: v2.DatabaseAtV2.new,
      createNew: v7.DatabaseAtV7.new,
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
        expect(categories.map((c) => c.tripId), [liveId, liveId]);
        expect(categories.map((c) => c.kind), ['preparation', 'during']);
        expect(categories.map((c) => c.name), ['preparation', 'during']);
        expect(categories.map((c) => c.position), [0, 1]);
        expect(categories.map((c) => c.sortMode), ['due', 'due']);
        expect(categories.map((c) => c.deletedAt), [null, null]);
        expect(categories.map((c) => c.id).toSet(), hasLength(2));
        expect(await newDb.select(newDb.checklistItems).get(), isEmpty);
      },
    );
  });

  // Migrazione v6 -> v7: le categorie libere diventano le due fisse. Tutte
  // le voci non cancellate finiscono in "Preparazione viaggio" nell'ordine
  // di prima; le vecchie categorie restano, cancellate (morbido).
  test('da v6 a v7 le voci passano nella categoria di preparazione', () async {
    const tripA = '0b6f6f0e-3c1a-4d2e-9f3a-1a2b3c4d5e6f';
    const tripB = '1c7a7a1f-4d2b-4e3f-8a4b-2b3c4d5e6f70';
    const prenotare = '2d8b8b2a-5e3c-4f40-9b5c-3c4d5e6f7081';
    const vestiti = '3e9c9c3b-6f4d-4051-8c6d-4d5e6f708192';
    const spesa = '4fadad4c-7a5e-4162-9d7e-5e6f708192a3';
    const stamp = '2026-12-01T10:00:00.000Z';

    v6.TripsData trip(String id) => v6.TripsData(
      id: id,
      createdAt: stamp,
      updatedAt: stamp,
      title: 'Viaggio $id',
      destination: 'Tokyo',
      startDate: '2027-04-01T00:00:00.000Z',
      endDate: '2027-04-15T00:00:00.000Z',
      timeZone: 'Asia/Tokyo',
      baseCurrency: 'JPY',
    );

    v6.ChecklistCategoriesData category(
      String id,
      String name,
      int pos, {
      String tripId = tripA,
      String sortMode = 'due',
    }) => v6.ChecklistCategoriesData(
      id: id,
      createdAt: stamp,
      updatedAt: stamp,
      tripId: tripId,
      name: name,
      position: pos,
      sortMode: sortMode,
    );

    v6.ChecklistItemsData item(
      String id,
      String categoryId,
      int position, {
      int done = 0,
      String? deletedAt,
    }) => v6.ChecklistItemsData(
      id: id,
      createdAt: stamp,
      updatedAt: stamp,
      deletedAt: deletedAt,
      tripId: tripA,
      categoryId: categoryId,
      title: 'Voce $id',
      done: done,
      completedAt: done == 1 ? stamp : null,
      position: position,
    );

    await verifier.testWithDataIntegrity(
      oldVersion: 6,
      newVersion: 7,
      createOld: v6.DatabaseAtV6.new,
      createNew: v7.DatabaseAtV7.new,
      openTestedDatabase: AppDatabase.new,
      createItems: (batch, oldDb) {
        batch.insert(oldDb.trips, trip(tripA));
        batch.insert(oldDb.trips, trip(tripB));
        // Inserite in ordine sparso: conta la posizione, non l'inserimento.
        batch.insert(
          oldDb.checklistCategories,
          category(vestiti, 'Vestiti', 1),
        );
        batch.insert(
          oldDb.checklistCategories,
          category(prenotare, 'Da prenotare', 0, sortMode: 'manual'),
        );
        // Il viaggio B ha solo una categoria ordinata per scadenza.
        batch.insert(
          oldDb.checklistCategories,
          category(spesa, 'Spesa', 0, tripId: tripB),
        );
        batch.insert(
          oldDb.checklistItems,
          item('y1', vestiti, 1, deletedAt: '2026-12-02T10:00:00.000Z'),
        );
        batch.insert(oldDb.checklistItems, item('y0', vestiti, 0, done: 1));
        batch.insert(oldDb.checklistItems, item('x1', prenotare, 1));
        batch.insert(oldDb.checklistItems, item('x0', prenotare, 0));
        batch.insert(
          oldDb.documents,
          v6.DocumentsData(
            id: 'doc',
            createdAt: stamp,
            updatedAt: stamp,
            tripId: tripA,
            title: 'Biglietto',
            kind: 'pdf',
            fileName: 'doc.pdf',
            checklistItemId: 'x1',
          ),
        );
      },
      validateItems: (newDb) async {
        Future<List<v7.ChecklistCategoriesData>> liveCategories(
          String tripId,
        ) =>
            (newDb.select(newDb.checklistCategories)
                  ..where((c) => c.tripId.equals(tripId) & c.deletedAt.isNull())
                  ..orderBy([(c) => OrderingTerm.asc(c.position)]))
                .get();

        final a = await liveCategories(tripA);
        expect(a.map((c) => c.kind), ['preparation', 'during']);
        expect(a.map((c) => c.name), ['preparation', 'during']);
        expect(a.map((c) => c.position), [0, 1]);
        // Una vecchia categoria era manuale: la preparazione resta manuale
        // (le voci hanno già l'ordine di prima in `position`).
        expect(a.map((c) => c.sortMode), ['manual', 'due']);
        expect(
          a.map((c) => c.id).toSet().intersection({prenotare, vestiti}),
          isEmpty,
        );
        final preparation = a.first.id;

        // Le vecchie categorie restano, cancellate.
        final old = await (newDb.select(
          newDb.checklistCategories,
        )..where((c) => c.id.isIn([prenotare, vestiti]))).get();
        expect(old, hasLength(2));
        expect(old.every((c) => c.deletedAt != null), isTrue);

        final items = {
          for (final i in await newDb.select(newDb.checklistItems).get())
            i.id: i,
        };
        // x0, x1, y0 in preparazione nell'ordine di prima, da 0.
        for (final (pos, id) in ['x0', 'x1', 'y0'].indexed) {
          expect(items[id]!.categoryId, preparation, reason: id);
          expect(items[id]!.position, pos, reason: id);
          expect(items[id]!.deletedAt, equals(null), reason: id);
          expect(items[id]!.updatedAt, isNot(stamp), reason: id);
        }
        expect(items['y0']!.done, 1);
        expect(items['y0']!.completedAt, stamp);
        // La voce cancellata resta dov'era.
        expect(items['y1']!.categoryId, vestiti);
        expect(items['y1']!.position, 1);
        expect(items['y1']!.deletedAt, '2026-12-02T10:00:00.000Z');
        expect(items['y1']!.updatedAt, stamp);

        final doc = (await newDb.select(newDb.documents).get()).single;
        expect(doc.checklistItemId, 'x1');

        final b = await liveCategories(tripB);
        expect(b.map((c) => c.kind), ['preparation', 'during']);
        expect(b.map((c) => c.position), [0, 1]);
        // Solo categorie per scadenza: la preparazione resta per scadenza.
        expect(b.map((c) => c.sortMode), ['due', 'due']);
      },
    );
  });

  // Se la conversione alla v7 si interrompe a metà (qui un trigger fa
  // fallire lo spostamento delle voci), il database deve restare alla v6
  // com'era, senza la colonna `kind`: al riavvio la migrazione riparte.
  test(
    'da v6 a v7 una migrazione interrotta non lascia nulla a metà',
    () async {
      const tripId = '0b6f6f0e-3c1a-4d2e-9f3a-1a2b3c4d5e6f';
      const catId = '2d8b8b2a-5e3c-4f40-9b5c-3c4d5e6f7081';
      const stamp = '2026-12-01T10:00:00.000Z';

      final schema = await verifier.schemaAt(6);
      final raw = schema.rawDatabase;
      raw.execute(
        "INSERT INTO trips (id, created_at, updated_at, title, destination, "
        "start_date, end_date, time_zone, base_currency) VALUES ('$tripId', "
        "'$stamp', '$stamp', 'Giappone 2027', 'Tokyo', "
        "'2027-04-01T00:00:00.000Z', '2027-04-15T00:00:00.000Z', "
        "'Asia/Tokyo', 'JPY')",
      );
      raw.execute(
        "INSERT INTO checklist_categories (id, created_at, updated_at, "
        "trip_id, name, position, sort_mode) VALUES ('$catId', '$stamp', "
        "'$stamp', '$tripId', 'Documenti', 0, 'manual')",
      );
      raw.execute(
        "INSERT INTO checklist_items (id, created_at, updated_at, trip_id, "
        "category_id, title, done, position) VALUES ('passaporto', '$stamp', "
        "'$stamp', '$tripId', '$catId', 'Passaporto', 0, 0)",
      );
      raw.execute(
        'CREATE TRIGGER guasto BEFORE UPDATE ON checklist_items '
        "BEGIN SELECT RAISE(ABORT, 'guasto simulato'); END",
      );

      final failing = AppDatabase(schema.newConnection());
      await expectLater(
        failing.customSelect('SELECT 1').get(),
        throwsA(anything),
      );
      await failing.close();

      int userVersion() =>
          raw.select('PRAGMA user_version').single.values.single as int;
      List<String> categoryColumns() => [
        for (final row in raw.select('PRAGMA table_info(checklist_categories)'))
          row['name'] as String,
      ];
      expect(userVersion(), 6);
      expect(categoryColumns(), isNot(contains('kind')));
      expect(
        raw.select('SELECT id FROM checklist_categories').map((r) => r['id']),
        [catId],
      );

      // Riparato il guasto, la migrazione riparte da capo e va a buon fine.
      raw.execute('DROP TRIGGER guasto');
      final db = AppDatabase(schema.newConnection());
      await verifier.migrateAndValidate(db, 7);
      final item = (await db.select(db.checklistItems).get()).single;
      final preparation = (await (db.select(
        db.checklistCategories,
      )..where((c) => c.deletedAt.isNull())).get()).first;
      expect(item.categoryId, preparation.id);
      await db.close();
      expect(userVersion(), 7);
    },
  );

  // Migrazione v3 -> v7 (passa dalla 4): le voci ricevono 0, 1, 2...
  // nell'ordine di creazione (v4), poi passano in "Preparazione viaggio"
  // in quell'ordine, categoria per categoria (v7).
  test(
    'da v3 a v7 le voci restano in ordine di creazione, in preparazione',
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
        newVersion: 7,
        createOld: v3.DatabaseAtV3.new,
        createNew: v7.DatabaseAtV7.new,
        openTestedDatabase: AppDatabase.new,
        createItems: (batch, oldDb) {
          batch.insert(
            oldDb.trips,
            v3.TripsData(
              id: tripId,
              createdAt: '2026-12-01T10:00:00.000Z',
              updatedAt: '2026-12-01T10:00:00.000Z',
              title: 'Giappone 2027',
              destination: 'Tokyo',
              startDate: '2027-04-01T00:00:00.000Z',
              endDate: '2027-04-15T00:00:00.000Z',
              timeZone: 'Asia/Tokyo',
              baseCurrency: 'JPY',
            ),
          );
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
          final categories = await (newDb.select(
            newDb.checklistCategories,
          )..orderBy([(c) => OrderingTerm.asc(c.position)])).get();
          final live = categories.where((c) => c.deletedAt == null).toList();
          expect(live.map((c) => c.kind), ['preparation', 'during']);
          final old = categories.where((c) => c.deletedAt != null);
          expect(old.map((c) => c.id).toSet(), {catA, catB});
          final items = await (newDb.select(
            newDb.checklistItems,
          )..orderBy([(i) => OrderingTerm.asc(i.position)])).get();
          expect(items.map((i) => i.id), ['b', 'a', 'c', 'z']);
          expect(items.map((i) => i.position), [0, 1, 2, 3]);
          expect(items.map((i) => i.categoryId).toSet(), {live.first.id});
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

  // Migrazione v4 -> v7 (passa dalla 5 e dalla 6): arriva la tabella dei
  // documenti, vuota e già con il collegamento alla checklist; viaggi e
  // voci dell'itinerario restano identici; la voce della checklist resta
  // uguale ma passa nella categoria fissa di preparazione (v7).
  test('da v4 a v7 i dati esistenti restano intatti', () async {
    const tripId = '0b6f6f0e-3c1a-4d2e-9f3a-1a2b3c4d5e6f';
    const catId = '2d8b8b2a-5e3c-4f40-9b5c-3c4d5e6f7081';
    const stamp = '2026-12-01T10:00:00.000Z';

    await verifier.testWithDataIntegrity(
      oldVersion: 4,
      newVersion: 7,
      createOld: v4.DatabaseAtV4.new,
      createNew: v7.DatabaseAtV7.new,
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
        final old = (await (newDb.select(
          newDb.checklistCategories,
        )..where((c) => c.id.equals(catId))).get()).single;
        expect(old.name, 'Documenti');
        expect(old.deletedAt, isNot(equals(null)));
        final preparation =
            (await (newDb.select(newDb.checklistCategories)..where(
                      (c) =>
                          c.kind.equals('preparation') & c.deletedAt.isNull(),
                    ))
                    .get())
                .single;
        final check = (await newDb.select(newDb.checklistItems).get()).single;
        expect(check.id, 'passaporto');
        expect(check.title, 'Passaporto');
        expect(check.done, 1);
        expect(check.categoryId, preparation.id);
        expect(check.position, 0);
        expect(await newDb.select(newDb.documents).get(), isEmpty);
      },
    );
  });

  // Migrazione v5 -> v7 (passa dalla 6): i documenti esistenti restano
  // identici e la nuova colonna del collegamento alla checklist è null.
  test(
    'da v5 a v7 i documenti restano intatti, checklistItemId null',
    () async {
      const tripId = '0b6f6f0e-3c1a-4d2e-9f3a-1a2b3c4d5e6f';
      const stamp = '2026-12-01T10:00:00.000Z';

      await verifier.testWithDataIntegrity(
        oldVersion: 5,
        newVersion: 7,
        createOld: v5.DatabaseAtV5.new,
        createNew: v7.DatabaseAtV7.new,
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
