import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maplibre_gl/maplibre_gl.dart' as ml;
import 'package:material_ui/material_ui.dart';

import 'app_map.dart' show MapOfflineNotice, mapStyleTimeout, openFreeMapStyle;
import 'geo_point.dart';
import 'map_colors.dart';

// Mappa di tutte le tappe del viaggio. Come per AppMap, i tipi di MapLibre
// restano dentro questo file.

/// Una tappa da disegnare: posizione, numero d'ordine e colore.
class TripMapStop {
  const TripMapStop({
    required this.id,
    required this.number,
    required this.position,
    required this.color,
  });

  final String id;
  final int number;
  final GeoPoint position;
  final Color color;

  @override
  bool operator ==(Object other) =>
      other is TripMapStop &&
      other.id == id &&
      other.number == number &&
      other.position == position &&
      other.color == color;

  @override
  int get hashCode => Object.hash(id, number, position, color);
}

/// Cosa disegnare. [stops] sono già in ordine di arrivo: la linea li unisce
/// in quest'ordine. [fitRequest] cambia valore quando si vuole tornare a
/// inquadrare tutte le tappe (pulsante "Centra sulle tappe").
class TripMapSpec {
  const TripMapSpec({
    required this.stops,
    required this.lineColor,
    this.onStopTap,
    this.onMapTap,
    this.fitRequest = 0,
  });

  final List<TripMapStop> stops;
  final Color lineColor;
  final ValueChanged<String>? onStopTap;
  final VoidCallback? onMapTap;
  final int fitRequest;
}

typedef TripMapBuilder = Widget Function(
  BuildContext context,
  TripMapSpec spec,
);

/// Come appMapProvider: nei test si sostituisce con una mappa finta.
final tripMapProvider = Provider<TripMapBuilder>(
  (ref) =>
      (context, spec) => _TripMapView(spec: spec),
);

/// Il riquadro che contiene tutti i punti, o null se la lista è vuota.
({GeoPoint southWest, GeoPoint northEast})? boundsOf(List<GeoPoint> points) {
  if (points.isEmpty) return null;
  var minLat = points.first.lat, maxLat = minLat;
  var minLng = points.first.lng, maxLng = minLng;
  for (final p in points) {
    minLat = math.min(minLat, p.lat);
    maxLat = math.max(maxLat, p.lat);
    minLng = math.min(minLng, p.lng);
    maxLng = math.max(maxLng, p.lng);
  }
  return (
    southWest: GeoPoint(minLat, minLng),
    northEast: GeoPoint(maxLat, maxLng),
  );
}

/// Le tappe come GeoJSON di punti: ogni feature ha come `id` quello della
/// tappa e come proprietà id, numero (testo) e colore ("#rrggbb").
Map<String, dynamic> stopsGeoJson(List<TripMapStop> stops) => {
  'type': 'FeatureCollection',
  'features': [
    for (final s in stops)
      {
        'type': 'Feature',
        'id': s.id,
        'geometry': {
          'type': 'Point',
          'coordinates': [s.position.lng, s.position.lat],
        },
        'properties': {
          'id': s.id,
          'number': '${s.number}',
          'color': hexColor(s.color),
        },
      },
  ],
};

/// Il percorso come GeoJSON: una LineString `[lng, lat]` nell'ordine dato,
/// oppure nessuna feature con meno di due tappe.
Map<String, dynamic> routeGeoJson(List<TripMapStop> stops) => {
  'type': 'FeatureCollection',
  'features': [
    if (stops.length >= 2)
      {
        'type': 'Feature',
        'geometry': {
          'type': 'LineString',
          'coordinates': [
            for (final s in stops) [s.position.lng, s.position.lat],
          ],
        },
        'properties': <String, dynamic>{},
      },
  ],
};

const _routeSource = 'trip-route';
const _stopsSource = 'trip-stops';
const _routeLayer = 'trip-route-line';
const _circlesLayer = 'trip-stops-circles';
const _numbersLayer = 'trip-stops-numbers';

class _TripMapView extends StatefulWidget {
  const _TripMapView({required this.spec});

  final TripMapSpec spec;

  @override
  State<_TripMapView> createState() => _TripMapViewState();
}

class _TripMapViewState extends State<_TripMapView> {
  ml.MapLibreMapController? _controller;
  bool _styleLoaded = false;
  bool _timedOut = false;
  bool _fitted = false;
  Timer? _timer;

  /// Ultima operazione su MapLibre messa in coda: ne gira una alla volta.
  Future<void> _pending = Future.value();

  @override
  void initState() {
    super.initState();
    _timer = Timer(mapStyleTimeout, () {
      if (mounted && !_styleLoaded) setState(() => _timedOut = true);
    });
  }

  @override
  void didUpdateWidget(_TripMapView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!listEquals(oldWidget.spec.stops, widget.spec.stops)) {
      _enqueue(_updateData);
    }
    if (oldWidget.spec.fitRequest != widget.spec.fitRequest) {
      _enqueue(_fitAll);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller?.onFeatureTapped.remove(_onFeatureTapped);
    super.dispose();
  }

  /// Accoda [op] dopo quelle già in corso. Ogni operazione legge la spec
  /// *attuale*, quindi vince sempre l'ultima.
  void _enqueue(Future<void> Function() op) {
    _pending = _pending.then((_) => op());
  }

  /// Crea sorgenti e layer (la linea sotto, i segnaposto sopra) e inquadra
  /// le tappe. Va rifatto a ogni (ri)caricamento dello stile.
  /// Non lancia mai eccezioni: la mappa può sparire o lo stile non essere pronto.
  Future<void> _initLayers() async {
    try {
      final controller = _controller;
      if (!mounted || controller == null || !_styleLoaded) return;
      final spec = widget.spec;
      await controller.addGeoJsonSource(_routeSource, routeGeoJson(spec.stops));
      await controller.addLineLayer(
        _routeSource,
        _routeLayer,
        ml.LineLayerProperties(
          lineColor: hexColor(spec.lineColor),
          lineWidth: 3,
          lineDasharray: const [2, 1.5],
          lineCap: 'round',
        ),
        enableInteraction: false,
      );
      await controller.addGeoJsonSource(_stopsSource, stopsGeoJson(spec.stops));
      await controller.addCircleLayer(
        _stopsSource,
        _circlesLayer,
        const ml.CircleLayerProperties(
          circleRadius: 13,
          circleColor: ['get', 'color'],
          circleStrokeWidth: 3,
          circleStrokeColor: '#FFFFFF',
        ),
      );
      await controller.addSymbolLayer(
        _stopsSource,
        _numbersLayer,
        const ml.SymbolLayerProperties(
          textField: ['get', 'number'],
          textSize: 13,
          textColor: '#FFFFFF',
          textFont: ['Noto Sans Bold'],
          textAllowOverlap: true,
          textIgnorePlacement: true,
        ),
        enableInteraction: false,
      );
      if (!_fitted) {
        _fitted = true;
        await _fitAll();
      }
    } catch (_) {
      // Ignoro: al prossimo cambio di tappe si riprova ad aggiornare.
    }
  }

  /// Aggiorna i dati delle due sorgenti con le tappe attuali.
  Future<void> _updateData() async {
    try {
      final controller = _controller;
      if (!mounted || controller == null || !_styleLoaded) return;
      final stops = widget.spec.stops;
      await controller.setGeoJsonSource(_routeSource, routeGeoJson(stops));
      await controller.setGeoJsonSource(_stopsSource, stopsGeoJson(stops));
    } catch (_) {
      // Ignoro: la mappa resta com'è.
    }
  }

  Future<void> _fitAll() async {
    try {
      final controller = _controller;
      if (!mounted || controller == null || !_styleLoaded) return;
      final bounds = boundsOf([for (final s in widget.spec.stops) s.position]);
      if (bounds == null) return;
      final sw = bounds.southWest, ne = bounds.northEast;
      if (sw == ne) {
        await controller.moveCamera(
          ml.CameraUpdate.newLatLngZoom(ml.LatLng(sw.lat, sw.lng), 10),
        );
      } else {
        await controller.moveCamera(
          ml.CameraUpdate.newLatLngBounds(
            ml.LatLngBounds(
              southwest: ml.LatLng(sw.lat, sw.lng),
              northeast: ml.LatLng(ne.lat, ne.lng),
            ),
            left: 60,
            top: 60,
            right: 60,
            // Spazio per le schede in basso.
            bottom: 200,
          ),
        );
      }
    } catch (_) {
      // Ignoro: la camera resta dov'è.
    }
  }

  /// Tocco su un segnaposto: la spec si legge al momento del tocco.
  void _onFeatureTapped(
    dynamic point,
    ml.LatLng coordinates,
    String id,
    String layerId,
    ml.Annotation? annotation,
  ) {
    if (layerId == _circlesLayer) widget.spec.onStopTap?.call(id);
  }

  @override
  Widget build(BuildContext context) {
    final stops = widget.spec.stops;
    final first = stops.isEmpty ? const GeoPoint(20, 0) : stops.first.position;
    return Stack(
      fit: StackFit.expand,
      children: [
        ml.MapLibreMap(
          styleString: openFreeMapStyle,
          initialCameraPosition: ml.CameraPosition(
            target: ml.LatLng(first.lat, first.lng),
            zoom: stops.isEmpty ? 1 : 6,
          ),
          onMapCreated: (controller) {
            _controller = controller;
            controller.onFeatureTapped.add(_onFeatureTapped);
          },
          onStyleLoadedCallback: () {
            _styleLoaded = true;
            _timer?.cancel();
            if (mounted) setState(() => _timedOut = false);
            _enqueue(_initLayers);
          },
          onMapClick: (point, latLng) => widget.spec.onMapTap?.call(),
          // In basso ci sono le schede, che coprirebbero l'attribuzione.
          attributionButtonPosition: ml.AttributionButtonPosition.topRight,
        ),
        if (_timedOut) const MapOfflineNotice(),
      ],
    );
  }
}
