import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/app/theme.dart';
import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/core/map/geo_point.dart';
import 'package:tplanner/core/map/trip_map.dart';
import 'package:tplanner/core/widgets/round_back_button.dart';
import 'package:tplanner/features/itinerary/data/itinerary_providers.dart';
import 'package:tplanner/features/itinerary/ui/stop_colors.dart';
import 'package:tplanner/features/trips/data/trip_timing.dart';
import 'package:tplanner/features/trips/ui/trip_dates_text.dart';
import 'package:tplanner/l10n/app_localizations.dart';

/// Il risultato della pagina: l'utente ha chiesto di vedere i giorni di una
/// tappa ([stopId]) oppure di aprire l'elenco delle tappe ([openStops]).
class TripMapResult {
  const TripMapResult.days(String this.stopId) : openStops = false;
  const TripMapResult.stops() : stopId = null, openStops = true;

  final String? stopId;
  final bool openStops;
}

/// Le tappe con posizione, pronte per la mappa, e quante ne mancano.
///
/// Il numero è la posizione nell'elenco completo delle tappe (come nella
/// pagina Tappe), anche per quelle che sulla mappa non compaiono.
({List<TripMapStop> stops, int missing}) tripMapStopsOf(
  List<Stop> stops,
  ColorScheme colors,
) {
  final mapStops = [
    for (final (i, stop) in stops.indexed)
      if (stop.position case final position?)
        TripMapStop(
          id: stop.id,
          number: i + 1,
          position: position,
          color: stopColorIn(colors, stop, stops),
          textColor: textColorOn(stopColorIn(colors, stop, stops)),
        ),
  ];
  return (stops: mapStops, missing: stops.length - mapStops.length);
}

/// Tutte le tappe del viaggio sulla mappa, numerate e unite da una linea
/// nell'ordine di arrivo.
///
/// Si apre con Navigator.push e restituisce un [TripMapResult] (o null se si
/// chiude con la X). [stopsWithDays] sono le tappe che hanno dei giorni da
/// mostrare: solo per quelle la scheda ha il pulsante "Giorni".
class TripMapScreen extends ConsumerStatefulWidget {
  const TripMapScreen({
    super.key,
    required this.tripId,
    required this.stopsWithDays,
  });

  final String tripId;
  final Set<String> stopsWithDays;

  @override
  ConsumerState<TripMapScreen> createState() => _TripMapScreenState();
}

class _TripMapScreenState extends ConsumerState<TripMapScreen> {
  String? _selectedId;
  int _fitRequest = 0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final stops = ref.watch(stopsProvider(widget.tripId));

    return Scaffold(
      appBar: AppBar(
        leading: const RoundBackButton.close(),
        title: Text(l10n.tripMapTitle),
        actions: [
          IconButton(
            tooltip: l10n.tripMapCenter,
            icon: const Icon(Icons.center_focus_strong_outlined),
            onPressed: () => setState(() => _fitRequest++),
          ),
        ],
      ),
      body: stops.when(
        data: (stops) => _body(context, stops, colors, l10n),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(child: Text(l10n.tripMapLoadError)),
      ),
    );
  }

  Widget _body(
    BuildContext context,
    List<Stop> stops,
    ColorScheme colors,
    AppLocalizations l10n,
  ) {
    final (stops: mapStops, :missing) = tripMapStopsOf(stops, colors);
    final selected = stops.where((s) => s.id == _selectedId).firstOrNull;
    final buildMap = ref.watch(tripMapProvider);

    return Stack(
      children: [
        Positioned.fill(
          child: buildMap(
            context,
            TripMapSpec(
              stops: mapStops,
              // La mappa di base è sempre chiara: nel tema scuro il primario
              // è pallido e la linea quasi sparisce, quindi uso
              // inversePrimary (la tinta scura, come il primario del tema
              // chiaro).
              lineColor: Theme.of(context).brightness == Brightness.dark
                  ? colors.inversePrimary
                  : colors.primary,
              fitRequest: _fitRequest,
              onStopTap: (id) => setState(() => _selectedId = id),
              onMapTap: () => setState(() => _selectedId = null),
            ),
          ),
        ),
        Positioned(
          left: 12,
          right: 12,
          bottom: 24,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [
              if (mapStops.isEmpty)
                _MapPanel(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Text(l10n.tripMapEmpty),
                  ),
                )
              else if (missing > 0)
                _MapPanel(
                  child: ListTile(
                    contentPadding: const EdgeInsetsDirectional.only(
                      start: 20,
                      end: 16,
                    ),
                    leading: const Icon(Icons.location_off_outlined),
                    title: Text(l10n.tripMapMissing(missing)),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () =>
                        Navigator.of(context).pop(const TripMapResult.stops()),
                  ),
                ),
              if (selected != null)
                _StopCard(
                  stop: selected,
                  number: stops.indexOf(selected) + 1,
                  color: stopColorIn(colors, selected, stops),
                  hasDays: widget.stopsWithDays.contains(selected.id),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// La scheda della tappa toccata: numero, nome, date, notti e "Giorni".
class _StopCard extends StatelessWidget {
  const _StopCard({
    required this.stop,
    required this.number,
    required this.color,
    required this.hasDays,
  });

  final Stop stop;
  final int number;
  final Color color;
  final bool hasDays;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return _MapPanel(
      child: ListTile(
        contentPadding: const EdgeInsetsDirectional.only(start: 16, end: 8),
        leading: CircleAvatar(
          backgroundColor: color,
          foregroundColor: textColorOn(color),
          child: Text('$number'),
        ),
        title: Text(stop.name, maxLines: 2, overflow: TextOverflow.ellipsis),
        subtitle: Text(
          [
            formatTripDates(context, stop.arrivalDate, stop.departureDate),
            l10n.nightsCount(
              nightsBetween(stop.arrivalDate, stop.departureDate),
            ),
          ].join(' · '),
        ),
        trailing: hasDays
            ? TextButton(
                onPressed: () =>
                    Navigator.of(context).pop(TripMapResult.days(stop.id)),
                child: Text(l10n.tripMapDays),
              )
            : null,
      ),
    );
  }
}

/// Pannello sopra la mappa: card grande (raggio 28) su `surfaceContainer`,
/// come le card grandi del resto dell'app. La mappa resta com'è.
class _MapPanel extends StatelessWidget {
  const _MapPanel({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Theme.of(context).colorScheme.surfaceContainer,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(AppShapes.extraLarge)),
      ),
      child: child,
    );
  }
}
