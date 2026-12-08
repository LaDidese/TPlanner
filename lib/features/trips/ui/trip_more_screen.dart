import 'package:material_ui/material_ui.dart';

import 'package:tplanner/l10n/app_localizations.dart';

/// Scheda "Altro": documenti, proposte e impostazioni del viaggio.
/// Per ora le voci sono disattivate: arriveranno nei prossimi passi.
class TripMoreScreen extends StatelessWidget {
  const TripMoreScreen({super.key, required this.tripId});

  final String tripId;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListView(
      children: [
        _comingSoonTile(l10n, Icons.description_outlined, l10n.moreDocuments),
        _comingSoonTile(l10n, Icons.how_to_vote_outlined, l10n.moreProposals),
        _comingSoonTile(l10n, Icons.settings_outlined, l10n.moreTripSettings),
      ],
    );
  }

  Widget _comingSoonTile(AppLocalizations l10n, IconData icon, String title) {
    return ListTile(
      leading: Icon(icon),
      title: Text(title),
      subtitle: Text(l10n.comingSoon),
      enabled: false,
    );
  }
}
