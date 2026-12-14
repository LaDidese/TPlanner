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

/// Stile degli orari ("09:30"): cifre tutte della stessa larghezza, così
/// gli orari uno sotto l'altro restano allineati.
TextStyle? timeTextStyle(BuildContext context) =>
    Theme.of(context).textTheme.labelLarge
        ?.copyWith(fontFeatures: const [FontFeature.tabularFigures()]);

/// Larghezza della colonna degli orari: quella di "00:00" scritto con
/// [timeTextStyle], misurata davvero.
///
/// Una larghezza fissa non basta: il carattere cambia da iOS ad Android,
/// e chi ingrandisce il testo nelle impostazioni del telefono avrebbe
/// l'ultima cifra a capo. `TextPainter` impagina il testo senza
/// disegnarlo, solo per sapere quanto spazio occupa.
double timeColumnWidth(BuildContext context) {
  final painter = TextPainter(
    text: TextSpan(text: '00:00', style: timeTextStyle(context)),
    textDirection: TextDirection.ltr,
    textScaler: MediaQuery.textScalerOf(context),
    maxLines: 1,
  )..layout();
  final width = painter.width.ceilToDouble();
  painter.dispose();
  return width;
}

/// Una riga dell'itinerario: orario, icona del tipo, titolo e luogo.
///
/// È un `ListTile` da mettere in un blocco di lista (`ListBlock`), che dà
/// sfondo e angoli: la riga non ha colori di sfondo propri.
///
/// A destra c'è il pulsante biglietto: compare solo se [onTicketTap] non è
/// null, cioè quando la voce ha almeno un documento collegato (vedi
/// `itemTicketTap`): con uno lo apre subito, con più fa scegliere.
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
        width: timeColumnWidth(context),
        child: Center(
          child: minutes != null
              ? Text(
                  formatMinutes(minutes),
                  style: timeTextStyle(context)
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                )
              : Icon(
                  Icons.circle_outlined,
                  size: 16,
                  color: theme.colorScheme.onSurfaceVariant,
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
          Expanded(
            child: Text(
              item.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
      subtitle: item.place.isEmpty
          ? null
          : Text(item.place, maxLines: 1, overflow: TextOverflow.ellipsis),
      // Il pulsante ha un suo tocco: non attiva onTap della riga.
      trailing: onTicketTap == null
          ? null
          // Pulsante "tonale" rotondo (secondaryContainer): si nota
          // senza gridare.
          : IconButton.filledTonal(
              icon: const Icon(Icons.confirmation_number_outlined, size: 20),
              tooltip: l10n.itineraryOpenTicket,
              onPressed: onTicketTap,
            ),
    );
  }
}
