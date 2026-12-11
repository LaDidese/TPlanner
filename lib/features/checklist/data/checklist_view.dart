import '../../../core/database/app_database.dart';
import '../../../core/utils/dates.dart';

/// Una categoria con le sue voci già ordinate.
class ChecklistSection {
  const ChecklistSection({required this.category, required this.items});

  final ChecklistCategory category;
  final List<ChecklistItem> items;

  int get doneCount => items.where((i) => i.done).length;
}

/// Tutto quello che la pagina Checklist deve mostrare.
class ChecklistView {
  const ChecklistView({required this.sections});

  final List<ChecklistSection> sections;

  int get doneCount => sections.fold(0, (sum, s) => sum + s.doneCount);

  int get totalCount => sections.fold(0, (sum, s) => sum + s.items.length);
}

/// Raggruppa le voci per categoria.
///
/// Le sezioni seguono l'ordine delle [categories] (anche se vuote); le
/// voci di categorie sconosciute sono ignorate. Dentro una sezione: prima
/// le non fatte con scadenza (scadenza crescente, poi creazione), poi le
/// non fatte senza scadenza, infine le fatte (per creazione).
ChecklistView buildChecklistView({
  required List<ChecklistCategory> categories,
  required List<ChecklistItem> items,
}) {
  int byCreated(ChecklistItem a, ChecklistItem b) =>
      a.createdAt.compareTo(b.createdAt);

  // 0 = non fatta con scadenza, 1 = non fatta senza scadenza, 2 = fatta.
  int group(ChecklistItem i) => i.done ? 2 : (i.dueDate != null ? 0 : 1);

  int compare(ChecklistItem a, ChecklistItem b) {
    final ga = group(a), gb = group(b);
    if (ga != gb) return ga.compareTo(gb);
    if (ga == 0) {
      final byDue = a.dueDate!.compareTo(b.dueDate!);
      if (byDue != 0) return byDue;
    }
    return byCreated(a, b);
  }

  return ChecklistView(
    sections: [
      for (final category in categories)
        ChecklistSection(
          category: category,
          items: items.where((i) => i.categoryId == category.id).toList()
            ..sort(compare),
        ),
    ],
  );
}

/// Una voce è in ritardo se non è fatta e la scadenza è prima di oggi
/// (il giorno di [nowLocal], come mezzanotte UTC).
bool isOverdue(ChecklistItem item, DateTime nowLocal) {
  final due = item.dueDate;
  return !item.done && due != null && due.isBefore(calendarDateUtc(nowLocal));
}
