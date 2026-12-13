import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/features/checklist/ui/checklist_item_form_screen.dart';
import 'package:tplanner/features/checklist/ui/checklist_screen.dart';
import 'package:tplanner/features/checklist/ui/reorder_categories_screen.dart';
import 'package:tplanner/core/utils/dates.dart';
import 'package:tplanner/features/documents/ui/add_document_sheet.dart';
import 'package:tplanner/features/documents/ui/document_form_screen.dart';
import 'package:tplanner/features/documents/ui/document_viewer_screen.dart';
import 'package:tplanner/features/documents/ui/documents_screen.dart';
import 'package:tplanner/features/documents/ui/item_documents_section.dart';
import 'package:tplanner/features/expenses/ui/expenses_screen.dart';
import 'package:tplanner/features/itinerary/ui/item_form_screen.dart';
import 'package:tplanner/features/itinerary/ui/itinerary_day_screen.dart';
import 'package:tplanner/features/itinerary/ui/stop_form_screen.dart';
import 'package:tplanner/features/itinerary/ui/stops_screen.dart';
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
///
///   /trips/:tripId/today/items/new?date=AAAA-MM-GG       nuova voce        ┐
///   /trips/:tripId/today/items/:itemId                   modifica voce     │ aperte
///   /trips/:tripId/today/checklist/:itemId               voce checklist    │ dalla
///   /trips/:tripId/today/stops/:stopId                   modifica tappa    │ scheda
///   /trips/:tripId/today/documents/...                   documenti         ┘ Oggi
///
///   /trips/:tripId/itinerary/days/AAAA-MM-GG             dettaglio di un giorno
///   /trips/:tripId/itinerary/items/new?date=AAAA-MM-GG   nuova voce
///   /trips/:tripId/itinerary/items/:itemId               modifica voce
///   /trips/:tripId/itinerary/stops                       elenco tappe
///   /trips/:tripId/itinerary/stops/new                   nuova tappa
///   /trips/:tripId/itinerary/stops/:stopId               modifica tappa
///   /trips/:tripId/checklist/items/new?category=ID       nuova voce checklist
///   /trips/:tripId/checklist/items/:itemId               modifica voce checklist
///   /trips/:tripId/checklist/categories                  ordina categorie
///   /trips/:tripId/checklist/documents/new?checklistItem=ID nuovo documento ┐ gli stessi,
///   /trips/:tripId/checklist/documents/:documentId        visualizzatore    │ aperti dalla
///   /trips/:tripId/checklist/documents/:documentId/edit   modifica          ┘ Checklist
///   /trips/:tripId/more/documents                        documenti
///   /trips/:tripId/more/documents/new?item=ID            nuovo documento
///   /trips/:tripId/more/documents/:documentId            visualizzatore
///   /trips/:tripId/more/documents/:documentId/edit       modifica documento
///   /trips/:tripId/itinerary/documents/new?item=ID       nuovo documento ┐ gli stessi,
///   /trips/:tripId/itinerary/documents/:documentId       visualizzatore  │ aperti
///   /trips/:tripId/itinerary/documents/:documentId/edit  modifica        ┘ dall'Itinerario
///
/// I documenti hanno indirizzi anche sotto l'Itinerario e la Checklist:
/// un indirizzo di Altro farebbe passare la barra in basso alla scheda
/// Altro, e tornando indietro non si sarebbe più nella scheda di prima.
/// Il nuovo documento accetta `item` (voce dell'itinerario) e
/// `checklistItem` (voce della checklist) da collegare subito.
///
/// Nel nuovo documento il file scelto arriva come `extra` (un
/// PickedDocument), mai nell'indirizzo: il percorso è un dato personale.
///
/// Le pagine dell'itinerario si aprono sopra la barra in basso.

/// Il navigatore principale dell'app, quello "sopra" la barra in basso.
/// Le rotte con `parentNavigatorKey: rootNavigatorKey` si aprono qui.
final rootNavigatorKey = GlobalKey<NavigatorState>();

final appRouter = GoRouter(
  navigatorKey: rootNavigatorKey,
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
                _tab(
                  'today',
                  (id) => TodayScreen(tripId: id),
                  routes: _todayRoutes,
                ),
                _tab(
                  'itinerary',
                  (id) => ItineraryScreen(tripId: id),
                  routes: _itineraryRoutes,
                ),
                _tab(
                  'checklist',
                  (id) => ChecklistScreen(tripId: id),
                  routes: _checklistRoutes,
                ),
                _tab('expenses', (id) => ExpensesScreen(tripId: id)),
                _tab(
                  'more',
                  (id) => TripMoreScreen(tripId: id),
                  routes: _moreRoutes,
                ),
              ],
            ),
          ],
        ),
      ],
    ),
  ],
);

/// Una scheda della barra in basso: un "ramo" con la sua pila di schermate.
/// [routes] sono le eventuali sottopagine della scheda.
StatefulShellBranch _tab(
  String path,
  Widget Function(String tripId) screen, {
  List<RouteBase> routes = const [],
}) {
  return StatefulShellBranch(
    routes: [
      GoRoute(
        path: path,
        builder: (context, state) => screen(state.pathParameters['tripId']!),
        routes: routes,
      ),
    ],
  );
}

/// Sottopagine della scheda Oggi: le voci, le tappe e i documenti si
/// aprono sopra Oggi, così indietro si torna qui ("new" prima degli ID).
final _todayRoutes = <RouteBase>[
  GoRoute(
    path: 'items/new',
    parentNavigatorKey: rootNavigatorKey,
    builder: (context, state) => ItemFormScreen(
      tripId: state.pathParameters['tripId']!,
      initialDate: parseDayParam(state.uri.queryParameters['date']),
    ),
  ),
  GoRoute(
    path: 'items/:itemId',
    parentNavigatorKey: rootNavigatorKey,
    builder: (context, state) => ItemFormScreen(
      tripId: state.pathParameters['tripId']!,
      itemId: state.pathParameters['itemId'],
      documentsPath: todayDocumentsPath(state.pathParameters['tripId']!),
    ),
  ),
  GoRoute(
    path: 'checklist/:itemId',
    parentNavigatorKey: rootNavigatorKey,
    builder: (context, state) => ChecklistItemFormScreen(
      tripId: state.pathParameters['tripId']!,
      itemId: state.pathParameters['itemId'],
      documentsPath: todayDocumentsPath(state.pathParameters['tripId']!),
    ),
  ),
  GoRoute(
    path: 'stops/:stopId',
    parentNavigatorKey: rootNavigatorKey,
    builder: (context, state) => StopFormScreen(
      tripId: state.pathParameters['tripId']!,
      stopId: state.pathParameters['stopId'],
    ),
  ),
  ..._documentRoutes('today', prefix: 'documents/'),
];

/// Sottopagine della scheda Checklist ("new" prima di ":itemId").
final _checklistRoutes = <RouteBase>[
  GoRoute(
    path: 'items/new',
    parentNavigatorKey: rootNavigatorKey,
    builder: (context, state) => ChecklistItemFormScreen(
      tripId: state.pathParameters['tripId']!,
      categoryId: state.uri.queryParameters['category'],
    ),
  ),
  GoRoute(
    path: 'items/:itemId',
    parentNavigatorKey: rootNavigatorKey,
    builder: (context, state) => ChecklistItemFormScreen(
      tripId: state.pathParameters['tripId']!,
      itemId: state.pathParameters['itemId'],
    ),
  ),
  GoRoute(
    path: 'categories',
    parentNavigatorKey: rootNavigatorKey,
    builder: (context, state) =>
        ReorderCategoriesScreen(tripId: state.pathParameters['tripId']!),
  ),
  ..._documentRoutes('checklist', prefix: 'documents/'),
];

/// Sottopagine della scheda Itinerario. Le rotte "new" stanno prima di
/// quelle con un ID, così "new" non viene letto come un ID.
final _itineraryRoutes = <RouteBase>[
  GoRoute(
    path: 'days/:date',
    parentNavigatorKey: rootNavigatorKey,
    builder: (context, state) => ItineraryDayScreen(
      tripId: state.pathParameters['tripId']!,
      date: parseDayParam(state.pathParameters['date']),
    ),
  ),
  GoRoute(
    path: 'items/new',
    parentNavigatorKey: rootNavigatorKey,
    builder: (context, state) => ItemFormScreen(
      tripId: state.pathParameters['tripId']!,
      initialDate: parseDayParam(state.uri.queryParameters['date']),
    ),
  ),
  GoRoute(
    path: 'items/:itemId',
    parentNavigatorKey: rootNavigatorKey,
    builder: (context, state) => ItemFormScreen(
      tripId: state.pathParameters['tripId']!,
      itemId: state.pathParameters['itemId'],
    ),
  ),
  ..._documentRoutes('itinerary', prefix: 'documents/'),
  GoRoute(
    path: 'stops',
    parentNavigatorKey: rootNavigatorKey,
    builder: (context, state) =>
        StopsScreen(tripId: state.pathParameters['tripId']!),
    routes: [
      GoRoute(
        path: 'new',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) =>
            StopFormScreen(tripId: state.pathParameters['tripId']!),
      ),
      GoRoute(
        path: ':stopId',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => StopFormScreen(
          tripId: state.pathParameters['tripId']!,
          stopId: state.pathParameters['stopId'],
        ),
      ),
    ],
  ),
];

/// Sottopagine della scheda Altro.
final _moreRoutes = <RouteBase>[
  GoRoute(
    path: 'documents',
    parentNavigatorKey: rootNavigatorKey,
    builder: (context, state) =>
        DocumentsScreen(tripId: state.pathParameters['tripId']!),
    routes: _documentRoutes('more'),
  ),
];

/// Nuovo documento, visualizzatore e modifica, sotto la scheda [tab]
/// ("new" prima di ":documentId"). [prefix] è il pezzo di indirizzo
/// prima di "new" e dell'ID.
List<RouteBase> _documentRoutes(String tab, {String prefix = ''}) => [
  GoRoute(
    path: '${prefix}new',
    parentNavigatorKey: rootNavigatorKey,
    builder: (context, state) {
      final picked = state.extra is PickedDocument
          ? state.extra! as PickedDocument
          : null;
      return DocumentFormScreen(
        tripId: state.pathParameters['tripId']!,
        sourcePath: picked?.path,
        sourceIsPhoto: picked?.isPhoto ?? false,
        initialItemId: state.uri.queryParameters['item'],
        initialChecklistItemId: state.uri.queryParameters['checklistItem'],
      );
    },
  ),
  GoRoute(
    path: '$prefix:documentId',
    parentNavigatorKey: rootNavigatorKey,
    builder: (context, state) {
      final tripId = state.pathParameters['tripId']!;
      return DocumentViewerScreen(
        tripId: tripId,
        documentId: state.pathParameters['documentId']!,
        documentsPath: '/trips/$tripId/$tab/documents',
      );
    },
    routes: [
      GoRoute(
        path: 'edit',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => DocumentFormScreen(
          tripId: state.pathParameters['tripId']!,
          documentId: state.pathParameters['documentId'],
        ),
      ),
    ],
  ),
];
