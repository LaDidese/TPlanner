import 'package:material_ui/material_ui.dart';

import 'package:tplanner/l10n/app_localizations.dart';

/// Monta [child] in una MaterialApp minima, in italiano, come nell'app vera.
/// Serve ai test che provano un singolo widget o una singola schermata.
Widget localizedApp(Widget child) {
  return MaterialApp(
    locale: const Locale('it'),
    localizationsDelegates: const [
      AppLocalizations.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    home: child,
  );
}
