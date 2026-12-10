import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/core/map/geo_point.dart';

/// Inquadratura iniziale di "Scegli sulla mappa".
///
/// - [current] (posizione già scelta): ci si centra, zoom 12;
/// - altrimenti la tappa con posizione il cui arrivo è più vicino ad
///   [arrival] (o la prima con posizione se [arrival] è null), zoom 10;
/// - altrimenti il mondo intero, zoom 1.
({GeoPoint center, double zoom}) initialPickerCamera({
  GeoPoint? current,
  DateTime? arrival,
  required List<Stop> stops,
}) {
  if (current != null) return (center: current, zoom: 12);

  // Tengo solo le tappe che hanno una posizione.
  final located = stops.where((s) => s.position != null).toList();
  if (located.isNotEmpty) {
    var best = located.first;
    if (arrival != null) {
      // Cerco la tappa con la differenza di tempo minore (come un min in C).
      Duration distance(Stop s) => s.arrivalDate.difference(arrival).abs();
      for (final s in located) {
        if (distance(s) < distance(best)) best = s;
      }
    }
    return (center: best.position!, zoom: 10);
  }
  return (center: const GeoPoint(20, 0), zoom: 1);
}
