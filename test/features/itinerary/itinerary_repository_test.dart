import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/core/map/geo_point.dart';
import 'package:tplanner/features/documents/data/documents_table.dart';
import 'package:tplanner/features/itinerary/data/itinerary_items_table.dart';
import 'package:tplanner/features/itinerary/data/itinerary_repository.dart';

void main() {
  late AppDatabase db;
  late ItineraryRepository repo;

  // Prima di ogni test: un database nuovo, in memoria.
  setUp(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    db = AppDatabase(NativeDatabase.memory());
    repo = ItineraryRepository(db);
  });

  tearDown(() => db.close());

  group('tappe', () {
    test(
      'crea una tappa e la ritrova, date normalizzate e nome senza spazi',
      () async {
        final id = await repo.createStop(
          tripId: 'trip-1',
          name: '  Firenze  ',
          arrivalDate: DateTime(2027, 5, 13, 18, 30),
          departureDate: DateTime(2027, 5, 15),
        );

        final stops = await repo.watchStops('trip-1').first;
        expect(stops, hasLength(1));
        final stop = stops.single;
        expect(stop.id, id);
        expect(stop.name, 'Firenze');
        expect(stop.arrivalDate, DateTime.utc(2027, 5, 13));
        expect(stop.departureDate, DateTime.utc(2027, 5, 15));
        expect(stop.notes, '');
        expect(await repo.watchStop(id).first, isNotNull);
      },
    );

    test('tappa con partenza prima dell\'arrivo: ArgumentError', () {
      expect(
        () => repo.createStop(
          tripId: 'trip-1',
          name: 'Sbagliata',
          arrivalDate: DateTime(2027, 5, 15),
          departureDate: DateTime(2027, 5, 13),
        ),
        throwsArgumentError,
      );
    });

    test('le tappe sono ordinate per arrivo e filtrate per viaggio', () async {
      await repo.createStop(
        tripId: 'trip-1',
        name: 'Siena',
        arrivalDate: DateTime(2027, 5, 16),
        departureDate: DateTime(2027, 5, 17),
      );
      await repo.createStop(
        tripId: 'trip-1',
        name: 'Firenze',
        arrivalDate: DateTime(2027, 5, 13),
        departureDate: DateTime(2027, 5, 15),
      );
      await repo.createStop(
        tripId: 'altro-viaggio',
        name: 'Parigi',
        arrivalDate: DateTime(2027, 5, 1),
        departureDate: DateTime(2027, 5, 2),
      );

      final names = (await repo.watchStops('trip-1').first).map((s) => s.name);
      expect(names, ['Firenze', 'Siena']);
    });

    test('updateStop modifica i campi e aggiorna updatedAt', () async {
      final id = await repo.createStop(
        tripId: 'trip-1',
        name: 'Firenze',
        arrivalDate: DateTime(2027, 5, 13),
        departureDate: DateTime(2027, 5, 15),
      );
      final before = (await repo.watchStop(id).first)!;

      await repo.updateStop(
        id,
        name: ' Fiesole ',
        arrivalDate: DateTime(2027, 5, 14),
        departureDate: DateTime(2027, 5, 14),
        notes: 'Bus 7',
        position: null,
      );

      final after = (await repo.watchStop(id).first)!;
      expect(after.name, 'Fiesole');
      expect(after.arrivalDate, DateTime.utc(2027, 5, 14));
      expect(after.departureDate, DateTime.utc(2027, 5, 14));
      expect(after.notes, 'Bus 7');
      expect(after.updatedAt.isBefore(before.updatedAt), isFalse);
    });

    test('createStop salva la posizione', () async {
      final id = await repo.createStop(
        tripId: 'trip-1',
        name: 'Sendai',
        arrivalDate: DateTime(2027, 5, 13),
        departureDate: DateTime(2027, 5, 15),
        position: const GeoPoint(38.2677554, 140.8691498),
      );

      final stop = (await repo.watchStop(id).first)!;
      expect(stop.lat, 38.2677554);
      expect(stop.lng, 140.8691498);
      expect(stop.position, const GeoPoint(38.2677554, 140.8691498));
    });

    test('createStop senza posizione: lat e lng null', () async {
      final id = await repo.createStop(
        tripId: 'trip-1',
        name: 'Firenze',
        arrivalDate: DateTime(2027, 5, 13),
        departureDate: DateTime(2027, 5, 15),
      );

      final stop = (await repo.watchStop(id).first)!;
      expect(stop.lat, isNull);
      expect(stop.lng, isNull);
      expect(stop.position, isNull);
    });

    test('updateStop cambia e poi toglie la posizione', () async {
      final id = await repo.createStop(
        tripId: 'trip-1',
        name: 'Firenze',
        arrivalDate: DateTime(2027, 5, 13),
        departureDate: DateTime(2027, 5, 15),
      );

      Future<void> update(GeoPoint? position) => repo.updateStop(
        id,
        name: 'Firenze',
        arrivalDate: DateTime(2027, 5, 13),
        departureDate: DateTime(2027, 5, 15),
        notes: '',
        position: position,
      );

      await update(const GeoPoint(43.7696, 11.2558));
      final withPos = (await repo.watchStop(id).first)!;
      expect(withPos.position, const GeoPoint(43.7696, 11.2558));

      await update(null);
      final without = (await repo.watchStop(id).first)!;
      expect(without.lat, isNull);
      expect(without.lng, isNull);
      expect(without.updatedAt.isBefore(withPos.updatedAt), isFalse);
    });

    test(
      'deleteStop la toglie dallo stream ma la riga resta con deletedAt',
      () async {
        final id = await repo.createStop(
          tripId: 'trip-1',
          name: 'Firenze',
          arrivalDate: DateTime(2027, 5, 13),
          departureDate: DateTime(2027, 5, 15),
        );

        await repo.deleteStop(id);

        expect(await repo.watchStops('trip-1').first, isEmpty);
        expect(await repo.watchStop(id).first, isNull);
        final row = await (db.select(
          db.stops,
        )..where((s) => s.id.equals(id))).getSingle();
        expect(row.deletedAt, isNotNull);
      },
    );
  });

  group('tappe che si sovrappongono', () {
    Future<String> firenze() => repo.createStop(
      tripId: 'trip-1',
      name: 'Firenze',
      arrivalDate: DateTime(2027, 5, 13),
      departureDate: DateTime(2027, 5, 15),
    );

    test(
      'createStop rifiuta una sovrapposizione e dice con quale tappa',
      () async {
        await firenze();

        await expectLater(
          repo.createStop(
            tripId: 'trip-1',
            name: 'Siena',
            arrivalDate: DateTime(2027, 5, 14),
            departureDate: DateTime(2027, 5, 16),
          ),
          throwsA(
            isA<StopOverlapException>().having(
              (e) => e.other.name,
              'other.name',
              'Firenze',
            ),
          ),
        );
        expect(await repo.watchStops('trip-1').first, hasLength(1));
      },
    );

    test('il giorno di trasferimento condiviso è ammesso', () async {
      await firenze();
      await repo.createStop(
        tripId: 'trip-1',
        name: 'Siena',
        arrivalDate: DateTime(2027, 5, 15),
        departureDate: DateTime(2027, 5, 16),
      );
      expect(await repo.watchStops('trip-1').first, hasLength(2));
    });

    test('tappe di altri viaggi e tappe cancellate non contano', () async {
      await repo.createStop(
        tripId: 'altro-viaggio',
        name: 'Parigi',
        arrivalDate: DateTime(2027, 5, 13),
        departureDate: DateTime(2027, 5, 15),
      );
      final id = await firenze();
      await repo.deleteStop(id);

      await firenze();
      expect(await repo.watchStops('trip-1').first, hasLength(1));
    });

    test('updateStop non conta la tappa stessa ma rifiuta le altre', () async {
      final id = await firenze();
      await repo.createStop(
        tripId: 'trip-1',
        name: 'Siena',
        arrivalDate: DateTime(2027, 5, 15),
        departureDate: DateTime(2027, 5, 17),
      );

      // Allungare Firenze di un giorno all'indietro: nessun problema.
      await repo.updateStop(
        id,
        name: 'Firenze',
        arrivalDate: DateTime(2027, 5, 12),
        departureDate: DateTime(2027, 5, 15),
        notes: '',
        position: null,
      );
      // Allungarla dentro Siena: rifiutato.
      await expectLater(
        repo.updateStop(
          id,
          name: 'Firenze',
          arrivalDate: DateTime(2027, 5, 12),
          departureDate: DateTime(2027, 5, 16),
          notes: '',
          position: null,
        ),
        throwsA(isA<StopOverlapException>()),
      );
    });
  });

  group('voci', () {
    Future<String> createSample({int? startMinutes}) => repo.createItem(
      tripId: 'trip-1',
      date: DateTime(2027, 5, 14, 9),
      startMinutes: startMinutes,
      kind: ItemKind.transport,
      title: '  Treno per Siena  ',
    );

    test('crea una voce senza orario', () async {
      final id = await createSample();

      final item = (await repo.watchItems('trip-1').first).single;
      expect(item.id, id);
      expect(item.startMinutes, isNull);
      expect(item.kind, ItemKind.transport);
      expect(item.title, 'Treno per Siena');
      expect(item.date, DateTime.utc(2027, 5, 14));
      expect(item.place, '');
      expect(item.notes, '');
    });

    test('startMinutes 1440 o -1: ArgumentError', () {
      expect(() => createSample(startMinutes: 1440), throwsArgumentError);
      expect(() => createSample(startMinutes: -1), throwsArgumentError);
    });

    test('startMinutes 0 (mezzanotte) è valido', () async {
      final id = await createSample(startMinutes: 0);
      expect((await repo.watchItem(id).first)!.startMinutes, 0);
    });

    test('updateItem con startMinutes null toglie l\'orario', () async {
      final id = await createSample(startMinutes: 492);
      expect((await repo.watchItem(id).first)!.startMinutes, 492);

      await repo.updateItem(
        id,
        date: DateTime(2027, 5, 15),
        startMinutes: null,
        kind: ItemKind.activity,
        title: ' Passeggiata ',
        place: ' Piazza del Campo ',
        notes: 'Con calma',
      );

      final item = (await repo.watchItem(id).first)!;
      expect(item.startMinutes, isNull);
      expect(item.date, DateTime.utc(2027, 5, 15));
      expect(item.kind, ItemKind.activity);
      expect(item.title, 'Passeggiata');
      expect(item.place, 'Piazza del Campo');
      expect(item.notes, 'Con calma');
      expect(item.updatedAt.isBefore(item.createdAt), isFalse);
    });

    test(
      'updateItem con startMinutes fuori intervallo: ArgumentError',
      () async {
        final id = await createSample();
        expect(
          () => repo.updateItem(
            id,
            date: DateTime(2027, 5, 15),
            startMinutes: 1440,
            kind: ItemKind.activity,
            title: 'X',
            place: '',
            notes: '',
          ),
          throwsArgumentError,
        );
      },
    );

    test('deleteItem la toglie dallo stream', () async {
      final id = await createSample();

      await repo.deleteItem(id);

      expect(await repo.watchItems('trip-1').first, isEmpty);
      expect(await repo.watchItem(id).first, isNull);
      final row = await (db.select(
        db.itineraryItems,
      )..where((i) => i.id.equals(id))).getSingle();
      expect(row.deletedAt, isNotNull);
    });

    test(
      'deleteItem scollega i documenti della voce e aggiorna updatedAt',
      () async {
        final id = await createSample();
        final other = await createSample();
        final old = DateTime.utc(2026, 12, 1);
        Future<String> insertDoc(String? itemId) async {
          final row = await db
              .into(db.documents)
              .insertReturning(
                DocumentsCompanion.insert(
                  tripId: 'trip-1',
                  title: 'Biglietto',
                  kind: DocumentKind.pdf,
                  fileName: 'x.pdf',
                  itemId: Value(itemId),
                  updatedAt: Value(old),
                ),
              );
          return row.id;
        }

        final linked = await insertDoc(id);
        final untouched = await insertDoc(other);

        await repo.deleteItem(id);

        final docs = {
          for (final d in await db.select(db.documents).get()) d.id: d,
        };
        // Il documento resta (non cancellato) ma senza voce.
        expect(docs[linked]!.itemId, isNull);
        expect(docs[linked]!.deletedAt, isNull);
        expect(docs[linked]!.updatedAt.isAfter(old), isTrue);
        // Quello di un'altra voce non cambia.
        expect(docs[untouched]!.itemId, other);
        expect(docs[untouched]!.updatedAt, old);
      },
    );

    test('le voci sono filtrate per viaggio', () async {
      await createSample();
      await repo.createItem(
        tripId: 'altro-viaggio',
        date: DateTime(2027, 5, 14),
        kind: ItemKind.stay,
        title: 'Hotel',
      );

      final titles = (await repo.watchItems('trip-1').first).map(
        (i) => i.title,
      );
      expect(titles, ['Treno per Siena']);
    });
  });
}
