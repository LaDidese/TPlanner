import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maplibre_gl/maplibre_gl.dart' as ml;
import 'package:material_ui/material_ui.dart';

import 'app_map.dart'
    show
        MapOfflineNotice,
        mapStyleTimeout,
        normalizeLongitude,
        openFreeMapStyle;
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
    required this.textColor,
  });

  final String id;
  final int number;
  final GeoPoint position;
  final Color color;

  /// Colore del numero scritto sul segnaposto: deve contrastare con [color].
  final Color textColor;

  @override
  bool operator ==(Object other) =>
      other is TripMapStop &&
      other.id == id &&
      other.number == number &&
      other.position == position &&
      other.color == color &&
      other.textColor == textColor;

  @override
  int get hashCode => Object.hash(id, number, position, color, textColor);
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

/// Porta ogni longitudine entro 180° da quella del punto precedente (sommando
/// o togliendo 360), così un percorso che attraversa l'antimeridiano resta
/// continuo (es. Tokyo 139.7 -> Honolulu -157.9 diventa 202.1). Il primo
/// punto non cambia.
List<GeoPoint> unwrapLongitudes(List<GeoPoint> points) {
  final result = <GeoPoint>[];
  for (final p in points) {
    if (result.isEmpty) {
      result.add(p);
      continue;
    }
    var lng = p.lng;
    final prev = result.last.lng;
    while (lng - prev > 180) {
      lng -= 360;
    }
    while (lng - prev < -180) {
      lng += 360;
    }
    result.add(lng == p.lng ? p : GeoPoint(p.lat, lng));
  }
  return result;
}

/// Dove puntare la camera.
sealed class CameraTarget {
  const CameraTarget();
}

/// Un punto con zoom da città (tappe uguali o quasi sovrapposte).
class CameraOnPoint extends CameraTarget {
  const CameraOnPoint(this.center, this.zoom);
  final GeoPoint center;
  final double zoom;
}

/// Un riquadro da inquadrare (longitudini già srotolate: può superare 180).
class CameraOnBounds extends CameraTarget {
  const CameraOnBounds(this.southWest, this.northEast);
  final GeoPoint southWest;
  final GeoPoint northEast;
}

/// Sotto questa estensione (in gradi, su entrambi gli assi) le tappe sono
/// "vicinissime": inquadrarle con il riquadro zoomerebbe a 18-20.
const _closeSpanDegrees = 0.02;

/// Come inquadrare [points]: null se vuota; un punto con zoom 10 se sono
/// tutti vicinissimi; altrimenti il riquadro (dopo [unwrapLongitudes]).
CameraTarget? cameraTargetOf(List<GeoPoint> points) {
  final bounds = boundsOf(unwrapLongitudes(points));
  if (bounds == null) return null;
  final sw = bounds.southWest, ne = bounds.northEast;
  if (ne.lat - sw.lat < _closeSpanDegrees &&
      ne.lng - sw.lng < _closeSpanDegrees) {
    return CameraOnPoint(
      GeoPoint((sw.lat + ne.lat) / 2, (sw.lng + ne.lng) / 2),
      10,
    );
  }
  return CameraOnBounds(sw, ne);
}

/// Margini dell'inquadratura dentro la mappa (pixel logici): in basso c'è
/// più spazio per le schede.
const tripMapFitPadding = EdgeInsets.fromLTRB(60, 60, 60, 200);

/// Lato di una tile di MapLibre in pixel logici: a zoom z il mondo è largo
/// 512 * 2^z pixel.
const _tileSize = 512.0;

/// Zoom minimo e massimo dell'inquadratura.
const _minFitZoom = 0.0;
const _maxFitZoom = 16.0;

/// Latitudine massima di Web Mercator (oltre, la proiezione va all'infinito).
const _maxMercatorLat = 85.0511287798;

/// x di Web Mercator in [0, 1] per giro di mondo (oltre 1 se la longitudine
/// è srotolata oltre 180).
double _mercX(double lng) => (lng + 180) / 360;

/// y di Web Mercator in [0, 1]: 0 al bordo nord, 1 al bordo sud.
double _mercY(double lat) {
  final phi = lat.clamp(-_maxMercatorLat, _maxMercatorLat) * math.pi / 180;
  return (1 - math.log(math.tan(math.pi / 4 + phi / 2)) / math.pi) / 2;
}

double _latOfMercY(double y) {
  final n = math.pi * (1 - 2 * y);
  return math.atan((math.exp(n) - math.exp(-n)) / 2) * 180 / math.pi;
}

/// Centro e zoom con cui la camera mostra [target] dentro [viewport] (in
/// pixel logici) lasciando liberi i margini [padding].
///
/// Non usiamo LatLngBounds di MapLibre perché il costruttore di LatLng in
/// Dart riporta la longitudine tra -180 e 180: un riquadro srotolato come
/// Tokyo-Honolulu (139.7..202.1) diventerebbe 139.7..-157.9 e la camera
/// inquadrerebbe il giro del mondo dalla parte sbagliata.
///
/// Calcolo, in Web Mercator con tile da 512 pixel:
/// - zoom = min(log2(largh. libera / (512 * dx)), log2(alt. libera / (512 * dy)))
///   con dx, dy l'estensione del riquadro come frazione del mondo, limitato
///   tra 0 e 16;
/// - centro = punto medio in Mercatore, spostato di metà della differenza
///   tra i margini opposti, così il riquadro sta al centro dell'area libera.
///
/// Null se non c'è niente da inquadrare o il viewport è troppo piccolo.
CameraOnPoint? fitCamera(
  CameraTarget? target,
  Size viewport,
  EdgeInsets padding,
) {
  final availW = viewport.width - padding.horizontal;
  final availH = viewport.height - padding.vertical;
  if (availW <= 0 || availH <= 0) return null;
  switch (target) {
    case null:
      return null;
    case CameraOnPoint(:final center, :final zoom):
      return CameraOnPoint(
        GeoPoint(center.lat, normalizeLongitude(center.lng)),
        zoom,
      );
    case CameraOnBounds(:final southWest, :final northEast):
      final x0 = _mercX(southWest.lng), x1 = _mercX(northEast.lng);
      // y cresce verso sud: il nord del riquadro ha la y più piccola.
      final y0 = _mercY(northEast.lat), y1 = _mercY(southWest.lat);
      final dx = x1 - x0, dy = y1 - y0;
      final zoomX = dx > 0
          ? math.log(availW / (_tileSize * dx)) / math.ln2
          : double.infinity;
      final zoomY = dy > 0
          ? math.log(availH / (_tileSize * dy)) / math.ln2
          : double.infinity;
      final zoom = math.min(zoomX, zoomY).clamp(_minFitZoom, _maxFitZoom);
      final world = _tileSize * math.pow(2, zoom);
      // Il centro dell'area libera è spostato rispetto al centro della
      // mappa di ((left - right) / 2, (top - bottom) / 2) pixel: sposto la
      // camera al contrario, così il riquadro finisce in mezzo all'area.
      final cx = (x0 + x1) / 2 - (padding.left - padding.right) / 2 / world;
      final cy = (y0 + y1) / 2 - (padding.top - padding.bottom) / 2 / world;
      return CameraOnPoint(
        GeoPoint(
          _latOfMercY(cy.clamp(0.0, 1.0)),
          normalizeLongitude(cx * 360 - 180),
        ),
        zoom,
      );
  }
}

/// Le tappe come GeoJSON di punti: ogni feature ha come `id` quello della
/// tappa e come proprietà id, numero (testo), colore e colore del testo
/// ("#rrggbb"). Le coordinate restano quelle vere: MapLibre ripete il mondo.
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
          'textColor': hexColor(s.textColor),
        },
      },
  ],
};

/// Il percorso come GeoJSON: una LineString `[lng, lat]` nell'ordine dato
/// (longitudini srotolate, vedi [unwrapLongitudes]), oppure nessuna feature
/// con meno di due tappe.
Map<String, dynamic> routeGeoJson(List<TripMapStop> stops) {
  final points = unwrapLongitudes([for (final s in stops) s.position]);
  return {
    'type': 'FeatureCollection',
    'features': [
      if (stops.length >= 2)
        {
          'type': 'Feature',
          'geometry': {
            'type': 'LineString',
            'coordinates': [
              for (final p in points) [p.lng, p.lat],
            ],
          },
          'properties': <String, dynamic>{},
        },
    ],
  };
}

const _routeSource = 'trip-route';
const _stopsSource = 'trip-stops';
const _routeCasingLayer = 'trip-route-casing';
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

  /// Dimensione della mappa in pixel logici, letta dal LayoutBuilder.
  Size? _viewport;

  /// Sorgenti e layer creati con successo sullo stile attuale.
  bool _layersReady = false;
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
    if (oldWidget.spec.lineColor != widget.spec.lineColor) {
      _enqueue(_updateLineColor);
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
      _layersReady = false;
      await controller.addGeoJsonSource(_routeSource, routeGeoJson(spec.stops));
      // Bordo bianco sotto la linea tratteggiata: si legge sulla base chiara
      // anche con il tema scuro.
      await controller.addLineLayer(
        _routeSource,
        _routeCasingLayer,
        const ml.LineLayerProperties(
          lineColor: '#FFFFFF',
          lineWidth: 6,
          lineCap: 'round',
        ),
        enableInteraction: false,
      );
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
          textColor: ['get', 'textColor'],
          textFont: ['Noto Sans Bold'],
          textAllowOverlap: true,
          textIgnorePlacement: true,
        ),
        enableInteraction: false,
      );
      _layersReady = true;
      if (!_fitted) {
        _fitted = true;
        await _fitAll();
      }
    } catch (_) {
      // Ignoro: se l'inizializzazione fallisce, il prossimo aggiornamento dei
      // dati (vedi _updateData) riprova a creare sorgenti e layer.
    }
  }

  /// Aggiorna i dati delle due sorgenti con le tappe attuali.
  Future<void> _updateData() async {
    try {
      final controller = _controller;
      if (!mounted || controller == null || !_styleLoaded) return;
      if (!_layersReady) {
        // Sorgenti mai create (init fallita): le creo ora.
        await _initLayers();
        return;
      }
      final stops = widget.spec.stops;
      await controller.setGeoJsonSource(_routeSource, routeGeoJson(stops));
      await controller.setGeoJsonSource(_stopsSource, stopsGeoJson(stops));
    } catch (_) {
      // Ignoro: la mappa resta com'è.
    }
  }

  /// Inquadra tutte le tappe. Serve la dimensione della mappa: se non la
  /// conosco ancora, non faccio nulla.
  Future<void> _fitAll() async {
    try {
      final controller = _controller;
      final viewport = _viewport;
      if (!mounted || controller == null || !_styleLoaded) return;
      if (viewport == null || viewport.isEmpty) return;
      final camera = fitCamera(
        cameraTargetOf([for (final s in widget.spec.stops) s.position]),
        viewport,
        tripMapFitPadding,
      );
      if (camera == null) return;
      await controller.moveCamera(
        ml.CameraUpdate.newLatLngZoom(
          ml.LatLng(camera.center.lat, camera.center.lng),
          camera.zoom,
        ),
      );
    } catch (_) {
      // Ignoro: la camera resta dov'è.
    }
  }

  /// Cambia il colore della linea tratteggiata (es. passaggio a tema scuro
  /// con la mappa aperta).
  Future<void> _updateLineColor() async {
    try {
      final controller = _controller;
      if (!mounted || controller == null || !_styleLoaded || !_layersReady) {
        return;
      }
      // setLayerProperties invia anche i campi null (tornano al valore
      // predefinito): ripeto tutte le proprietà con cui la linea è creata.
      await controller.setLayerProperties(
        _routeLayer,
        ml.LineLayerProperties(
          lineColor: hexColor(widget.spec.lineColor),
          lineWidth: 3,
          lineDasharray: const [2, 1.5],
          lineCap: 'round',
        ),
      );
    } catch (_) {
      // Ignoro: la linea resta del colore di prima.
    }
  }

  /// Tocco su un segnaposto: la spec si legge al momento del tocco.
  void _onFeatureTapped(
    math.Point<double> point,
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
    return LayoutBuilder(
      builder: (context, constraints) {
        // Senza limiti la dimensione non è nota: niente inquadratura.
        _viewport = constraints.hasBoundedWidth && constraints.hasBoundedHeight
            ? constraints.biggest
            : null;
        return _buildMap(first, stops.isEmpty);
      },
    );
  }

  Widget _buildMap(GeoPoint first, bool noStops) {
    return Stack(
      fit: StackFit.expand,
      children: [
        ml.MapLibreMap(
          styleString: openFreeMapStyle,
          initialCameraPosition: ml.CameraPosition(
            target: ml.LatLng(first.lat, first.lng),
            zoom: noStops ? 1 : 6,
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
