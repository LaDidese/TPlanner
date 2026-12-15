import 'package:material_ui/material_ui.dart';

import 'package:tplanner/l10n/app_localizations.dart';

/// Schermata segnaposto per le funzioni non ancora realizzate.
///
/// [title] è facoltativo: sotto un `PageTitle` con lo stesso nome si lascia
/// vuoto, così il nome non compare due volte.
class PlaceholderView extends StatelessWidget {
  const PlaceholderView({super.key, required this.icon, this.title});

  final IconData icon;
  final String? title;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 64, color: theme.colorScheme.primary),
            const SizedBox(height: 16),
            if (title case final title?) ...[
              Text(title, style: theme.textTheme.headlineSmall),
              const SizedBox(height: 8),
            ],
            Text(
              AppLocalizations.of(context).comingSoon,
              style: theme.textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
