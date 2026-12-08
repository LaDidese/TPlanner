import 'package:material_ui/material_ui.dart';

import 'package:tplanner/app/router.dart';
import 'package:tplanner/app/theme.dart';
import 'package:tplanner/l10n/app_localizations.dart';

/// Il widget radice dell'app: tema, lingue e router.
class TPlannerApp extends StatelessWidget {
  const TPlannerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      debugShowCheckedModeBanner: false,

      // Tema chiaro e scuro: segue l'impostazione del telefono.
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ThemeMode.system,

      // Lingue: i nostri testi (AppLocalizations) più quelli dei widget
      // di sistema (pulsanti "Annulla", calendario, ecc.).
      // `...` "srotola" una lista dentro un'altra.
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: AppLocalizations.supportedLocales,

      routerConfig: appRouter,
    );
  }
}
