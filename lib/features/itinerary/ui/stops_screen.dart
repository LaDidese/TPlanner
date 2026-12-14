import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/app/theme.dart';
import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/core/map/geo_point.dart';
import 'package:tplanner/core/widgets/list_block.dart';
import 'package:tplanner/core/widgets/round_back_button.dart';
import 'package:tplanner/features/itinerary/data/itinerary_providers.dart';
import 'package:tplanner/features/itinerary/data/itinerary_view.dart';
import 'package:tplanner/features/itinerary/ui/stop_colors.dart';
import 'package:tplanner/features/trips/data/trip_timing.dart';
import 'package:tplanner/features/trips/ui/trip_dates_text.dart';
import 'package:tplanner/l10n/app_localizations.dart';

/// Elenco delle tappe di un viaggio, in ordine di arrivo, con in cima
/// la barra che mostra quanti giorni del viaggio sono coperti da una tappa.
class StopsScreen extends ConsumerWidget {
  const StopsScreen({super.key, required this.tripId});

  final String tripId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final stops = ref.watch(stopsProvider(tripId));
    // La stessa vista dell'Itinerario: sa già a quale tappa va ogni giorno.
    final view = ref.watch(itineraryViewProvider(tripId)).value;
    final base = '/trips/$tripId/itinerary/stops';

    return Scaffold(
      appBar: AppBar(
        leading: const RoundBackButton(),
        title: Text(l10n.stopsTitle),
      ),
      body: stops.when(
        data: (list) => list.isEmpty
            ? _EmptyStops(message: l10n.stopsEmpty)
            : ListView(
                padding: const EdgeInsets.only(
                  top: 8,
                  bottom: AppSpacing.fabClearance,
                ),
                children: [
                  if (view != null) _CoverageCard(view: view, stops: list),
                  // Le tappe in un blocco di lista, con i margini dei
                  // blocchi (12).
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.block,
                    ),
                    child: ListBlock(
                      children: [
                        for (final (i, stop) in list.indexed)
                          _StopRow(
                            number: i + 1,
                            stop: stop,
                            onTap: () => context.go('$base/${stop.id}'),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(child: Text(error.toString())),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.go('$base/new'),
        icon: const Icon(Icons.add_location_alt_outlined),
        label: Text(l10n.stopsNew),
      ),
    );
  }
}

/// Riquadro con la barra della copertura: un segmento per ogni gruppo di
/// giorni consecutivi con la stessa tappa, largo quanto quei giorni.
/// I giorni senza tappa sono grigi.
class _CoverageCard extends StatelessWidget {
  const _CoverageCard({required this.view, required this.stops});

  final ItineraryView view;
  final List<Stop> stops;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final material = MaterialLocalizations.of(context);
    final days = [for (final s in view.sections) ...s.days];
    if (days.isEmpty) return const SizedBox.shrink();

    final missing = view.sections
        .where((s) => s.stop == null)
        .fold(0, (sum, s) => sum + s.days.length);
    // Ogni tappa ha il colore della sua posizione nell'elenco; i giorni
    // senza tappa sono grigi, come il pallino "Senza tappa"
    // dell'Itinerario.
    Color colorFor(Stop? stop) => stopColorIn(colors, stop, stops);

    final small = theme.textTheme.bodySmall?.copyWith(
      color: colors.onSurfaceVariant,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.block,
        0,
        AppSpacing.block,
        AppSpacing.cardGap,
      ),
      // Card grande (raggio 28) su surfaceContainer, come il radar di Oggi.
      child: Card(
        color: colors.surfaceContainer,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(AppShapes.extraLarge)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              Text(l10n.stopsCoverageTitle, style: theme.textTheme.titleMedium),
              // Wrap: con il testo grande le tre scritte vanno a capo
              // invece di sforare.
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 8,
                children: [
                  Text(
                    material.formatShortMonthDay(days.first.date),
                    style: small,
                  ),
                  Text(l10n.tripLengthDays(days.length), style: small),
                  Text(
                    material.formatShortMonthDay(days.last.date),
                    style: small,
                  ),
                ],
              ),
              Row(
                spacing: 3,
                children: [
                  for (final section in view.sections)
                    Expanded(
                      flex: section.days.length,
                      child: Container(
                        height: 12,
                        // Segmento a pillola (tutto tondo).
                        decoration: ShapeDecoration(
                          color: colorFor(section.stop),
                          shape: const StadiumBorder(),
                        ),
                      ),
                    ),
                ],
              ),
              Text(
                [
                  missing == 0
                      ? l10n.stopsCoverageAll
                      : l10n.stopsCoverageMissing(missing),
                  l10n.stopsCoverageNote,
                ].join(' '),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Una tappa: numero nel cerchio, nome, date e notti.
class _StopRow extends StatelessWidget {
  const _StopRow({
    required this.number,
    required this.stop,
    required this.onTap,
  });

  final int number;
  final Stop stop;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    return ListTile(
      minTileHeight: 72,
      leading: CircleAvatar(
        backgroundColor: colors.secondaryContainer,
        foregroundColor: colors.onSecondaryContainer,
        child: Text('$number'),
      ),
      title: Text(stop.name, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            [
              formatTripDates(context, stop.arrivalDate, stop.departureDate),
              l10n.nightsCount(
                nightsBetween(stop.arrivalDate, stop.departureDate),
              ),
            ].join(' · '),
          ),
          // Una tappa senza coordinate non compare ancora sulla mappa.
          if (stop.position == null)
            Row(
              spacing: 4,
              children: [
                Icon(
                  Icons.location_off_outlined,
                  size: 16,
                  color: colors.onSurfaceVariant,
                ),
                // Flexible: con testo grande va a capo o si accorcia
                // invece di uscire dalla riga.
                Flexible(
                  child: Text(
                    l10n.stopLocationMissing,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: colors.onSurfaceVariant),
                  ),
                ),
              ],
            ),
        ],
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }
}

class _EmptyStops extends StatelessWidget {
  const _EmptyStops({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.place_outlined,
              size: 64,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(height: 16),
            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge,
            ),
          ],
        ),
      ),
    );
  }
}
