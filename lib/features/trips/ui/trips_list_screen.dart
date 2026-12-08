import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/features/trips/data/trip_providers.dart';
import 'package:tplanner/features/trips/ui/trip_dates_text.dart';
import 'package:tplanner/l10n/app_localizations.dart';

/// Schermata iniziale: "I miei viaggi".
class TripsListScreen extends ConsumerWidget {
  const TripsListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    // ref.watch: legge il provider e ricostruisce la schermata quando cambia.
    final trips = ref.watch(tripsListProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.tripsTitle)),
      // AsyncValue ha tre stati: dati pronti, caricamento, errore.
      body: trips.when(
        data: (list) => list.isEmpty
            ? _EmptyTrips(message: l10n.tripsEmpty)
            : ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                itemCount: list.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, i) => _TripCard(trip: list[i]),
              ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) =>
            Center(child: Text(l10n.tripsLoadError(error.toString()))),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.go('/trips/new'),
        icon: const Icon(Icons.add),
        label: Text(l10n.tripsNew),
      ),
    );
  }
}

class _TripCard extends StatelessWidget {
  const _TripCard({required this.trip});

  final Trip trip;

  @override
  Widget build(BuildContext context) {
    final subtitle = [
      if (trip.destination.isNotEmpty) trip.destination,
      formatTripDates(context, trip.startDate, trip.endDate),
    ].join('\n');

    return Card(
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        leading: const Icon(Icons.luggage_outlined),
        title: Text(trip.title),
        subtitle: Text(subtitle),
        isThreeLine: trip.destination.isNotEmpty,
        trailing: const Icon(Icons.chevron_right),
        onTap: () => context.go('/trips/${trip.id}/today'),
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
              size: 72,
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
