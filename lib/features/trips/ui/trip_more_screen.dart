import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/app/theme.dart';
import 'package:tplanner/core/widgets/list_block.dart';
import 'package:tplanner/core/widgets/page_title.dart';
import 'package:tplanner/l10n/app_localizations.dart';

/// Scheda "Altro": documenti, proposte e impostazioni del viaggio.
/// Proposte e impostazioni arriveranno nei prossimi passi.
class TripMoreScreen extends StatelessWidget {
  const TripMoreScreen({super.key, required this.tripId});

  final String tripId;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListView(
      padding: const EdgeInsets.only(bottom: AppSpacing.fabClearance),
      children: [
        // Titolo grande della pagina principale "Altro".
        PageTitle(l10n.tabMore),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.block),
          child: ListBlock(
            children: [
              ListTile(
                leading: const Icon(Icons.description_outlined),
                title: Text(l10n.moreDocuments),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/trips/$tripId/more/documents'),
              ),
              _comingSoonTile(
                l10n,
                Icons.how_to_vote_outlined,
                l10n.moreProposals,
              ),
              _comingSoonTile(
                l10n,
                Icons.settings_outlined,
                l10n.moreTripSettings,
              ),
            ],
          ),
        ),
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
