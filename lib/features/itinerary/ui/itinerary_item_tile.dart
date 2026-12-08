import 'package:material_ui/material_ui.dart';

import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/core/utils/dates.dart';
import 'package:tplanner/features/itinerary/data/itinerary_items_table.dart';
import 'package:tplanner/l10n/app_localizations.dart';

/// Icona di ogni tipo di voce.
IconData itemKindIcon(ItemKind kind) => switch (kind) {
  ItemKind.activity => Icons.local_activity_outlined,
  ItemKind.transport => Icons.directions_transit_outlined,
  ItemKind.stay => Icons.hotel_outlined,
};

/// Una riga dell'itinerario: orario, icona del tipo, titolo e luogo.
///
/// A destra c'è lo spazio per l'iconcina del biglietto: compare solo se
/// [onTicketTap] non è null. Quando avremo i documenti, toccarla aprirà
/// direttamente il biglietto dell'utente; oggi è sempre null.
class ItineraryItemTile extends StatelessWidget {
  const ItineraryItemTile({
    super.key,
    required this.item,
    this.onTap,
    this.onTicketTap,
  });

  final ItineraryItem item;
  final VoidCallback? onTap;
  final VoidCallback? onTicketTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final minutes = item.startMinutes;

    return ListTile(
      onTap: onTap,
      // Orario a sinistra; senza orario, un cerchietto vuoto
      // (le voci "da fare in giornata").
      leading: SizedBox(
        width: 48,
        child: Center(
          child: minutes != null
              ? Text(
                  formatMinutes(minutes),
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                )
              : Icon(
                  Icons.circle_outlined,
                  size: 16,
                  color: theme.colorScheme.outline,
                ),
        ),
      ),
      title: Row(
        children: [
          Icon(
            itemKindIcon(item.kind),
            size: 20,
            color: theme.colorScheme.primary,
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(item.title)),
        ],
      ),
      subtitle: item.place.isEmpty ? null : Text(item.place),
      // Il pulsante ha un suo tocco: non attiva onTap della riga.
      trailing: onTicketTap == null
          ? null
          // Pulsante "tonale" rotondo: si nota senza gridare.
          : IconButton.filledTonal(
              icon: const Icon(Icons.confirmation_number_outlined, size: 20),
              tooltip: l10n.itineraryOpenTicket,
              onPressed: onTicketTap,
            ),
    );
  }
}
