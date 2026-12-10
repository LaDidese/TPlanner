import '../database/app_database.dart';

/// Un punto sulla Terra: latitudine e longitudine in gradi.
///
/// È come una piccola struct di C con due `double`. L'uguaglianza è per
/// valore: due punti con le stesse coordinate sono uguali.
class GeoPoint {
  const GeoPoint(this.lat, this.lng);

  final double lat;
  final double lng;

  @override
  bool operator ==(Object other) =>
      other is GeoPoint && other.lat == lat && other.lng == lng;

  @override
  int get hashCode => Object.hash(lat, lng);

  @override
  String toString() => 'GeoPoint($lat, $lng)';
}

/// Aggiunge a [Stop] (la riga del database) il getter `position`.
/// Una "extension" aggiunge metodi a una classe senza modificarla.
extension StopPosition on Stop {
  /// La posizione della tappa, o null se `lat` o `lng` mancano.
  GeoPoint? get position {
    final lat = this.lat;
    final lng = this.lng;
    if (lat == null || lng == null) return null;
    return GeoPoint(lat, lng);
  }
}
