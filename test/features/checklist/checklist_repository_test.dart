import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/features/checklist/data/checklist_repository.dart';
import 'package:tplanner/features/checklist/data/checklist_tables.dart';
import 'package:tplanner/features/checklist/data/checklist_view.dart';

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

  group('categorie fisse', () {
    test('ensureFixedCategories crea preparazione e durante', () async {
      await repo.ensureFixedCategories('t');
      final cats = await repo.watchCategories('t').first;
      expect(cats.map((c) => c.kind), [
        ChecklistCategoryKind.preparation,
        ChecklistCategoryKind.during,
      ]);
      expect(cats.map((c) => c.name), ['preparation', 'during']);
      expect(cats.map((c) => c.position), [0, 1]);
      expect(cats.map((c) => c.sortModeValue).toSet(), {ChecklistSortMode.due});
    });

    test('ensureFixedCategories due volte: sempre due categorie', () async {
      await repo.ensureFixedCategories('t');
      final first = await repo.watchCategories('t').first;
      await repo.ensureFixedCategories('t');
      final second = await repo.watchCategories('t').first;
      expect(second, hasLength(2));
      expect(second.map((c) => c.id), first.map((c) => c.id));
    });

    test('con solo "durante" crea "preparazione" a position 0', () async {
      await repo.ensureFixedCategories('t');
      final prep = (await repo.watchCategories('t').first).firstWhere(
        (c) => c.kind == ChecklistCategoryKind.preparation,
      );
      // Tolgo "preparazione" (cancellazione morbida): resta solo "durante".
      await repo.deleteCategory(prep.id);
      expect((await repo.watchCategories('t').first).map((c) => c.kind), [
        ChecklistCategoryKind.during,
      ]);

      await repo.ensureFixedCategories('t');
      final cats = await repo.watchCategories('t').first;
      expect(cats.map((c) => c.kind), [
        ChecklistCategoryKind.preparation,
        ChecklistCategoryKind.during,
      ]);
      expect(cats.first.position, 0);
      expect(cats.first.id, isNot(prep.id));
    });

    test('le categorie di un altro viaggio non contano', () async {
      await repo.ensureFixedCategories('altro');
      await repo.ensureFixedCategories('t');
      expect(await repo.watchCategories('t').first, hasLength(2));
      expect(await repo.watchCategories('altro').first, hasLength(2));
    });
  });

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

  group('ordine e spostamenti', () {
    Future<String> cat(String name) =>
        repo.createCategory(tripId: 't', name: name);

    Future<String> add(String category, String title, {DateTime? due}) =>
        repo.createItem(
          tripId: 't',
          categoryId: category,
          title: title,
          dueDate: due,
        );

    Future<ChecklistSection> section(String categoryId) async {
      final view = buildChecklistView(
        categories: await repo.watchCategories('t').first,
        items: await repo.watchItems('t').first,
      );
      return view.sections.firstWhere((s) => s.category.id == categoryId);
    }

    Future<List<String>> titles(String categoryId) async =>
        (await section(categoryId)).active.map((i) => i.title).toList();

    Future<ChecklistCategory> category(String id) async =>
        (await repo.watchCategories('t').first).firstWhere((c) => c.id == id);

    test('la categoria nuova è per scadenza', () async {
      final a = await cat('A');
      expect((await category(a)).sortModeValue, ChecklistSortMode.due);
    });

    test('createItem mette la voce in fondo (position = max + 1)', () async {
      final a = await cat('A');
      await add(a, '1');
      await add(a, '2');
      await add(a, '3');
      final items = (await repo.watchItems('t').first)
        ..sort((x, y) => x.position.compareTo(y.position));
      expect(items.map((i) => i.title), ['1', '2', '3']);
      expect(items.map((i) => i.position), [0, 1, 2]);
    });

    test(
      'setSortMode(manual) conserva l\'ordine per scadenza visibile',
      () async {
        final a = await cat('A');
        await add(a, 'senza');
        await add(a, 'lontana', due: DateTime.utc(2027, 5, 1));
        await add(a, 'vicina', due: DateTime.utc(2027, 2, 1));
        expect(await titles(a), ['vicina', 'lontana', 'senza']);

        await repo.setSortMode(a, ChecklistSortMode.manual);
        expect((await category(a)).sortModeValue, ChecklistSortMode.manual);
        final items = (await repo.watchItems('t').first)
          ..sort((x, y) => x.position.compareTo(y.position));
        expect(items.map((i) => i.title), ['vicina', 'lontana', 'senza']);
        expect(items.map((i) => i.position), [0, 1, 2]);
        expect(await titles(a), ['vicina', 'lontana', 'senza']);
      },
    );

    test('setSortMode(due) ignora le posizioni', () async {
      final a = await cat('A');
      await add(a, 'senza');
      await add(a, 'vicina', due: DateTime.utc(2027, 2, 1));
      await repo.setSortMode(a, ChecklistSortMode.manual);
      final senza = (await repo.watchItems('t').first).firstWhere(
        (i) => i.title == 'senza',
      );
      await repo.moveItem(senza.id, toCategoryId: a, toIndex: 0);
      expect(await titles(a), ['senza', 'vicina']);

      await repo.setSortMode(a, ChecklistSortMode.due);
      expect((await category(a)).sortModeValue, ChecklistSortMode.due);
      expect(await titles(a), ['vicina', 'senza']);
    });

    test('setSortMode(manual) due volte mantiene l\'ordine manuale', () async {
      final a = await cat('A');
      final first = await add(a, '1', due: DateTime.utc(2027, 1, 1));
      await add(a, '2', due: DateTime.utc(2027, 2, 1));
      await add(a, '3', due: DateTime.utc(2027, 3, 1));
      await repo.setSortMode(a, ChecklistSortMode.manual);
      await repo.moveItem(first, toCategoryId: a, toIndex: 2);
      expect(await titles(a), ['2', '3', '1']);
      await repo.setSortMode(a, ChecklistSortMode.manual);
      expect(await titles(a), ['2', '3', '1']);
    });

    test('togliendo la spunta la voce va in fondo alle attive', () async {
      final a = await cat('A');
      final first = await add(a, '1');
      await add(a, '2');
      await add(a, '3');
      await repo.setSortMode(a, ChecklistSortMode.manual);
      await repo.setDone(first, true);
      await repo.setDone(first, false);
      expect(await titles(a), ['2', '3', '1']);
    });

    test('moveItem nella stessa categoria manuale, da 0 a 2', () async {
      final a = await cat('A');
      final first = await add(a, '1');
      await add(a, '2');
      await add(a, '3');
      await repo.setSortMode(a, ChecklistSortMode.manual);
      await repo.moveItem(first, toCategoryId: a, toIndex: 2);
      expect(await titles(a), ['2', '3', '1']);
    });

    test(
      'moveItem verso un\'altra categoria manuale inserisce a toIndex',
      () async {
        final a = await cat('A');
        final b = await cat('B');
        final moved = await add(a, 'x');
        await add(b, 'b1');
        await add(b, 'b2');
        await repo.setSortMode(b, ChecklistSortMode.manual);
        await repo.moveItem(moved, toCategoryId: b, toIndex: 1);
        expect(await titles(b), ['b1', 'x', 'b2']);
        expect(await titles(a), isEmpty);
      },
    );

    test('toIndex conta solo le voci attive', () async {
      final a = await cat('A');
      final b = await cat('B');
      final moved = await add(a, 'x');
      final done = await add(b, 'fatta');
      await add(b, 'b1');
      await add(b, 'b2');
      await repo.setDone(done, true);
      await repo.setSortMode(b, ChecklistSortMode.manual);
      await repo.moveItem(moved, toCategoryId: b, toIndex: 1);
      expect(await titles(b), ['b1', 'x', 'b2']);
    });

    test(
      'moveItem verso una categoria per scadenza: va al posto suo',
      () async {
        final a = await cat('A');
        final b = await cat('B');
        final moved = await add(a, 'x', due: DateTime.utc(2027, 3, 1));
        await add(b, 'presto', due: DateTime.utc(2027, 2, 1));
        await add(b, 'tardi', due: DateTime.utc(2027, 4, 1));
        await add(b, 'senza');
        await repo.moveItem(moved, toCategoryId: b, toIndex: 0);
        expect(await titles(b), ['presto', 'x', 'tardi', 'senza']);
      },
    );

    test('moveItem verso una categoria vuota', () async {
      final a = await cat('A');
      final b = await cat('B');
      final moved = await add(a, 'x');
      await repo.setSortMode(b, ChecklistSortMode.manual);
      await repo.moveItem(moved, toCategoryId: b, toIndex: 0);
      expect(await titles(b), ['x']);
    });

    test('moveItem aggiorna updatedAt della voce spostata', () async {
      final a = await cat('A');
      final moved = await add(a, 'x');
      final before = (await repo.watchItems('t').first).single;
      await Future<void>.delayed(const Duration(milliseconds: 5));
      await repo.moveItem(moved, toCategoryId: a, toIndex: 0);
      final after = (await repo.watchItems('t').first).single;
      expect(after.updatedAt.isAfter(before.updatedAt), isTrue);
    });

    test('updateItem con cambio di categoria: in fondo alla nuova', () async {
      final a = await cat('A');
      final b = await cat('B');
      final moved = await add(a, 'x');
      await add(b, 'b1');
      await repo.setSortMode(b, ChecklistSortMode.manual);
      await repo.updateItem(moved, categoryId: b, title: 'x', dueDate: null);
      expect(await titles(b), ['b1', 'x']);
    });

    test(
      'restoreItem riporta la voce con la stessa categoria e posizione',
      () async {
        final a = await cat('A');
        await add(a, '1');
        final second = await add(a, '2');
        final before = (await repo.watchItems('t').first).firstWhere(
          (i) => i.id == second,
        );
        await repo.deleteItem(second);
        expect(await repo.watchItems('t').first, hasLength(1));
        await Future<void>.delayed(const Duration(milliseconds: 5));
        await repo.restoreItem(second);
        final after = (await repo.watchItems('t').first).firstWhere(
          (i) => i.id == second,
        );
        expect(after.deletedAt, isNull);
        expect(after.categoryId, a);
        expect(after.position, before.position);
        expect(after.updatedAt.isAfter(before.updatedAt), isTrue);
      },
    );

    test('reopenItem toglie la spunta e lascia la posizione', () async {
      final a = await cat('A');
      final first = await add(a, 'A');
      await add(a, 'B');
      await add(a, 'C');
      await repo.setSortMode(a, ChecklistSortMode.manual);
      await repo.setDone(first, true);
      await repo.reopenItem(first);
      final item = (await repo.watchItems('t').first).firstWhere(
        (i) => i.id == first,
      );
      expect(item.done, isFalse);
      expect(item.completedAt, isNull);
      expect(await titles(a), ['A', 'B', 'C']);
    });

    test('restoreItem non fa nulla se la categoria è cancellata', () async {
      final a = await cat('A');
      final item = await add(a, '1');
      await repo.deleteItem(item);
      await repo.deleteCategory(a);
      await repo.restoreItem(item);
      expect(await repo.watchItems('t').first, isEmpty);
    });
  });
}
