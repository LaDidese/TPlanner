import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../../../core/utils/dates.dart';

/// Unico punto di accesso a categorie e voci della checklist.
class ChecklistRepository {
  ChecklistRepository(this._db);

  final AppDatabase _db;

  // ------------------------------------------------------------ categorie

  /// Categorie non cancellate di un viaggio, per posizione.
  Stream<List<ChecklistCategory>> watchCategories(String tripId) {
    final query = _db.select(_db.checklistCategories)
      ..where((c) => c.tripId.equals(tripId) & c.deletedAt.isNull())
      ..orderBy([
        (c) => OrderingTerm.asc(c.position),
        (c) => OrderingTerm.asc(c.createdAt),
      ]);
    return query.watch();
  }

  /// Crea una categoria in fondo all'elenco e restituisce il suo ID.
  Future<String> createCategory({
    required String tripId,
    required String name,
  }) async {
    final maxPosition = _db.checklistCategories.position.max();
    final result =
        await (_db.selectOnly(_db.checklistCategories)
              ..addColumns([maxPosition])
              ..where(
                _db.checklistCategories.tripId.equals(tripId) &
                    _db.checklistCategories.deletedAt.isNull(),
              ))
            .map((row) => row.read(maxPosition))
            .getSingle();
    final row = await _db
        .into(_db.checklistCategories)
        .insertReturning(
          ChecklistCategoriesCompanion.insert(
            tripId: tripId,
            name: name.trim(),
            position: (result ?? -1) + 1,
          ),
        );
    return row.id;
  }

  Future<void> renameCategory(String id, String name) async {
    await (_db.update(
      _db.checklistCategories,
    )..where((c) => c.id.equals(id))).write(
      ChecklistCategoriesCompanion(
        name: Value(name.trim()),
        updatedAt: Value(nowUtc()),
      ),
    );
  }

  /// Cancellazione morbida della categoria e delle sue voci, nello stesso
  /// istante e in un'unica transazione.
  Future<void> deleteCategory(String id) async {
    final now = nowUtc();
    await _db.transaction(() async {
      await (_db.update(
        _db.checklistItems,
      )..where((i) => i.categoryId.equals(id) & i.deletedAt.isNull())).write(
        ChecklistItemsCompanion(deletedAt: Value(now), updatedAt: Value(now)),
      );
      await (_db.update(
        _db.checklistCategories,
      )..where((c) => c.id.equals(id))).write(
        ChecklistCategoriesCompanion(
          deletedAt: Value(now),
          updatedAt: Value(now),
        ),
      );
    });
  }

  /// Riscrive la posizione di ogni categoria: la posizione è l'indice.
  Future<void> reorderCategories(List<String> orderedIds) async {
    final now = nowUtc();
    await _db.transaction(() async {
      for (var i = 0; i < orderedIds.length; i++) {
        await (_db.update(
          _db.checklistCategories,
        )..where((c) => c.id.equals(orderedIds[i]))).write(
          ChecklistCategoriesCompanion(
            position: Value(i),
            updatedAt: Value(now),
          ),
        );
      }
    });
  }

  // ----------------------------------------------------------------- voci

  /// Voci non cancellate di un viaggio (l'ordine lo decide
  /// `buildChecklistView`).
  Stream<List<ChecklistItem>> watchItems(String tripId) {
    final query = _db.select(_db.checklistItems)
      ..where((i) => i.tripId.equals(tripId) & i.deletedAt.isNull());
    return query.watch();
  }

  /// Una voce (o null se non esiste o è cancellata).
  Stream<ChecklistItem?> watchItem(String itemId) {
    final query = _db.select(_db.checklistItems)
      ..where((i) => i.id.equals(itemId) & i.deletedAt.isNull());
    return query.watchSingleOrNull();
  }

  /// Crea una voce e restituisce il suo ID.
  Future<String> createItem({
    required String tripId,
    required String categoryId,
    required String title,
    DateTime? dueDate,
  }) async {
    final row = await _db
        .into(_db.checklistItems)
        .insertReturning(
          ChecklistItemsCompanion.insert(
            tripId: tripId,
            categoryId: categoryId,
            title: title.trim(),
            dueDate: Value(dueDate == null ? null : calendarDateUtc(dueDate)),
          ),
        );
    return row.id;
  }

  /// Modifica una voce. [dueDate] si scrive sempre, anche quando è null.
  /// Non tocca `done` né `completedAt`.
  Future<void> updateItem(
    String id, {
    required String categoryId,
    required String title,
    required DateTime? dueDate,
  }) async {
    await (_db.update(_db.checklistItems)..where((i) => i.id.equals(id))).write(
      ChecklistItemsCompanion(
        categoryId: Value(categoryId),
        title: Value(title.trim()),
        dueDate: Value(dueDate == null ? null : calendarDateUtc(dueDate)),
        updatedAt: Value(nowUtc()),
      ),
    );
  }

  /// Spunta o toglie la spunta; `completedAt` segue `done`.
  Future<void> setDone(String id, bool done) async {
    final now = nowUtc();
    await (_db.update(_db.checklistItems)..where((i) => i.id.equals(id))).write(
      ChecklistItemsCompanion(
        done: Value(done),
        completedAt: Value(done ? now : null),
        updatedAt: Value(now),
      ),
    );
  }

  /// Cancellazione morbida di una voce.
  Future<void> deleteItem(String id) async {
    final now = nowUtc();
    await (_db.update(_db.checklistItems)..where((i) => i.id.equals(id))).write(
      ChecklistItemsCompanion(deletedAt: Value(now), updatedAt: Value(now)),
    );
  }
}
