import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/app/theme.dart';
import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/core/utils/clock.dart';
import 'package:tplanner/core/utils/dates.dart';
import 'package:tplanner/core/widgets/list_block.dart';
import 'package:tplanner/core/widgets/page_title.dart';
import 'package:tplanner/features/trips/data/trip_providers.dart';
import 'package:tplanner/features/trips/data/trip_timing.dart';
import 'package:tplanner/features/trips/ui/trip_dates_text.dart';
import 'package:tplanner/l10n/app_localizations.dart';

/// Schermata iniziale: "I miei viaggi".
///
/// Il primo viaggio in corso o in arrivo è una card grande "in evidenza"
/// (`primary`); gli altri stanno in blocchi di lista, divisi tra "In arrivo"
/// e "Passati".
class TripsListScreen extends ConsumerWidget {
  const TripsListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    // ref.watch: legge il provider e ricostruisce la schermata quando cambia.
    final trips = ref.watch(tripsListProvider);
    final now = ref.watch(clockProvider)();

    return Scaffold(
      // AsyncValue ha tre stati: dati pronti, caricamento, errore.
      body: CustomScrollView(
        slivers: [
          // Titolo grande sotto la barra di stato: scorre con il contenuto.
          SliverSafeArea(
            sliver: SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(top: 8),
                child: PageTitle(l10n.tripsTitle),
              ),
            ),
            bottom: false,
          ),
          ...trips.when(
            data: (list) => list.isEmpty
                ? [
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: _EmptyTrips(message: l10n.tripsEmpty),
                    ),
                  ]
                : _tripSlivers(context, list, now),
            loading: () => const [
              SliverFillRemaining(
                child: Center(child: CircularProgressIndicator()),
              ),
            ],
            error: (error, _) => [
              SliverFillRemaining(
                child: Center(
                  child: Text(l10n.tripsLoadError(error.toString())),
                ),
              ),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.go('/trips/new'),
        icon: const Icon(Icons.add),
        label: Text(l10n.tripsNew),
      ),
    );
  }

  List<Widget> _tripSlivers(
    BuildContext context,
    List<Trip> list,
    DateTime now,
  ) {
    final l10n = AppLocalizations.of(context);
    final split = splitTrips(list, now);
    final others = split.upcoming.skip(1).toList();
    return [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.block,
          0,
          AppSpacing.block,
          AppSpacing.fabClearance,
        ),
        sliver: SliverList(
          delegate: SliverChildListDelegate([
            if (split.upcoming.isNotEmpty) ...[
              SectionHeader(l10n.tripsUpcoming),
              _FeaturedTripCard(
                trip: split.upcoming.first,
                timing: tripTiming(split.upcoming.first, now),
              ),
              if (others.isNotEmpty) ...[
                const SizedBox(height: AppShapes.listGap),
                ListBlock(
                  children: [for (final t in others) _TripRow(trip: t)],
                ),
              ],
            ],
            if (split.past.isNotEmpty) ...[
              SectionHeader(l10n.tripsPast),
              ListBlock(
                children: [
                  for (final t in split.past) _TripRow(trip: t, past: true),
                ],
              ),
            ],
          ]),
        ),
      ),
    ];
  }
}

void _openTrip(BuildContext context, Trip trip) =>
    context.go('/trips/${trip.id}/today');

/// La card grande del prossimo viaggio (o di quello in corso).
class _FeaturedTripCard extends StatelessWidget {
  const _FeaturedTripCard({required this.trip, required this.timing});

  final Trip trip;
  final TripTiming timing;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final status = switch (timing.phase) {
      TripPhase.ongoing => l10n.tripStatusOngoing(timing.dayNumber),
      _ when timing.daysUntilStart == 1 => l10n.tripStatusTomorrow,
      _ => l10n.tripStatusInDays(timing.daysUntilStart),
    };
    final details = [
      formatTripDates(context, trip.startDate, trip.endDate),
      l10n.tripLengthDays(tripLengthInDays(trip.startDate, trip.endDate)),
    ].join(' · ');

    return Material(
      key: const ValueKey('featured-trip-card'),
      color: colors.primary,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(AppShapes.extraLarge)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _openTrip(context, trip),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 6,
            children: [
              _StatusLabel(status),
              const SizedBox(height: 6),
              Text(
                trip.title,
                style: theme.textTheme.headlineSmall?.copyWith(
                  color: colors.onPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (trip.destination.isNotEmpty)
                Text(
                  trip.destination,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: colors.onPrimary,
                  ),
                ),
              Text(
                details,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Chip a pillola sopra il nome: "In corso", "Fra 17 giorni".
class _StatusLabel extends StatelessWidget {
  const _StatusLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.primaryContainer,
        // Pillola: tutto tondo.
        borderRadius: const BorderRadius.all(Radius.circular(999)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Text(
          text,
          style: theme.textTheme.labelMedium?.copyWith(
            color: theme.colorScheme.onPrimaryContainer,
          ),
        ),
      ),
    );
  }
}

/// Riga di un viaggio dentro un blocco di lista.
class _TripRow extends StatelessWidget {
  const _TripRow({required this.trip, this.past = false});

  final Trip trip;
  final bool past;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final subtitle = [
      if (trip.destination.isNotEmpty) trip.destination,
      formatTripDates(context, trip.startDate, trip.endDate),
    ].join(' · ');

    return ListTile(
      minTileHeight: 72,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      leading: Container(
        key: const ValueKey('trip-icon-square'),
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: past
              ? colors.surfaceContainerHighest
              : colors.tertiaryContainer,
          borderRadius: BorderRadius.circular(AppShapes.medium),
        ),
        child: Icon(
          Icons.luggage_outlined,
          color: past ? colors.onSurfaceVariant : colors.onTertiaryContainer,
        ),
      ),
      title: Text(trip.title),
      subtitle: Text(
        subtitle,
        style: theme.textTheme.bodyMedium?.copyWith(
          color: colors.onSurfaceVariant,
        ),
      ),
      trailing: Icon(Icons.chevron_right, color: colors.onSurfaceVariant),
      onTap: () => _openTrip(context, trip),
    );
  }
}

class _EmptyTrips extends StatelessWidget {
  const _EmptyTrips({required this.message});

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
              Icons.travel_explore,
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
