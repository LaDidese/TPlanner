import 'package:flutter_test/flutter_test.dart';

import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/core/map/geo_point.dart';
import 'package:tplanner/features/itinerary/data/stop_location.dart';

Stop _stop(String id, int day, {GeoPoint? at}) => Stop(
  id: id,
  createdAt: DateTime(2027),
  updatedAt: DateTime(2027),
  tripId: 't',
  name: id,
  arrivalDate: DateTime(2027, 5, day),
  departureDate: DateTime(2027, 5, day + 1),
  notes: '',
  lat: at?.lat,
  lng: at?.lng,
);

void main() {
  test('posizione attuale: zoom 12', () {
    final camera = initialPickerCamera(
      current: const GeoPoint(43.7, 11.2),
      stops: [_stop('a', 13, at: const GeoPoint(1, 1))],
    );
    expect(camera.center, const GeoPoint(43.7, 11.2));
    expect(camera.zoom, 12);
  });

  test('tappa più vicina nel tempo: zoom 10', () {
    final stops = [
      _stop('a', 13, at: const GeoPoint(1, 1)),
      _stop('b', 15), // senza posizione: va saltata
      _stop('c', 20, at: const GeoPoint(3, 3)),
    ];
    final camera = initialPickerCamera(
      arrival: DateTime(2027, 5, 19),
      stops: stops,
    );
    expect(camera.center, const GeoPoint(3, 3));
    expect(camera.zoom, 10);
  });

  test('senza data di arrivo: la prima tappa con posizione', () {
    final camera = initialPickerCamera(
      stops: [
        _stop('b', 15),
        _stop('a', 16, at: const GeoPoint(2, 2)),
      ],
    );
    expect(camera.center, const GeoPoint(2, 2));
    expect(camera.zoom, 10);
  });

  test('nessuna posizione: mondo, zoom 1', () {
    final camera = initialPickerCamera(stops: [_stop('a', 13)]);
    expect(camera.center, const GeoPoint(20, 0));
    expect(camera.zoom, 1);
  });
}
