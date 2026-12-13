import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/features/checklist/data/checklist_tables.dart';
import 'package:tplanner/l10n/app_localizations.dart';

/// Il nome da mostrare per [category]: viene dalle traduzioni in base al
/// tipo (`kind`), non dalla colonna `name` del database.
String checklistCategoryLabel(
  AppLocalizations l10n,
  ChecklistCategory category,
) => switch (category.kind) {
  ChecklistCategoryKind.preparation => l10n.checklistCategoryPreparation,
  ChecklistCategoryKind.during => l10n.checklistCategoryDuring,
};
