import 'package:material_ui/material_ui.dart';

import 'package:tplanner/core/widgets/page_title.dart';
import 'package:tplanner/core/widgets/placeholder_view.dart';
import 'package:tplanner/l10n/app_localizations.dart';

/// Spese del viaggio (segnaposto, verrà realizzata nei prossimi passi).
class ExpensesScreen extends StatelessWidget {
  const ExpensesScreen({super.key, required this.tripId});

  final String tripId;

  @override
  Widget build(BuildContext context) {
    final title = AppLocalizations.of(context).tabExpenses;
    // Titolo grande di pagina principale; il segnaposto sta nel resto,
    // senza ripetere il nome.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageTitle(title),
        const Expanded(child: PlaceholderView(icon: Icons.payments_outlined)),
      ],
    );
  }
}
