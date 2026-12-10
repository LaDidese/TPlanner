import 'dart:convert';

import 'package:http/http.dart' as http;

import '../app_info.dart';
import '../map/geo_point.dart';
import 'place_search.dart';

/// Ricerca di luoghi con Nominatim (https://nominatim.openstreetmap.org).
/// Più completa di Photon e capisce l'italiano, ma le regole d'uso sono
/// severe: va chiamata solo al tocco di "Cerca «…»", mai mentre si scrive,
/// e al massimo una richiesta al secondo.
class NominatimPlaceSearch implements PlaceSearch {
  NominatimPlaceSearch(
    this._client, {
    required this.language,
    this.timeout = placeSearchTimeout,
  });

  final http.Client _client;

  /// Codice ISO a due lettere della lingua del telefono.
  final String language;

  /// Tempo massimo di attesa (iniettabile per i test).
  final Duration timeout;

  @override
  Future<List<Place>> search(String text) {
    final uri = Uri.https('nominatim.openstreetmap.org', '/search', {
      'q': text,
      'format': 'jsonv2',
      'limit': '5',
      'addressdetails': '1',
      'accept-language': language,
    });

    return runPlaceRequest(timeout, () async {
      final response = await _client.get(
        uri,
        headers: {'User-Agent': appUserAgent},
      );
      if (response.statusCode != 200) {
        throw PlaceSearchException('HTTP ${response.statusCode}');
      }
      // Il corpo è UTF-8 (accenti): lo decodifichiamo dai byte.
      final json = jsonDecode(utf8.decode(response.bodyBytes));
      return [
        for (final item in json as List)
          ?_toPlace(item as Map<String, dynamic>),
      ];
    });
  }

  /// Converte un risultato in [Place]; null se manca nome o posizione.
  Place? _toPlace(Map<String, dynamic> item) {
    // Se `name` è vuoto, la prima parte di `display_name` ("Roma, Lazio...").
    var name = (item['name'] as String?)?.trim() ?? '';
    if (name.isEmpty) {
      name = ((item['display_name'] as String?) ?? '').split(',').first.trim();
    }
    if (name.isEmpty) return null;

    // In questo JSON lat e lon sono stringhe ("48.13...").
    final lat = double.tryParse('${item['lat']}');
    final lon = double.tryParse('${item['lon']}');
    if (lat == null || lon == null) return null;

    final address = (item['address'] as Map<String, dynamic>?) ?? const {};
    final detail = [
      address['state'],
      address['country'],
    ].whereType<String>().where((s) => s.isNotEmpty).join(', ');

    return Place(name: name, detail: detail, position: GeoPoint(lat, lon));
  }
}
