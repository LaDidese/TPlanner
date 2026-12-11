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
      ),
      TripMapStop(
        id: 'b',
        number: 3,
        position: tokyo,
        color: Color(0xFF00FF00),
      ),
    ]);
    final features = json['features'] as List;
    expect(json['type'], 'FeatureCollection');
    expect(features, hasLength(2));
    final first = features.first as Map<String, dynamic>;
    expect(first['geometry']['coordinates'], [140.87, 38.27]);
    expect(first['id'], 'a');
    expect(first['properties'], {'id': 'a', 'number': '1', 'color': '#ff0000'});
  });

  test('routeGeoJson: LineString [lng, lat] in ordine', () {
    final json = routeGeoJson(const [
      TripMapStop(
        id: 'a',
        number: 1,
        position: sendai,
        color: Color(0xFF000000),
      ),
      TripMapStop(
        id: 'b',
        number: 2,
        position: tokyo,
        color: Color(0xFF000000),
      ),
      TripMapStop(
        id: 'c',
        number: 3,
        position: aomori,
        color: Color(0xFF000000),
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
    );
    const b = TripMapStop(
      id: 'a',
      number: 1,
      position: sendai,
      color: Color(0xFFFF0000),
    );
    expect(a, b);
    expect(a.hashCode, b.hashCode);
  });
}
