import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../../../core/utils/dates.dart';
import 'checklist_tables.dart';
import 'checklist_view.dart';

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

  /// Crea, in una transazione, le categorie fisse del viaggio che mancano
  /// (fra quelle non cancellate): `name` = nome di [ChecklistCategoryKind],
  /// `position` 0 per la preparazione e 1 per "durante", ordine per
  /// scadenza. Chiamarla di nuovo non crea doppioni.
  Future<void> ensureFixedCategories(String tripId) async {
    await _db.transaction(() async {
      final existing = await (_db.select(
        _db.checklistCategories,
      )..where((c) => c.tripId.equals(tripId) & c.deletedAt.isNull())).get();
      final present = {for (final c in existing) c.kind};
      for (final kind in ChecklistCategoryKind.values) {
        if (present.contains(kind)) continue;
        await _db
            .into(_db.checklistCategories)
            .insert(
              ChecklistCategoriesCompanion.insert(
                tripId: tripId,
                name: kind.name,
                kind: Value(kind),
                position: kind.index,
              ),
            );
      }
    });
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
            position: Value(await _nextPosition(categoryId)),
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
    await _db.transaction(() async {
      final current = await (_db.select(
        _db.checklistItems,
      )..where((i) => i.id.equals(id))).getSingleOrNull();
      // Cambiando categoria la voce va in fondo alla nuova.
      final moved = current != null && current.categoryId != categoryId;
      await (_db.update(
        _db.checklistItems,
      )..where((i) => i.id.equals(id))).write(
        ChecklistItemsCompanion(
          categoryId: Value(categoryId),
          title: Value(title.trim()),
          dueDate: Value(dueDate == null ? null : calendarDateUtc(dueDate)),
          position: moved
              ? Value(await _nextPosition(categoryId))
              : const Value.absent(),
          updatedAt: Value(nowUtc()),
        ),
      );
    });
  }

  /// Spunta o toglie la spunta; `completedAt` segue `done`. Togliendo la
  /// spunta la voce va in fondo alla categoria.
  Future<void> setDone(String id, bool done) async {
    final now = nowUtc();
    await _db.transaction(() async {
      final item = await (_db.select(
        _db.checklistItems,
      )..where((i) => i.id.equals(id))).getSingleOrNull();
      // Togliendo la spunta la voce torna in fondo alle attive.
      final backToActive = !done && item != null && item.done;
      await (_db.update(
        _db.checklistItems,
      )..where((i) => i.id.equals(id))).write(
        ChecklistItemsCompanion(
          done: Value(done),
          completedAt: Value(done ? now : null),
          position: backToActive
              ? Value(await _nextPosition(item.categoryId))
              : const Value.absent(),
          updatedAt: Value(now),
        ),
      );
    });
  }

  /// Toglie la spunta lasciando la voce dov'era (serve ad Annulla dopo una
  /// spunta): a differenza di [setDone] non la manda in fondo.
  Future<void> reopenItem(String id) async {
    await (_db.update(_db.checklistItems)..where((i) => i.id.equals(id))).write(
      ChecklistItemsCompanion(
        done: const Value(false),
        completedAt: const Value(null),
        updatedAt: Value(nowUtc()),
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

  /// Cambia il modo di ordinare una categoria. Passando a `manual` scrive
  /// le posizioni delle voci attive nell'ordine che si vedeva per scadenza,
  /// così la lista non cambia sotto gli occhi.
  Future<void> setSortMode(String categoryId, ChecklistSortMode mode) async {
    final now = nowUtc();
    await _db.transaction(() async {
      final category = await (_db.select(
        _db.checklistCategories,
      )..where((c) => c.id.equals(categoryId))).getSingle();
      // Stesso modo di prima: niente da fare (e l'ordine manuale resta).
      if (category.sortModeValue == mode) return;
      if (mode == ChecklistSortMode.manual) {
        final items = await _activeItems(categoryId);
        // Ordino come la vista in modalità `due`.
        final visible = buildChecklistView(
          categories: [category.copyWith(sortMode: 'due')],
          items: items,
        ).sections.single.active;
        await _writePositions(visible, now);
      }
      await (_db.update(
        _db.checklistCategories,
      )..where((c) => c.id.equals(categoryId))).write(
        ChecklistCategoriesCompanion(
          sortMode: Value(mode.name),
          updatedAt: Value(now),
        ),
      );
    });
  }

  /// Sposta una voce in [toCategoryId]. [toIndex] è l'indice tra le voci
  /// attive della destinazione come si vedono. Se la destinazione è
  /// manuale le posizioni vengono riscritte con la voce a [toIndex]; se è
  /// per scadenza cambia solo la categoria e la voce va in fondo.
  Future<void> moveItem(
    String itemId, {
    required String toCategoryId,
    required int toIndex,
  }) async {
    final now = nowUtc();
    await _db.transaction(() async {
      final item = await (_db.select(
        _db.checklistItems,
      )..where((i) => i.id.equals(itemId))).getSingle();
      final target = await (_db.select(
        _db.checklistCategories,
      )..where((c) => c.id.equals(toCategoryId))).getSingle();

      if (target.sortModeValue == ChecklistSortMode.due) {
        await (_db.update(
          _db.checklistItems,
        )..where((i) => i.id.equals(itemId))).write(
          ChecklistItemsCompanion(
            categoryId: Value(toCategoryId),
            position: Value(await _nextPosition(toCategoryId)),
            updatedAt: Value(now),
          ),
        );
        return;
      }

      final others = (await _activeItems(toCategoryId))
          .where((i) => i.id != itemId)
          .toList();
      final visible = buildChecklistView(
        categories: [target],
        items: others,
      ).sections.single.active;
      final index = toIndex.clamp(0, visible.length);
      final ordered = [...visible]..insert(index, item);
      // La voce spostata cambia categoria insieme alla posizione.
      await (_db.update(
        _db.checklistItems,
      )..where((i) => i.id.equals(itemId))).write(
        ChecklistItemsCompanion(
          categoryId: Value(toCategoryId),
          updatedAt: Value(now),
        ),
      );
      await _writePositions(ordered, now);
    });
  }

  /// Rimette una voce cancellata, con la sua categoria e posizione. Se
  /// intanto è stata cancellata la sua categoria non fa nulla: la voce
  /// resterebbe senza categoria.
  Future<void> restoreItem(String id) async {
    await _db.transaction(() async {
      final item = await (_db.select(
        _db.checklistItems,
      )..where((i) => i.id.equals(id))).getSingleOrNull();
      if (item == null) return;
      final category = await (_db.select(
        _db.checklistCategories,
      )..where((c) => c.id.equals(item.categoryId))).getSingleOrNull();
      if (category == null || category.deletedAt != null) return;
      await (_db.update(
        _db.checklistItems,
      )..where((i) => i.id.equals(id))).write(
        ChecklistItemsCompanion(
          deletedAt: const Value(null),
          updatedAt: Value(nowUtc()),
        ),
      );
    });
  }

  /// Voci non cancellate e non fatte di una categoria.
  Future<List<ChecklistItem>> _activeItems(String categoryId) {
    return (_db.select(_db.checklistItems)..where(
          (i) =>
              i.categoryId.equals(categoryId) &
              i.deletedAt.isNull() &
              i.done.equals(false),
        ))
        .get();
  }

  /// Scrive `position` = indice per ogni voce, toccando solo quelle che
  /// cambiano.
  Future<void> _writePositions(
    List<ChecklistItem> ordered,
    DateTime now,
  ) async {
    for (final (i, item) in ordered.indexed) {
      if (item.position == i) continue;
      await (_db.update(
        _db.checklistItems,
      )..where((r) => r.id.equals(item.id))).write(
        ChecklistItemsCompanion(position: Value(i), updatedAt: Value(now)),
      );
    }
  }

  /// Posizione in fondo alla categoria (massimo tra le voci non cancellate
  /// + 1, 0 se vuota).
  Future<int> _nextPosition(String categoryId) async {
    final maxPosition = _db.checklistItems.position.max();
    final result =
        await (_db.selectOnly(_db.checklistItems)
              ..addColumns([maxPosition])
              ..where(
                _db.checklistItems.categoryId.equals(categoryId) &
                    _db.checklistItems.deletedAt.isNull(),
              ))
            .map((row) => row.read(maxPosition))
            .getSingle();
    return (result ?? -1) + 1;
  }
}
