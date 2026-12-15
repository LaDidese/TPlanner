import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/core/widgets/app_navigation_bar.dart';
import 'package:tplanner/core/widgets/round_back_button.dart';
import 'package:tplanner/features/today/data/today_providers.dart';
import 'package:tplanner/features/trips/data/trip_providers.dart';
import 'package:tplanner/l10n/app_localizations.dart';

/// Percorsi delle schede, nello stesso ordine della barra in basso.
const tripTabPaths = ['today', 'itinerary', 'checklist', 'expenses', 'more'];

/// Cornice comune alle schermate di un viaggio:
/// barra in alto con il nome del viaggio e barra in basso con le schede.
/// Su Oggi, se il titolo grande è già il nome del viaggio (nessuna tappa da
/// mostrare oggi: viaggio senza tappe o giorno senza tappa), la barra in
/// alto non lo ripete.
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

    // Su Oggi, se il titolo grande è già il nome del viaggio (nessuna tappa
    // da mostrare oggi: viaggio senza tappe o giorno senza tappa), la barra
    // non lo ripete. La vista di Oggi si ascolta solo
    // mentre Oggi è la scheda attiva.
    final hideTitle =
        navigationShell.currentIndex == tripTabPaths.indexOf('today') &&
        ref.watch(todayTitleIsTripProvider(tripId));

    return Scaffold(
      appBar: AppBar(
        // Indietro tondo (verso "I miei viaggi"): le schermate del viaggio
        // stanno sopra l'elenco. Compare negli stessi casi della freccia
        // automatica di AppBar, cioè quando c'è una pagina sotto.
        leading: (ModalRoute.of(context)?.impliesAppBarDismissal ?? false)
            ? const RoundBackButton()
            : null,
        title: hideTitle ? null : _TripTitle(trip: trip.value),
      ),
      body: navigationShell,
      bottomNavigationBar: AppNavigationBar(
        selectedIndex: navigationShell.currentIndex,
        // Usiamo l'indirizzo completo (con l'ID del viaggio) invece di
        // goBranch: così ogni scheda mostra sempre il viaggio giusto,
        // anche se prima ne avevamo aperto un altro.
        onDestinationSelected: (i) =>
            context.go('/trips/$tripId/${tripTabPaths[i]}'),
        destinations: [
          AppNavigationDestination(
            icon: Icons.wb_sunny_outlined,
            selectedIcon: Icons.wb_sunny,
            label: l10n.tabToday,
          ),
          AppNavigationDestination(
            icon: Icons.map_outlined,
            selectedIcon: Icons.map,
            label: l10n.tabItinerary,
          ),
          AppNavigationDestination(
            icon: Icons.checklist_outlined,
            selectedIcon: Icons.checklist,
            label: l10n.tabChecklist,
          ),
          AppNavigationDestination(
            icon: Icons.payments_outlined,
            selectedIcon: Icons.payments,
            label: l10n.tabExpenses,
          ),
          AppNavigationDestination(icon: Icons.more_horiz, label: l10n.tabMore),
        ],
      ),
    );
  }
}

/// Titolo della barra in alto: nome del viaggio, piccolo (`titleMedium`,
/// 16 peso 600, `onSurfaceVariant`) e, sotto, la destinazione.
class _TripTitle extends StatelessWidget {
  const _TripTitle({required this.trip});

  final Trip? trip;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final trip = this.trip;
    if (trip == null) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          trip.title,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.titleMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        if (trip.destination.isNotEmpty)
          Text(
            trip.destination,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
      ],
    );
  }
}
