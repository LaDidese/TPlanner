import 'package:material_ui/material_ui.dart';

import 'package:tplanner/core/widgets/placeholder_view.dart';
import 'package:tplanner/l10n/app_localizations.dart';

/// Schermata "Oggi" del viaggio (segnaposto, verrà realizzata nei prossimi passi).
class TodayScreen extends StatelessWidget {
  const TodayScreen({super.key, required this.tripId});

  final String tripId;

  @override
  Widget build(BuildContext context) {
    return PlaceholderView(
      icon: Icons.wb_sunny_outlined,
      title: AppLocalizations.of(context).tabToday,
    );
  }
}
