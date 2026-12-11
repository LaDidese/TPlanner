import 'dart:math' as math;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tplanner/core/map/geo_point.dart';
import 'package:tplanner/core/map/map_colors.dart';
import 'package:tplanner/core/map/trip_map.dart';

void main() {
  const sendai = GeoPoint(38.27, 140.87);
  const tokyo = GeoPoint(35.68, 139.69);
  const aomori = GeoPoint(40.82, 140.74);

  test('boundsOf: lista vuota -> null', () {
    expect(boundsOf(const []), isNull);
  });

  test('boundsOf: riquadro che contiene tutti i punti', () {
    final b = boundsOf(const [sendai, tokyo, aomori])!;
    expect(b.southWest, const GeoPoint(35.68, 139.69));
    expect(b.northEast, const GeoPoint(40.82, 140.87));
  });

  test('stopsGeoJson: una feature per tappa', () {
    final json = stopsGeoJson(const [
      TripMapStop(
        id: 'a',
        number: 1,
        position: sendai,
        color: Color(0xFFFF0000),
        textColor: Color(0xFFFFFFFF),
      ),
      TripMapStop(
        id: 'b',
        number: 3,
        position: tokyo,
        color: Color(0xFF00FF00),
        textColor: Color(0xFFFFFFFF),
      ),
    ]);
    final features = json['features'] as List;
    expect(json['type'], 'FeatureCollection');
    expect(features, hasLength(2));
    final first = features.first as Map<String, dynamic>;
    expect(first['geometry']['coordinates'], [140.87, 38.27]);
    expect(first['id'], 'a');
    expect(first['properties'], {
      'id': 'a',
      'number': '1',
      'color': '#ff0000',
      'textColor': '#ffffff',
    });
  });

  test('routeGeoJson: LineString [lng, lat] in ordine', () {
    final json = routeGeoJson(const [
      TripMapStop(
        id: 'a',
        number: 1,
        position: sendai,
        color: Color(0xFF000000),
        textColor: Color(0xFFFFFFFF),
      ),
      TripMapStop(
        id: 'b',
        number: 2,
        position: tokyo,
        color: Color(0xFF000000),
        textColor: Color(0xFFFFFFFF),
      ),
      TripMapStop(
        id: 'c',
        number: 3,
        position: aomori,
        color: Color(0xFF000000),
        textColor: Color(0xFFFFFFFF),
      ),
    ]);
    final features = json['features'] as List;
    expect(features, hasLength(1));
    final geometry = (features.single as Map)['geometry'] as Map;
    expect(geometry['type'], 'LineString');
    expect(geometry['coordinates'], [
      [140.87, 38.27],
      [139.69, 35.68],
      [140.74, 40.82],
    ]);
  });

  test('routeGeoJson: con meno di 2 tappe non ha feature', () {
    const one = TripMapStop(
      id: 'a',
      number: 1,
      position: sendai,
      color: Color(0xFF000000),
      textColor: Color(0xFFFFFFFF),
    );
    expect(routeGeoJson(const [one])['features'], isEmpty);
    expect(routeGeoJson(const [])['features'], isEmpty);
  });

  test('hexColor', () {
    expect(hexColor(const Color(0xFF0A0B0C)), '#0a0b0c');
  });

  test('TripMapStop ha uguaglianza per valore', () {
    const a = TripMapStop(
      id: 'a',
      number: 1,
      position: sendai,
      color: Color(0xFFFF0000),
      textColor: Color(0xFFFFFFFF),
    );
    const b = TripMapStop(
      id: 'a',
      number: 1,
      position: sendai,
      color: Color(0xFFFF0000),
      textColor: Color(0xFFFFFFFF),
    );
    expect(a, b);
    expect(a.hashCode, b.hashCode);
  });

  test('unwrapLongitudes: Tokyo -> Honolulu attraversa l\'antimeridiano', () {
    const honolulu = GeoPoint(21.31, -157.86);
    final r = unwrapLongitudes(const [tokyo, honolulu]);
    expect(r.first, tokyo);
    expect(r[1].lng, closeTo(202.14, 1e-9));
    expect(r[1].lat, 21.31);
    final b = boundsOf(r)!;
    expect(b.southWest.lng, closeTo(139.69, 1e-9));
    expect(b.northEast.lng, closeTo(202.14, 1e-9));
  });

  test('unwrapLongitudes: un viaggio normale non cambia', () {
    const pts = [sendai, tokyo, aomori];
    expect(unwrapLongitudes(pts), pts);
    expect(unwrapLongitudes(const []), isEmpty);
  });

  test('unwrapLongitudes: verso ovest->est', () {
    final r = unwrapLongitudes(const [GeoPoint(21.31, -157.86), tokyo]);
    expect(r[1].lng, closeTo(139.69 - 360, 1e-9));
  });

  test('routeGeoJson: usa le longitudini srotolate', () {
    final json = routeGeoJson(const [
      TripMapStop(
        id: 'a',
        number: 1,
        position: tokyo,
        color: Color(0xFF000000),
        textColor: Color(0xFFFFFFFF),
      ),
      TripMapStop(
        id: 'b',
        number: 2,
        position: GeoPoint(21.31, -157.86),
        color: Color(0xFF000000),
        textColor: Color(0xFFFFFFFF),
      ),
    ]);
    final coords =
        ((json['features'] as List).single as Map)['geometry']['coordinates']
            as List;
    expect((coords[1] as List)[0], closeTo(202.14, 1e-9));
  });

  test('cameraTargetOf: lista vuota -> null', () {
    expect(cameraTargetOf(const []), isNull);
  });

  test('cameraTargetOf: punti uguali -> zoom 10', () {
    final t = cameraTargetOf(const [tokyo, tokyo]);
    expect(t, isA<CameraOnPoint>());
    expect((t as CameraOnPoint).zoom, 10);
    expect(t.center, tokyo);
  });

  test('cameraTargetOf: punti a 0.001 gradi -> zoom 10 al centro', () {
    final t = cameraTargetOf(const [
      GeoPoint(35.680, 139.690),
      GeoPoint(35.681, 139.691),
    ]);
    expect(t, isA<CameraOnPoint>());
    final p = t as CameraOnPoint;
    expect(p.zoom, 10);
    expect(p.center.lat, closeTo(35.6805, 1e-9));
    expect(p.center.lng, closeTo(139.6905, 1e-9));
  });

  test('cameraTargetOf: Sendai-Aomori -> riquadro', () {
    final t = cameraTargetOf(const [sendai, aomori]);
    expect(t, isA<CameraOnBounds>());
  });

  test('cameraTargetOf: Tokyo-Honolulu usa il riquadro srotolato', () {
    final t = cameraTargetOf(const [tokyo, GeoPoint(21.31, -157.86)]);
    final b = t as CameraOnBounds;
    expect(b.northEast.lng, closeTo(202.14, 1e-9));
  });

  // Proiezione di Web Mercator usata nei test per controllare fitCamera:
  // x e y in [0, 1] sul mondo intero (y = 0 a nord).
  double mercX(double lng) => (lng + 180) / 360;
  double mercY(double lat) {
    final phi = lat * math.pi / 180;
    return (1 - math.log(math.tan(math.pi / 4 + phi / 2)) / math.pi) / 2;
  }

  const viewport = Size(400, 800);
  const honolulu = GeoPoint(21.31, -157.86);
  const rome = GeoPoint(41.9, 12.5);
  const paris = GeoPoint(48.86, 2.35);

  /// Dove cade [p] sullo schermo (pixel logici) con la camera [cam].
  Offset toScreen(GeoPoint p, CameraOnPoint cam, Size size) {
    final world = 512 * math.pow(2, cam.zoom).toDouble();
    var dx = mercX(p.lng) - mercX(cam.center.lng);
    // Copia del mondo più vicina al centro.
    dx -= dx.roundToDouble();
    final dy = mercY(p.lat) - mercY(cam.center.lat);
    return Offset(size.width / 2 + dx * world, size.height / 2 + dy * world);
  }

  void expectInsidePadded(Offset o, Size size, EdgeInsets pad) {
    expect(o.dx, greaterThanOrEqualTo(pad.left - 0.5));
    expect(o.dx, lessThanOrEqualTo(size.width - pad.right + 0.5));
    expect(o.dy, greaterThanOrEqualTo(pad.top - 0.5));
    expect(o.dy, lessThanOrEqualTo(size.height - pad.bottom + 0.5));
  }

  test('fitCamera: nessun punto -> null', () {
    expect(fitCamera(null, viewport, tripMapFitPadding), isNull);
  });

  test('fitCamera: viewport vuoto -> null', () {
    final t = cameraTargetOf(const [sendai, aomori]);
    expect(fitCamera(t, Size.zero, tripMapFitPadding), isNull);
  });

  test('fitCamera: tappe vicinissime -> centro e zoom 10', () {
    final cam = fitCamera(
      cameraTargetOf(const [tokyo, tokyo]),
      viewport,
      tripMapFitPadding,
    )!;
    expect(cam.zoom, 10);
    expect(cam.center.lat, closeTo(tokyo.lat, 1e-9));
    expect(cam.center.lng, closeTo(tokyo.lng, 1e-9));
  });

  test('fitCamera: Tokyo-Honolulu inquadra il Pacifico', () {
    final cam = fitCamera(
      cameraTargetOf(const [tokyo, honolulu]),
      viewport,
      tripMapFitPadding,
    )!;
    // Il centro è sopra il Pacifico (circa 170.9), non dall'altra parte
    // del mondo.
    expect(cam.center.lng, closeTo(170.9, 1));
    expect(cam.zoom, inInclusiveRange(1, 5));
    expectInsidePadded(
      toScreen(tokyo, cam, viewport),
      viewport,
      tripMapFitPadding,
    );
    expectInsidePadded(
      toScreen(honolulu, cam, viewport),
      viewport,
      tripMapFitPadding,
    );
  });

  test('fitCamera: Roma-Parigi, entrambe dentro l\'area libera', () {
    final cam = fitCamera(
      cameraTargetOf(const [rome, paris]),
      viewport,
      tripMapFitPadding,
    )!;
    expect(cam.center.lng, closeTo(7.4, 0.1));
    expect(cam.zoom, inInclusiveRange(3, 8));
    final r = toScreen(rome, cam, viewport);
    final p = toScreen(paris, cam, viewport);
    expectInsidePadded(r, viewport, tripMapFitPadding);
    expectInsidePadded(p, viewport, tripMapFitPadding);
    // Lo zoom è il massimo possibile: un asse riempie l'area libera.
    final fillsW = ((r.dx - p.dx).abs() - (400 - 120)).abs() < 1;
    final fillsH = ((r.dy - p.dy).abs() - (800 - 260)).abs() < 1;
    expect(fillsW || fillsH, isTrue);
  });

  test('fitCamera: più spazio in basso sposta il centro a sud', () {
    final t = cameraTargetOf(const [rome, paris]);
    final even = fitCamera(t, viewport, const EdgeInsets.all(60))!;
    final cam = fitCamera(t, viewport, tripMapFitPadding)!;
    expect(cam.center.lat, lessThan(even.center.lat));
    // Senza differenza tra alto e basso il centro è a metà (in Mercatore).
    expect(
      mercY(even.center.lat),
      closeTo((mercY(rome.lat) + mercY(paris.lat)) / 2, 1e-9),
    );
  });
}
