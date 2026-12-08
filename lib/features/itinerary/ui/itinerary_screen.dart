import 'package:material_ui/material_ui.dart';

import 'package:tplanner/core/widgets/placeholder_view.dart';
import 'package:tplanner/l10n/app_localizations.dart';

/// Itinerario: tappe e giorni (segnaposto, verrà realizzata nei prossimi passi).
class ItineraryScreen extends StatelessWidget {
  const ItineraryScreen({super.key, required this.tripId});

  final String tripId;

  @override
  Widget build(BuildContext context) {
    return PlaceholderView(
      icon: Icons.map_outlined,
      title: AppLocalizations.of(context).tabItinerary,
    );
  }
}
