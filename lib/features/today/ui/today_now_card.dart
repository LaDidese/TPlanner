import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/app/theme.dart';
import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/core/utils/dates.dart';
import 'package:tplanner/core/utils/external_links.dart';
import 'package:tplanner/core/widgets/button_group.dart';
import 'package:tplanner/features/documents/ui/item_documents_section.dart';
import 'package:tplanner/l10n/app_localizations.dart';

import '../data/today_view.dart';

/// Card in evidenza `primary`, raggio 28: "ADESSO · 10:00" o
/// "PROSSIMO · 10:00" in una pillola, titolo, luogo e il gruppo di pulsanti
/// uniti "Apri il biglietto" (se la voce ha documenti) | "Indicazioni" (se
/// ha un luogo). Il tocco sulla card apre la voce.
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
      color: colors.primary,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(AppShapes.extraLarge)),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          // Margini stretti in alto e in basso: su un iPhone SE la card
          // deve entrare sotto il radar senza scorrere.
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Etichetta "ADESSO · 10:00" in una pillola primaryContainer.
              DecoratedBox(
                decoration: ShapeDecoration(
                  color: colors.primaryContainer,
                  shape: const StadiumBorder(),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Text(
                    current.isNext
                        ? l10n.todayNextLabel(time)
                        : l10n.todayNowLabel(time),
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: colors.onPrimaryContainer,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                item.title,
                style: theme.textTheme.headlineSmall?.copyWith(
                  color: colors.onPrimary,
                ),
              ),
              if (item.place.isNotEmpty)
                Text(
                  item.place,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.onPrimary,
                  ),
                ),
              if (onTicket != null || item.place.isNotEmpty) ...[
                const SizedBox(height: 10),
                // Gruppo di pulsanti uniti "Biglietto | Indicazioni"; con
                // testo grande le etichette vanno su due righe.
                ActionButtonGroup(
                  backgroundColor: colors.primaryContainer,
                  foregroundColor: colors.onPrimaryContainer,
                  actions: [
                    if (onTicket != null)
                      ButtonGroupAction(
                        icon: Icons.confirmation_number_outlined,
                        label: l10n.itineraryOpenTicket,
                        onPressed: onTicket,
                      ),
                    if (item.place.isNotEmpty)
                      ButtonGroupAction(
                        icon: Icons.directions_outlined,
                        label: l10n.todayDirections,
                        onPressed: () => ref.read(externalLinkProvider)(
                          appleMapsDirectionsUri(item.place),
                        ),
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
