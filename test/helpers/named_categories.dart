import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/features/checklist/data/checklist_repository.dart';

/// Sostituisce le categorie del viaggio [tripId] (le due fisse create con il
/// viaggio) con categorie libere chiamate [names], in quest'ordine.
///
/// Ponte temporaneo per i test della Checklist e di Oggi scritti con le
/// categorie libere: sparirà quando le schermate useranno solo le due
/// categorie fisse.
Future<void> useNamedCategories(
  AppDatabase db,
  String tripId,
  List<String> names,
) async {
  final repo = ChecklistRepository(db);
  for (final category in await repo.watchCategories(tripId).first) {
    await repo.deleteCategory(category.id);
  }
  for (final name in names) {
    await repo.createCategory(tripId: tripId, name: name);
  }
}
