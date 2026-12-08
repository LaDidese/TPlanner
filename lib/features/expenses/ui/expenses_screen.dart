import 'package:material_ui/material_ui.dart';

import 'package:tplanner/core/widgets/placeholder_view.dart';
import 'package:tplanner/l10n/app_localizations.dart';

/// Spese del viaggio (segnaposto, verrà realizzata nei prossimi passi).
class ExpensesScreen extends StatelessWidget {
  const ExpensesScreen({super.key, required this.tripId});

  final String tripId;

  @override
  Widget build(BuildContext context) {
    return PlaceholderView(
      icon: Icons.payments_outlined,
      title: AppLocalizations.of(context).tabExpenses,
    );
  }
}
