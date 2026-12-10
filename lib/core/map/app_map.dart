import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maplibre_gl/maplibre_gl.dart' as ml;
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/l10n/app_localizations.dart';

import 'geo_point.dart';

/// Stile della mappa: tile vettoriali gratuite di OpenFreeMap.
const openFreeMapStyle = 'https://tiles.openfreemap.org/styles/liberty';

/// Riporta una longitudine in [-180, 180): 190 -> -170, 180 -> -180.
/// MapLibre può dare valori fuori range se la mappa è stata scorsa
/// oltre l'antimeridiano.
double normalizeLongitude(double lng) => ((lng + 180) % 360 + 360) % 360 - 180;

/// Tutto ciò che serve a disegnare la mappa, senza tipi di MapLibre.
///
/// Il resto dell'app parla solo con questa classe: così MapLibre resta
/// confinato in questo file e nei test si può sostituire con una mappa finta.
class AppMapSpec {
  const AppMapSpec({
    required this.center,
    required this.zoom,
    this.marker,
    this.onTap,
    this.interactive = true,
  });

  /// Centro dell'inquadratura iniziale.
  final GeoPoint center;

  /// Zoom iniziale (1 = mondo intero, 12 = città).
  final double zoom;

  /// Segnaposto da mostrare, se c'è.
  final GeoPoint? marker;

  /// Chiamata quando l'utente tocca la mappa.
  final ValueChanged<GeoPoint>? onTap;

  /// Se false, la mappa è solo da guardare: niente spostamenti né zoom.
  final bool interactive;
}

/// Una funzione che costruisce il widget della mappa (un "puntatore a
/// funzione" come in C).
typedef AppMapBuilder = Widget Function(BuildContext context, AppMapSpec spec);

/// La mappa usata dall'app. I test la sovrascrivono con una mappa finta.
final appMapProvider = Provider<AppMapBuilder>((ref) => _maplibreMap);

Widget _maplibreMap(BuildContext context, AppMapSpec spec) =>
    _MapLibreView(spec: spec);

/// Mappa vera, basata su MapLibre.
class _MapLibreView extends StatefulWidget {
  const _MapLibreView({required this.spec});

  final AppMapSpec spec;

  @override
  State<_MapLibreView> createState() => _MapLibreViewState();
}

class _MapLibreViewState extends State<_MapLibreView> {
  /// Dopo quanto tempo senza stile si considera la mappa non disponibile.
  static const _styleTimeout = Duration(seconds: 8);

  ml.MapLibreMapController? _controller;
  ml.Circle? _circle;
  bool _styleLoaded = false;
  bool _timedOut = false;
  Timer? _timer;

  /// Ultimo aggiornamento del segnaposto messo in coda.
  Future<void> _pending = Future.value();

  @override
  void initState() {
    super.initState();
    _timer = Timer(_styleTimeout, () {
      if (mounted && !_styleLoaded) setState(() => _timedOut = true);
    });
  }

  @override
  void didUpdateWidget(_MapLibreView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.spec.marker != widget.spec.marker) _syncMarker();
    if (oldWidget.spec.center != widget.spec.center ||
        oldWidget.spec.zoom != widget.spec.zoom) {
      _moveCamera();
    }
  }

  /// Sposta la camera sul nuovo centro: `initialCameraPosition` vale solo
  /// alla creazione. Non lancia mai eccezioni (mappa già distrutta).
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

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  /// Accoda l'aggiornamento del segnaposto dopo quelli già in corso.
  ///
  /// Le chiamate a MapLibre sono asincrone: se due partissero insieme
  /// potrebbero aggiungere due cerchi. Con la coda ne gira una alla volta,
  /// e ogni giro legge il segnaposto *attuale*, quindi vince sempre l'ultimo.
  void _syncMarker() {
    _pending = _pending.then((_) => _doSyncMarker());
  }

  /// Disegna il segnaposto come cerchio: tolgo il vecchio, aggiungo il nuovo.
  /// Non lancia mai eccezioni: la mappa può sparire (MAP_DISPOSED) o lo
  /// stile non essere pronto, e il segnaposto non vale un errore non gestito.
  Future<void> _doSyncMarker() async {
    try {
      final controller = _controller;
      if (!mounted || controller == null || !_styleLoaded) return;
      final old = _circle;
      _circle = null;
      if (old != null) await controller.removeCircle(old);
      final marker = widget.spec.marker;
      if (marker == null || !mounted) return;
      final primary = Theme.of(context).colorScheme.primary;
      final circle = await controller.addCircle(
        ml.CircleOptions(
          geometry: ml.LatLng(marker.lat, marker.lng),
          circleRadius: 8,
          circleColor: _hex(primary),
          circleStrokeWidth: 2,
          circleStrokeColor: '#FFFFFF',
        ),
      );
      _circle = circle;
    } catch (_) {
      // Ignoro: al prossimo cambio di segnaposto si riprova.
    }
  }

  /// Colore Flutter -> stringa "#RRGGBB" come la vuole MapLibre.
  String _hex(Color c) {
    int channel(double v) => (v * 255).round() & 0xFF;
    final rgb = (channel(c.r) << 16) | (channel(c.g) << 8) | channel(c.b);
    return '#${rgb.toRadixString(16).padLeft(6, '0')}';
  }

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
          onMapCreated: (controller) => _controller = controller,
          onStyleLoadedCallback: () {
            _styleLoaded = true;
            // Dopo un (ri)caricamento dello stile i vecchi cerchi non esistono più.
            _circle = null;
            _timer?.cancel();
            if (mounted) setState(() => _timedOut = false);
            _syncMarker();
          },
          // Leggo onTap al momento del tocco: la spec può essere cambiata.
          onMapClick: spec.onTap == null
              ? null
              : (point, latLng) => widget.spec.onTap?.call(
                  GeoPoint(
                    latLng.latitude,
                    normalizeLongitude(latLng.longitude),
                  ),
                ),
          scrollGesturesEnabled: spec.interactive,
          zoomGesturesEnabled: spec.interactive,
          rotateGesturesEnabled: spec.interactive,
          tiltGesturesEnabled: spec.interactive,
          // L'attribuzione di MapLibre/OpenFreeMap resta visibile.
          attributionButtonPosition: ml.AttributionButtonPosition.bottomRight,
        ),
        if (_timedOut)
          Container(
            color: Theme.of(context).colorScheme.surface,
            alignment: Alignment.center,
            child: Text(AppLocalizations.of(context).mapUnavailableOffline),
          ),
      ],
    );
  }
}
