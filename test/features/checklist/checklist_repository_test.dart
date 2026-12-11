import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/features/checklist/data/checklist_repository.dart';

void main() {
  late AppDatabase db;
  late ChecklistRepository repo;

  setUp(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    db = AppDatabase(NativeDatabase.memory());
    repo = ChecklistRepository(db);
  });

  tearDown(() => db.close());

  Future<List<String>> names() async =>
      (await repo.watchCategories('t').first).map((c) => c.name).toList();

  group('categorie', () {
    test('createCategory: position = massimo + 1, 0 se nessuna', () async {
      final first = await repo.createCategory(tripId: 't', name: '  A ');
      await repo.createCategory(tripId: 't', name: 'B');
      await repo.createCategory(tripId: 't', name: 'C');
      final cats = await repo.watchCategories('t').first;
      expect(cats.map((c) => c.position), [0, 1, 2]);
      expect(cats.first.id, first);
      expect(cats.first.name, 'A');
    });

    test('renameCategory cambia nome e updatedAt', () async {
      final id = await repo.createCategory(tripId: 't', name: 'A');
      final before = (await repo.watchCategories('t').first).single;
      await Future<void>.delayed(const Duration(milliseconds: 5));
      await repo.renameCategory(id, ' Nuova ');
      final after = (await repo.watchCategories('t').first).single;
      expect(after.name, 'Nuova');
      expect(after.updatedAt.isAfter(before.updatedAt), true);
    });

    test(
      'deleteCategory cancella categoria e voci con lo stesso istante',
      () async {
        final c = await repo.createCategory(tripId: 't', name: 'A');
        final other = await repo.createCategory(tripId: 't', name: 'B');
        await repo.createItem(tripId: 't', categoryId: c, title: 'x');
        await repo.createItem(tripId: 't', categoryId: c, title: 'y');
        await repo.createItem(tripId: 't', categoryId: other, title: 'z');
        await repo.deleteCategory(c);

        expect((await repo.watchCategories('t').first).map((e) => e.id), [
          other,
        ]);
        expect((await repo.watchItems('t').first).map((e) => e.title), ['z']);

        final cats = await db.select(db.checklistCategories).get();
        final items = await db.select(db.checklistItems).get();
        final deletedCat = cats.firstWhere((e) => e.id == c);
        final deletedItems = items.where((e) => e.categoryId == c).toList();
        expect(deletedItems, hasLength(2));
        for (final i in deletedItems) {
          expect(i.deletedAt, deletedCat.deletedAt);
          expect(i.updatedAt, deletedCat.deletedAt);
        }
        expect(deletedCat.deletedAt, isNotNull);
      },
    );

    test('reorderCategories scrive la posizione = indice', () async {
      final a = await repo.createCategory(tripId: 't', name: 'a');
      final b = await repo.createCategory(tripId: 't', name: 'b');
      final c = await repo.createCategory(tripId: 't', name: 'c');
      await repo.reorderCategories([c, a, b]);
      expect(await names(), ['c', 'a', 'b']);
    });
  });

  group('voci', () {
    test('dueDate normalizzata a mezzanotte UTC, titolo con trim', () async {
      final c = await repo.createCategory(tripId: 't', name: 'A');
      final id = await repo.createItem(
        tripId: 't',
        categoryId: c,
        title: '  Passaporto ',
        dueDate: DateTime(2027, 1, 10, 15, 30),
      );
      final item = (await repo.watchItem(id).first)!;
      expect(item.title, 'Passaporto');
      expect(item.dueDate, DateTime.utc(2027, 1, 10));
      expect(item.done, false);
    });

    test('setDone imposta e azzera completedAt', () async {
      final c = await repo.createCategory(tripId: 't', name: 'A');
      final id = await repo.createItem(tripId: 't', categoryId: c, title: 'x');
      await repo.setDone(id, true);
      var item = (await repo.watchItem(id).first)!;
      expect(item.done, true);
      expect(item.completedAt, isNotNull);
      await repo.setDone(id, false);
      item = (await repo.watchItem(id).first)!;
      expect(item.done, false);
      expect(item.completedAt, isNull);
    });

    test('updateItem sposta categoria e non tocca done/completedAt', () async {
      final a = await repo.createCategory(tripId: 't', name: 'A');
      final b = await repo.createCategory(tripId: 't', name: 'B');
      final id = await repo.createItem(
        tripId: 't',
        categoryId: a,
        title: 'x',
        dueDate: DateTime(2027, 1, 10),
      );
      await repo.setDone(id, true);
      final before = (await repo.watchItem(id).first)!;
      await repo.updateItem(id, categoryId: b, title: ' y ', dueDate: null);
      final after = (await repo.watchItem(id).first)!;
      expect(after.categoryId, b);
      expect(after.title, 'y');
      expect(after.dueDate, isNull);
      expect(after.done, true);
      expect(after.completedAt, before.completedAt);
    });

    test('deleteItem: sparisce dagli stream', () async {
      final c = await repo.createCategory(tripId: 't', name: 'A');
      final id = await repo.createItem(tripId: 't', categoryId: c, title: 'x');
      await repo.deleteItem(id);
      expect(await repo.watchItems('t').first, isEmpty);
      expect(await repo.watchItem(id).first, isNull);
    });
  });
}
