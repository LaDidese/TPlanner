import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/features/checklist/data/checklist_repository.dart';
import 'package:tplanner/features/checklist/data/checklist_tables.dart';

/// L'ID della categoria fissa [kind] del viaggio [tripId] (creata se manca).
Future<String> fixedCategoryId(
  AppDatabase db,
  String tripId, [
  ChecklistCategoryKind kind = ChecklistCategoryKind.preparation,
]) async {
  final repo = ChecklistRepository(db);
  await repo.ensureFixedCategories(tripId);
  final categories = await repo.watchCategories(tripId).first;
  return categories.firstWhere((c) => c.kind == kind).id;
}
