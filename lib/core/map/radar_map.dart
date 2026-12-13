import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maplibre_gl/maplibre_gl.dart' as ml;
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/l10n/app_localizations.dart';

import 'app_map.dart';
import 'geo_point.dart';
import 'map_colors.dart';
import 'radar_frame.dart';

/// Riquadro che prende il posto della mappa del radar quando non si può
/// mostrare: testo centrato su `surfaceContainer`.
class RadarUnavailableNotice extends StatelessWidget {
  const RadarUnavailableNotice({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      color: colors.surfaceContainer,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(16),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.bodyMedium
            ?.copyWith(color: colors.onSurfaceVariant),
      ),
    );
  }
}

/// Tutto ciò che serve a disegnare la mappa del radar, senza tipi di MapLibre.
class RadarMapSpec {
  const RadarMapSpec({
    required this.center,
    required this.zoom,
    required this.maxZoom,
    required this.frames,
    required this.frameIndex,
    this.onNeedsWarmUp,
  });

  /// Centro dell'inquadratura iniziale; c'è anche il pallino della tappa.
  final GeoPoint center;

  /// Zoom iniziale.
  final double zoom;

  /// Zoom massimo consentito (quello della fonte del radar).
  final double maxZoom;

  /// Fotogrammi del radar; vuoto mentre si caricano (mappa senza radar).
  final List<RadarFrame> frames;

  /// Fotogramma da mostrare (gli altri restano trasparenti).
  final int frameIndex;

  /// Chiamata quando le tessere dei fotogrammi nascosti non sono ancora
  /// scaricate: la mappa si è fermata su una zona nuova dopo un gesto
  /// dell'utente, oppure lo stile è stato (ri)caricato. La card rallenta
  /// il giro successivo ("riscaldamento").
  final VoidCallback? onNeedsWarmUp;
}

typedef RadarMapBuilder = Widget Function(
  BuildContext context,
  RadarMapSpec spec,
);

/// La mappa del radar. I test la sostituiscono con una mappa finta.
final radarMapProvider = Provider<RadarMapBuilder>((ref) => _maplibreRadar);

Widget _maplibreRadar(BuildContext context, RadarMapSpec spec) =>
    _RadarMapView(spec: spec);

const _markerSource = 'radar-stop-source';
const _markerLayer = 'radar-stop-layer';

/// Identificativo della sorgente e del layer di un fotogramma.
String _frameId(RadarFrame frame) =>
    'radar-${frame.time.millisecondsSinceEpoch}';

Map<String, dynamic> _pointGeoJson(GeoPoint p) => {
  'type': 'FeatureCollection',
  'features': [
    {
      'type': 'Feature',
      'geometry': {
        'type': 'Point',
        'coordinates': [p.lng, p.lat],
      },
      'properties': <String, dynamic>{},
    },
  ],
};

class _RadarMapView extends StatefulWidget {
  const _RadarMapView({required this.spec});

  final RadarMapSpec spec;

  @override
  State<_RadarMapView> createState() => _RadarMapViewState();
}

class _RadarMapViewState extends State<_RadarMapView> {
  ml.MapLibreMapController? _controller;
  bool _styleLoaded = false;
  bool _timedOut = false;
  Timer? _timer;

  /// Se lo spostamento in corso è stato fatto dall'utente.
  bool _userMoving = false;

  /// Fotogrammi già aggiunti alla mappa (sorgente + layer), per id.
  final Set<String> _added = {};

  /// Fotogramma oggi visibile (opacità 1), o null.
  String? _visible;

  /// Se il pallino della tappa è già sulla mappa.
  bool _markerAdded = false;
  GeoPoint? _markerAt;

  /// Coda delle chiamate a MapLibre: ne gira una alla volta, come in app_map.
  Future<void> _pending = Future.value();

  @override
  void initState() {
    super.initState();
    _timer = Timer(mapStyleTimeout, () {
      if (mounted && !_styleLoaded) setState(() => _timedOut = true);
    });
  }

  @override
  void didUpdateWidget(_RadarMapView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.spec.center != widget.spec.center) _moveCamera();
    _sync();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _moveCamera() async {
    try {
      final controller = _controller;
      if (!mounted || controller == null) return;
      final spec = widget.spec;
      await controller.moveCamera(
        ml.CameraUpdate.newLatLngZoom(
          ml.LatLng(spec.center.lat, spec.center.lng),
          spec.zoom,
        ),
      );
    } catch (_) {
      // Ignoro: la camera resta dov'è.
    }
  }

  /// Accoda un allineamento della mappa alla spec attuale.
  void _sync() {
    _pending = _pending.then((_) => _doSync());
  }

  /// Porta la mappa allo stato della spec *attuale*: pallino, un layer
  /// raster per fotogramma (aggiunti una volta sola, così le tessere non si
  /// riscaricano a ogni giro) e opacità 1 solo su quello scelto.
  /// Non lancia mai eccezioni: la mappa può sparire (MAP_DISPOSED).
  Future<void> _doSync() async {
    try {
      final controller = _controller;
      if (!mounted || controller == null || !_styleLoaded) return;
      final spec = widget.spec;

      // Pallino della tappa, sopra al radar.
      if (!_markerAdded) {
        await controller.addGeoJsonSource(
          _markerSource,
          _pointGeoJson(spec.center),
        );
        if (!mounted) return;
        final colors = Theme.of(context).colorScheme;
        await controller.addCircleLayer(
          _markerSource,
          _markerLayer,
          ml.CircleLayerProperties(
            circleRadius: 7,
            circleColor: hexColor(colors.primary),
            circleStrokeWidth: 2,
            circleStrokeColor: hexColor(colors.surface),
          ),
        );
        _markerAdded = true;
        _markerAt = spec.center;
      } else if (_markerAt != spec.center) {
        await controller.setGeoJsonSource(
          _markerSource,
          _pointGeoJson(spec.center),
        );
        _markerAt = spec.center;
      }

      // Tolgo i fotogrammi che la fonte non dà più.
      final wanted = {for (final f in spec.frames) _frameId(f): f};
      for (final id in _added.difference(wanted.keys.toSet()).toList()) {
        _added.remove(id);
        if (_visible == id) _visible = null;
        await controller.removeLayer(id);
        await controller.removeSource(id);
      }

      // Aggiungo i nuovi, trasparenti e sotto al pallino.
      final maxZoom = spec.maxZoom;
      for (final entry in wanted.entries) {
        if (_added.contains(entry.key)) continue;
        await controller.addSource(
          entry.key,
          ml.RasterSourceProperties(
            tiles: [entry.value.tileUrlTemplate],
            tileSize: 256,
            maxzoom: maxZoom,
          ),
        );
        await controller.addRasterLayer(
          entry.key,
          entry.key,
          _rasterProps(0),
          belowLayerId: _markerLayer,
        );
        _added.add(entry.key);
      }

      // Cambio fotogramma: cambia solo l'opacità di due layer.
      final index = spec.frameIndex;
      final target = index >= 0 && index < spec.frames.length
          ? _frameId(spec.frames[index])
          : null;
      if (target != _visible) {
        final old = _visible;
        if (target != null) {
          await controller.setLayerProperties(target, _rasterProps(1));
        }
        if (old != null && _added.contains(old)) {
          await controller.setLayerProperties(old, _rasterProps(0));
        }
        _visible = target;
      }
    } catch (e) {
      // Ignoro: al prossimo fotogramma si riprova.
      debugPrint('Radar: $e');
    }
  }

  /// Proprietà complete del layer (setLayerProperties manda anche i null,
  /// quindi indico sempre anche la dissolvenza: 0 = cambio netto).
  ml.RasterLayerProperties _rasterProps(double opacity) =>
      ml.RasterLayerProperties(rasterOpacity: opacity, rasterFadeDuration: 0);

  @override
  Widget build(BuildContext context) {
    final spec = widget.spec;
    return Stack(
      fit: StackFit.expand,
      children: [
        ml.MapLibreMap(
          styleString: openFreeMapStyle,
          initialCameraPosition: ml.CameraPosition(
            target: ml.LatLng(spec.center.lat, spec.center.lng),
            zoom: spec.zoom,
          ),
          minMaxZoomPreference: ml.MinMaxZoomPreference(null, spec.maxZoom),
          onMapCreated: (controller) => _controller = controller,
          onCameraMoveStarted: (reason) {
            if (reason == ml.CameraMoveReason.gesture) _userMoving = true;
          },
          onCameraIdle: () {
            if (!_userMoving) return;
            _userMoving = false;
            widget.spec.onNeedsWarmUp?.call();
          },
          onStyleLoadedCallback: () {
            _styleLoaded = true;
            // Dopo un (ri)caricamento dello stile sorgenti e layer non ci sono più.
            _added.clear();
            _visible = null;
            _markerAdded = false;
            _markerAt = null;
            _timer?.cancel();
            if (mounted) setState(() => _timedOut = false);
            _sync();
            // Layer appena ricreati: le loro tessere vanno riscaldate.
            if (mounted) widget.spec.onNeedsWarmUp?.call();
          },
          // Nella pagina che scorre la mappa riceve solo i gesti a due dita:
          // un dito fa scorrere la pagina.
          gestureRecognizers: {
            Factory<OneSequenceGestureRecognizer>(
              TwoFingerGestureRecognizer.new,
            ),
          },
          scrollGesturesEnabled: true,
          zoomGesturesEnabled: true,
          rotateGesturesEnabled: false,
          tiltGesturesEnabled: false,
          doubleClickZoomEnabled: false,
          compassEnabled: false,
          // Il pulsante (i) nativo non si potrebbe toccare (i gesti a un dito
          // vanno alla pagina): i crediti li mostra la card come testo.
          attributionEnabled: false,
        ),
        if (_timedOut)
          RadarUnavailableNotice(
            text: AppLocalizations.of(context).radarUnavailableOffline,
          ),
      ],
    );
  }
}

/// Vince l'arena dei gesti solo quando ci sono due dita sullo schermo;
/// con un dito solo si arrende e lascia scorrere la pagina.
/// Pubblico solo per i test.
class TwoFingerGestureRecognizer extends OneSequenceGestureRecognizer {
  TwoFingerGestureRecognizer() : super();

  final Set<int> _pointers = {};
  bool _accepted = false;

  @override
  void addAllowedPointer(PointerDownEvent event) {
    // La classe base inizia già a seguire il dito (startTrackingPointer).
    super.addAllowedPointer(event);
    _pointers.add(event.pointer);
    if (_pointers.length >= 2 && !_accepted) {
      _accepted = true;
      resolve(GestureDisposition.accepted);
    }
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event is PointerUpEvent || event is PointerCancelEvent) {
      _pointers.remove(event.pointer);
      stopTrackingPointer(event.pointer);
    }
  }

  @override
  void didStopTrackingLastPointer(int pointer) {
    if (!_accepted) resolve(GestureDisposition.rejected);
    _accepted = false;
    _pointers.clear();
  }

  @override
  void rejectGesture(int pointer) {
    super.rejectGesture(pointer);
    _pointers.remove(pointer);
  }

  @override
  String get debugDescription => 'two finger';
}
