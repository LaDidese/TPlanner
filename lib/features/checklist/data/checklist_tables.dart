import 'package:drift/drift.dart';

import '../../../core/database/sync_columns.dart';

/// Come si ordinano le voci attive di una categoria.
enum ChecklistSortMode {
  /// Per scadenza (poi senza scadenza).
  due,

  /// Nell'ordine scelto a mano (`ChecklistItems.position`).
  manual,
}

/// Le due categorie fisse di ogni viaggio, in quest'ordine.
enum ChecklistCategoryKind {
  /// "Preparazione viaggio": cose da fare prima di partire.
  preparation,

  /// "Durante il viaggio".
  during,
}

/// Categoria della checklist di un viaggio: ogni viaggio ne ha due, fisse
/// (vedi [ChecklistCategoryKind]).
///
/// Drift genera da questa definizione la classe `ChecklistCategory`.
@DataClassName('ChecklistCategory')
class ChecklistCategories extends Table with SyncColumns {
  /// Viaggio a cui appartiene la categoria (`Trips.id`).
  TextColumn get tripId => text()();

  /// Resta per compatibilità e contiene il nome di [kind]: il nome mostrato
  /// viene dalle traduzioni in base a [kind].
  TextColumn get name => text().withLength(min: 1, max: 100)();

  /// Quale delle due categorie fisse è (`'preparation'` o `'during'`).
  /// Il default serve solo ad aggiungere la colonna alle righe esistenti
  /// nella migrazione alla versione 7, che poi scrive i valori giusti.
  TextColumn get kind => textEnum<ChecklistCategoryKind>().withDefault(
    const Constant('preparation'),
  )();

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
