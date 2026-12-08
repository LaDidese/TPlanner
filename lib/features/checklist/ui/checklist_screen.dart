import 'package:material_ui/material_ui.dart';

import 'package:tplanner/core/widgets/placeholder_view.dart';
import 'package:tplanner/l10n/app_localizations.dart';

/// Checklist del viaggio (segnaposto, verrà realizzata nei prossimi passi).
class ChecklistScreen extends StatelessWidget {
  const ChecklistScreen({super.key, required this.tripId});

  final String tripId;

  @override
  Widget build(BuildContext context) {
    return PlaceholderView(
      icon: Icons.checklist_outlined,
      title: AppLocalizations.of(context).tabChecklist,
    );
  }
}
