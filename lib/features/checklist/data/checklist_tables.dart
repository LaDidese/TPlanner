import 'package:drift/drift.dart';

import '../../../core/database/sync_columns.dart';

/// Come si ordinano le voci attive di una categoria.
enum ChecklistSortMode {
  /// Per scadenza (poi senza scadenza).
  due,

  /// Nell'ordine scelto a mano (`ChecklistItems.position`).
  manual,
}

/// Categoria della checklist di un viaggio (es. "Documenti").
///
/// Drift genera da questa definizione la classe `ChecklistCategory`.
@DataClassName('ChecklistCategory')
class ChecklistCategories extends Table with SyncColumns {
  /// Viaggio a cui appartiene la categoria (`Trips.id`).
  TextColumn get tripId => text()();

  TextColumn get name => text().withLength(min: 1, max: 100)();

  /// Ordine di visualizzazione, da 0 in su.
  IntColumn get position => integer()();

  /// Modo di ordinare le voci: `'due'` o `'manual'` (vedi
  /// [ChecklistSortMode]). Si legge con `sortModeValue`.
  TextColumn get sortMode => text().withDefault(const Constant('due'))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Voce della checklist (una cosa da fare o da portare).
@DataClassName('ChecklistItem')
class ChecklistItems extends Table with SyncColumns {
  TextColumn get tripId => text()();

  /// Categoria della voce (`ChecklistCategories.id`).
  TextColumn get categoryId => text()();

  TextColumn get title => text().withLength(min: 1, max: 200)();

  /// Scadenza facoltativa, come mezzanotte UTC (vedi `calendarDateUtc`).
  DateTimeColumn get dueDate => dateTime().nullable()();

  /// Membro incaricato (`Member.id`), se c'è.
  TextColumn get assigneeId => text().nullable()();

  BoolColumn get done => boolean().withDefault(const Constant(false))();

  /// Quando è stata spuntata (UTC), se è fatta.
  DateTimeColumn get completedAt => dateTime().nullable()();

  /// Posizione nell'ordine manuale della categoria, da 0 in su.
  IntColumn get position => integer().withDefault(const Constant(0))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
