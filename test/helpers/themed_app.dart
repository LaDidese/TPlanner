import 'package:material_ui/material_ui.dart';

import 'package:tplanner/app/theme.dart';
import 'package:tplanner/l10n/app_localizations.dart';

/// Monta [child] dentro uno Scaffold con il tema vero dell'app (chiaro o
/// scuro) e i testi in italiano. Serve ai test dei widget comuni.
Widget themedApp(Widget child, {Brightness brightness = Brightness.light}) {
  return MaterialApp(
    locale: const Locale('it'),
    localizationsDelegates: const [
      AppLocalizations.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    theme: brightness == Brightness.light ? AppTheme.light : AppTheme.dark,
    home: Scaffold(body: child),
  );
}
