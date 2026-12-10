import 'dart:convert';

import 'package:http/http.dart' as http;

import '../app_info.dart';
import '../map/geo_point.dart';
import 'place_search.dart';

/// Ricerca di luoghi con Photon (https://photon.komoot.io), basato su OSM.
/// Adatto al "cerca mentre scrivi": risponde veloce, ma capisce solo
/// alcune lingue.
class PhotonPlaceSearch implements PlaceSearch {
  PhotonPlaceSearch(this._client, {required String language})
    : _lang = _supportedLanguages.contains(language) ? language : 'en';

  /// Il server pubblico risponde 400 per le altre lingue (es. `it`).
  static const _supportedLanguages = {'en', 'de', 'fr'};

  final http.Client _client;
  final String _lang;

  @override
  Future<List<Place>> search(String text) async {
    // `queryParametersAll` permette di ripetere `layer=...` più volte.
    final uri = Uri.https('photon.komoot.io', '/api/', {
      'q': text,
      'limit': '5',
      'lang': _lang,
      'layer': ['city', 'locality', 'district', 'county', 'state'],
    });

    try {
      final response = await _client.get(
        uri,
        headers: {'User-Agent': appUserAgent},
      );
      if (response.statusCode != 200) {
        throw PlaceSearchException('HTTP ${response.statusCode}');
      }
      // Il corpo è UTF-8 (accenti): lo decodifichiamo dai byte.
      final json = jsonDecode(utf8.decode(response.bodyBytes));
      final features = (json as Map<String, dynamic>)['features'] as List;
      return [
        for (final feature in features)
          ?_toPlace(feature as Map<String, dynamic>),
      ];
    } on PlaceSearchException {
      rethrow;
    } catch (e) {
      // ClientException, SocketException, FormatException, errori di tipo...
      throw PlaceSearchException('$e');
    }
  }

  /// Converte una "feature" GeoJSON in [Place]; null se manca il nome.
  Place? _toPlace(Map<String, dynamic> feature) {
    final props = feature['properties'] as Map<String, dynamic>;
    final name = props['name'] as String?;
    if (name == null || name.trim().isEmpty) return null;

    final detail = [
      props['state'],
      props['country'],
    ].whereType<String>().where((s) => s.isNotEmpty).join(', ');

    // GeoJSON: coordinate in ordine [lon, lat].
    final coords =
        (feature['geometry'] as Map<String, dynamic>)['coordinates'] as List;
    final lon = (coords[0] as num).toDouble();
    final lat = (coords[1] as num).toDouble();
    return Place(name: name, detail: detail, position: GeoPoint(lat, lon));
  }
}
