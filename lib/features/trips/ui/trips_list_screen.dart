import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/app/theme.dart';
import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/core/utils/clock.dart';
import 'package:tplanner/core/utils/dates.dart';
import 'package:tplanner/features/trips/data/trip_providers.dart';
import 'package:tplanner/features/trips/data/trip_timing.dart';
import 'package:tplanner/features/trips/ui/trip_dates_text.dart';
import 'package:tplanner/l10n/app_localizations.dart';

/// Schermata iniziale: "I miei viaggi".
///
/// Il primo viaggio in corso o in arrivo è una card grande ("in evidenza");
/// gli altri sono card con bordo, divisi tra "In arrivo" e "Passati".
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
          // Barra con il titolo grande, che si rimpicciolisce scorrendo.
          SliverAppBar.large(title: Text(l10n.tripsTitle)),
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
    final children = <Widget>[
      if (split.upcoming.isNotEmpty) ...[
        _SectionLabel(l10n.tripsUpcoming),
        _FeaturedTripCard(
          trip: split.upcoming.first,
          timing: tripTiming(split.upcoming.first, now),
        ),
        for (final trip in split.upcoming.skip(1)) _TripCard(trip: trip),
      ],
      if (split.past.isNotEmpty) ...[
        _SectionLabel(l10n.tripsPast),
        for (final trip in split.past) _TripCard(trip: trip, past: true),
      ],
    ];
    return [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.page,
          0,
          AppSpacing.page,
          AppSpacing.fabClearance,
        ),
        sliver: SliverList.separated(
          itemCount: children.length,
          separatorBuilder: (_, _) =>
              const SizedBox(height: AppSpacing.cardGap),
          itemBuilder: (_, i) => children[i],
        ),
      ),
    ];
  }
}

void _openTrip(BuildContext context, Trip trip) =>
    context.go('/trips/${trip.id}/today');

/// Intestazione di sezione: "In arrivo", "Passati".
class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Text(
        text,
        style: theme.textTheme.titleSmall?.copyWith(
          color: theme.colorScheme.primary,
        ),
      ),
    );
  }
}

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

    return Card(
      color: colors.surfaceContainerHighest,
      child: InkWell(
        onTap: () => _openTrip(context, trip),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Spazio per la foto di copertina (arriverà con i documenti).
            Container(
              height: 136,
              color: colors.primaryContainer,
              alignment: Alignment.center,
              child: Icon(
                Icons.landscape_outlined,
                size: 48,
                color: colors.onPrimaryContainer,
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 4,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          trip.title,
                          style: theme.textTheme.titleLarge,
                        ),
                      ),
                      const SizedBox(width: 8),
                      _StatusLabel(status),
                    ],
                  ),
                  if (trip.destination.isNotEmpty)
                    Text(
                      trip.destination,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  Text(
                    details,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Etichetta piccola a destra del nome: "In corso", "Fra 17 giorni".
class _StatusLabel extends StatelessWidget {
  const _StatusLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.secondaryContainer,
        borderRadius: BorderRadius.circular(AppShapes.small),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Text(
          text,
          style: theme.textTheme.labelMedium?.copyWith(
            color: theme.colorScheme.onSecondaryContainer,
          ),
        ),
      ),
    );
  }
}

/// Card con bordo per gli altri viaggi.
class _TripCard extends StatelessWidget {
  const _TripCard({required this.trip, this.past = false});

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

    return Card.outlined(
      child: InkWell(
        onTap: () => _openTrip(context, trip),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            spacing: 16,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: past
                      ? colors.surfaceContainerHighest
                      : colors.tertiaryContainer,
                  borderRadius: BorderRadius.circular(AppShapes.medium),
                ),
                child: Icon(
                  Icons.luggage_outlined,
                  size: 28,
                  color: past
                      ? colors.onSurfaceVariant
                      : colors.onTertiaryContainer,
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Text(trip.title, style: theme.textTheme.titleMedium),
                    Text(
                      subtitle,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: colors.onSurfaceVariant),
            ],
          ),
        ),
      ),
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
