import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/features/trips/data/trip_providers.dart';
import 'package:tplanner/l10n/app_localizations.dart';

/// Percorsi delle schede, nello stesso ordine della barra in basso.
const tripTabPaths = ['today', 'itinerary', 'checklist', 'expenses', 'more'];

/// Cornice comune alle schermate di un viaggio:
/// barra in alto con il nome del viaggio e barra in basso con le schede.
class TripShell extends ConsumerWidget {
  const TripShell({
    super.key,
    required this.tripId,
    required this.navigationShell,
  });

  final String tripId;

  /// Fornito da go_router: contiene le schede e sa quale è attiva.
  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final trip = ref.watch(tripProvider(tripId));

    // Se il viaggio non esiste (es. link vecchio), lo diciamo e basta.
    if (trip case AsyncData(value: null)) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(child: Text(l10n.tripNotFound)),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(trip.value?.title ?? '')),
      body: navigationShell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: navigationShell.currentIndex,
        // Usiamo l'indirizzo completo (con l'ID del viaggio) invece di
        // goBranch: così ogni scheda mostra sempre il viaggio giusto,
        // anche se prima ne avevamo aperto un altro.
        onDestinationSelected: (i) =>
            context.go('/trips/$tripId/${tripTabPaths[i]}'),
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.wb_sunny_outlined),
            selectedIcon: const Icon(Icons.wb_sunny),
            label: l10n.tabToday,
          ),
          NavigationDestination(
            icon: const Icon(Icons.map_outlined),
            selectedIcon: const Icon(Icons.map),
            label: l10n.tabItinerary,
          ),
          NavigationDestination(
            icon: const Icon(Icons.checklist_outlined),
            selectedIcon: const Icon(Icons.checklist),
            label: l10n.tabChecklist,
          ),
          NavigationDestination(
            icon: const Icon(Icons.payments_outlined),
            selectedIcon: const Icon(Icons.payments),
            label: l10n.tabExpenses,
          ),
          NavigationDestination(
            icon: const Icon(Icons.more_horiz),
            label: l10n.tabMore,
          ),
        ],
      ),
    );
  }
}
