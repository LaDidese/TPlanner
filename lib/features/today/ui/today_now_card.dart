import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/app/theme.dart';
import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/core/utils/dates.dart';
import 'package:tplanner/core/utils/external_links.dart';
import 'package:tplanner/features/documents/ui/item_documents_section.dart';
import 'package:tplanner/l10n/app_localizations.dart';

import '../data/today_view.dart';

/// Card in evidenza "ADESSO · 10:00" o "PROSSIMO · 10:00": titolo, luogo
/// e i pulsanti "Apri il biglietto" (se la voce ha documenti) e
/// "Indicazioni" (se ha un luogo). Il tocco sulla card apre la voce.
class TodayNowCard extends ConsumerWidget {
  const TodayNowCard({
    super.key,
    required this.tripId,
    required this.current,
    required this.documents,
    required this.onTap,
  });

  final String tripId;
  final TodayCurrent current;

  /// Documenti collegati alla voce (null o vuoto: niente biglietto).
  final List<Document>? documents;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final item = current.item;
    final time = formatMinutes(item.startMinutes ?? 0);
    final onTicket = documentsTap(
      context,
      todayDocumentsPath(tripId),
      documents,
    );

    return Card(
      margin: EdgeInsets.zero,
      color: colors.primaryContainer,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppShapes.large),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.page,
            vertical: 12,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                current.isNext
                    ? l10n.todayNextLabel(time)
                    : l10n.todayNowLabel(time),
                style: theme.textTheme.labelLarge?.copyWith(
                  color: colors.onPrimaryContainer,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 4),
              Text(
                item.title,
                style: theme.textTheme.titleLarge?.copyWith(
                  color: colors.onPrimaryContainer,
                ),
              ),
              if (item.place.isNotEmpty)
                Text(
                  item.place,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.onPrimaryContainer,
                  ),
                ),
              if (onTicket != null || item.place.isNotEmpty) ...[
                const SizedBox(height: 12),
                // Wrap: con schermo stretto o testo grande i pulsanti
                // vanno a capo invece di sforare.
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (onTicket != null)
                      FilledButton.icon(
                        onPressed: onTicket,
                        icon: const Icon(Icons.confirmation_number_outlined),
                        label: Text(l10n.itineraryOpenTicket),
                      ),
                    if (item.place.isNotEmpty)
                      OutlinedButton.icon(
                        onPressed: () => ref.read(externalLinkProvider)(
                          appleMapsDirectionsUri(item.place),
                        ),
                        icon: const Icon(Icons.directions_outlined),
                        label: Text(l10n.todayDirections),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
