import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/features/itinerary/data/itinerary_providers.dart';
import 'package:tplanner/features/trips/ui/trip_dates_text.dart';
import 'package:tplanner/l10n/app_localizations.dart';

/// Elenco delle tappe di un viaggio, in ordine di arrivo.
class StopsScreen extends ConsumerWidget {
  const StopsScreen({super.key, required this.tripId});

  final String tripId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final stops = ref.watch(stopsProvider(tripId));
    final base = '/trips/$tripId/itinerary/stops';

    return Scaffold(
      appBar: AppBar(title: Text(l10n.stopsTitle)),
      body: stops.when(
        data: (list) => list.isEmpty
            ? _EmptyStops(message: l10n.stopsEmpty)
            : ListView.separated(
                padding: const EdgeInsets.only(bottom: 96),
                itemCount: list.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (context, i) {
                  final stop = list[i];
                  return ListTile(
                    leading: const Icon(Icons.place_outlined),
                    title: Text(stop.name),
                    subtitle: Text(
                      formatTripDates(
                        context,
                        stop.arrivalDate,
                        stop.departureDate,
                      ),
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.go('$base/${stop.id}'),
                  );
                },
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
