import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import 'package:tplanner/features/checklist/ui/checklist_screen.dart';
import 'package:tplanner/features/expenses/ui/expenses_screen.dart';
import 'package:tplanner/features/itinerary/ui/itinerary_screen.dart';
import 'package:tplanner/features/today/ui/today_screen.dart';
import 'package:tplanner/features/trips/ui/trip_form_screen.dart';
import 'package:tplanner/features/trips/ui/trip_more_screen.dart';
import 'package:tplanner/features/trips/ui/trip_shell.dart';
import 'package:tplanner/features/trips/ui/trips_list_screen.dart';

/// Mappa degli indirizzi dell'app.
///
///   /trips                     I miei viaggi
///   /trips/new                 Nuovo viaggio
///   /trips/:tripId/today       ┐
///   /trips/:tripId/itinerary   │ dentro TripShell,
///   /trips/:tripId/checklist   │ con la barra in basso
///   /trips/:tripId/expenses    │
///   /trips/:tripId/more        ┘
final appRouter = GoRouter(
  initialLocation: '/trips',
  routes: [
    GoRoute(
      path: '/trips',
      builder: (context, state) => const TripsListScreen(),
      routes: [
        GoRoute(
          path: 'new',
          builder: (context, state) => const TripFormScreen(),
        ),
        // Il parametro :tripId sta su un livello a sé, sopra la barra in
        // basso. go_router vuole che le schede abbiano un indirizzo di
        // partenza senza parametri: qui sono solo 'today', 'itinerary'...
        // e l'ID del viaggio viene ereditato da questo livello.
        GoRoute(
          path: ':tripId',
          // Questo livello non ha una schermata propria:
          // /trips/<id> senza scheda porta a "Oggi".
          redirect: (context, state) {
            final tripId = state.pathParameters['tripId']!;
            final base = '/trips/$tripId';
            return state.uri.path == base ? '$base/today' : null;
          },
          routes: [
            // Le schermate di un viaggio stanno "sopra" l'elenco:
            // la freccia indietro (o lo swipe su iOS) riporta all'elenco.
            StatefulShellRoute.indexedStack(
              builder: (context, state, navigationShell) => TripShell(
                tripId: state.pathParameters['tripId']!,
                navigationShell: navigationShell,
              ),
              branches: [
                _tab('today', (id) => TodayScreen(tripId: id)),
                _tab('itinerary', (id) => ItineraryScreen(tripId: id)),
                _tab('checklist', (id) => ChecklistScreen(tripId: id)),
                _tab('expenses', (id) => ExpensesScreen(tripId: id)),
                _tab('more', (id) => TripMoreScreen(tripId: id)),
              ],
            ),
          ],
        ),
      ],
    ),
  ],
);

/// Una scheda della barra in basso: un "ramo" con la sua pila di schermate.
StatefulShellBranch _tab(String path, Widget Function(String tripId) screen) {
  return StatefulShellBranch(
    routes: [
      GoRoute(
        path: path,
        builder: (context, state) => screen(state.pathParameters['tripId']!),
      ),
    ],
  );
}
