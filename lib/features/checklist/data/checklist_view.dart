import '../../../core/database/app_database.dart';
import '../../../core/utils/dates.dart';
import 'checklist_tables.dart';

/// Lettura tipizzata del modo di ordinare di una categoria.
extension ChecklistCategorySortMode on ChecklistCategory {
  ChecklistSortMode get sortModeValue =>
      sortMode == 'manual' ? ChecklistSortMode.manual : ChecklistSortMode.due;
}

/// Una categoria con le sue voci già ordinate.
class ChecklistSection {
  const ChecklistSection({
    required this.category,
    required this.active,
    required this.completed,
  });

  final ChecklistCategory category;

  /// Voci da fare, nell'ordine del modo scelto per la categoria.
  final List<ChecklistItem> active;

  /// Voci fatte, l'ultima spuntata in alto.
  final List<ChecklistItem> completed;

  int get doneCount => completed.length;

  int get totalCount => active.length + completed.length;
}

/// Tutto quello che la pagina Checklist deve mostrare.
class ChecklistView {
  const ChecklistView({required this.sections});

  final List<ChecklistSection> sections;

  int get doneCount => sections.fold(0, (sum, s) => sum + s.doneCount);

  int get totalCount => sections.fold(0, (sum, s) => sum + s.totalCount);
}

/// Raggruppa le voci per categoria.
///
/// Le sezioni seguono l'ordine delle [categories] (anche se vuote); le
/// voci di categorie sconosciute sono ignorate. Dentro una sezione le voci
/// non fatte (`active`) seguono il modo della categoria: per scadenza
/// (crescente, poi senza scadenza) o per `position`; a parità decidono
/// creazione e ID. Le fatte (`completed`) vanno per `completedAt`
/// decrescente.
ChecklistView buildChecklistView({
  required List<ChecklistCategory> categories,
  required List<ChecklistItem> items,
}) {
  int tieBreak(ChecklistItem a, ChecklistItem b) {
    final byCreated = a.createdAt.compareTo(b.createdAt);
    return byCreated != 0 ? byCreated : a.id.compareTo(b.id);
  }

  int byDue(ChecklistItem a, ChecklistItem b) {
    final da = a.dueDate, db = b.dueDate;
    if (da != null && db != null) {
      final c = da.compareTo(db);
      if (c != 0) return c;
    } else if (da != null || db != null) {
      return da != null ? -1 : 1;
    }
    return tieBreak(a, b);
  }

  int byPosition(ChecklistItem a, ChecklistItem b) {
    final c = a.position.compareTo(b.position);
    return c != 0 ? c : tieBreak(a, b);
  }

  int byCompleted(ChecklistItem a, ChecklistItem b) {
    final ca = a.completedAt, cb = b.completedAt;
    if (ca != null && cb != null) {
      final c = cb.compareTo(ca);
      if (c != 0) return c;
    } else if (ca != null || cb != null) {
      return ca != null ? -1 : 1;
    }
    final byCreated = a.createdAt.compareTo(b.createdAt);
    return byCreated != 0 ? byCreated : a.id.compareTo(b.id);
  }

  return ChecklistView(
    sections: [
      for (final category in categories)
        () {
          final own = items.where((i) => i.categoryId == category.id);
          return ChecklistSection(
            category: category,
            active: own.where((i) => !i.done).toList()
              ..sort(
                category.sortModeValue == ChecklistSortMode.manual
                    ? byPosition
                    : byDue,
              ),
            completed: own.where((i) => i.done).toList()..sort(byCompleted),
          );
        }(),
    ],
  );
}

/// Una voce è in ritardo se non è fatta e la scadenza è prima di oggi
/// (il giorno di [nowLocal], come mezzanotte UTC).
bool isOverdue(ChecklistItem item, DateTime nowLocal) {
  final due = item.dueDate;
  return !item.done && due != null && due.isBefore(calendarDateUtc(nowLocal));
}
