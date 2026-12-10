import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tplanner/core/app_info.dart';
import 'package:tplanner/core/map/geo_point.dart';
import 'package:tplanner/core/places/photon_place_search.dart';
import 'package:tplanner/core/places/place_search.dart';

/// Risposta vera di Photon (salvata in un file) usata al posto della rete.
String _fixture() =>
    File('test/fixtures/photon_sendai.json').readAsStringSync();

/// Un client finto che risponde sempre con [body] e [status].
/// `MockClient` sostituisce il client vero: nessuna richiesta esce dal test.
PhotonPlaceSearch _search(
  String body, {
  int status = 200,
  String language = 'en',
}) {
  final client = MockClient(
    (request) async => http.Response(
      body,
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    ),
  );
  return PhotonPlaceSearch(client, language: language);
}

void main() {
  test('legge la risposta di Photon', () async {
    final places = await _search(_fixture()).search('Sendai');

    expect(places, hasLength(5));
    expect(places.first.name, 'Sendai');
    expect(places.first.detail, 'Miyagi Prefecture, Japan');
    // GeoJSON ha l'ordine [lon, lat]: GeoPoint vuole (lat, lng).
    expect(places.first.position, const GeoPoint(38.2677554, 140.8691498));
    expect(places.last.detail, 'Auvergne-Rhône-Alpes, France');
  });

  test('manda la richiesta giusta', () async {
    late http.Request received;
    final client = MockClient((request) async {
      received = request;
      return http.Response(_fixture(), 200);
    });

    await PhotonPlaceSearch(client, language: 'it').search('Send');

    final uri = received.url;
    expect(uri.host, 'photon.komoot.io');
    expect(uri.path, '/api/');
    expect(uri.queryParameters['q'], 'Send');
    expect(uri.queryParameters['limit'], '5');
    expect(uri.queryParameters['lang'], 'en');
    expect(uri.queryParametersAll['layer'], [
      'city',
      'locality',
      'district',
      'county',
      'state',
    ]);
    expect(received.headers['User-Agent'], appUserAgent);
  });

  test('usa la lingua del telefono se Photon la supporta', () async {
    late Uri url;
    final client = MockClient((request) async {
      url = request.url;
      return http.Response(_fixture(), 200);
    });

    await PhotonPlaceSearch(client, language: 'de').search('Send');

    expect(url.queryParameters['lang'], 'de');
  });

  test('HTTP 500 → PlaceSearchException', () async {
    expect(
      _search('errore', status: 500).search('Send'),
      throwsA(isA<PlaceSearchException>()),
    );
  });

  test('eccezione di rete → PlaceSearchException', () async {
    final client = MockClient((request) async {
      throw const SocketException('niente rete');
    });
    expect(
      PhotonPlaceSearch(client, language: 'en').search('Send'),
      throwsA(isA<PlaceSearchException>()),
    );
  });

  test('JSON senza features → PlaceSearchException', () async {
    expect(
      _search('{"type":"FeatureCollection"}').search('Send'),
      throwsA(isA<PlaceSearchException>()),
    );
    expect(
      _search('non è json').search('Send'),
      throwsA(isA<PlaceSearchException>()),
    );
  });

  test('risultato senza nome viene scartato', () async {
    final body = jsonEncode({
      'features': [
        {
          'geometry': {
            'coordinates': [1.0, 2.0],
          },
          'properties': {'country': 'Italy'},
        },
        {
          'geometry': {
            'coordinates': [3.0, 4.0],
          },
          'properties': {'name': 'Roma', 'country': 'Italy'},
        },
      ],
    });

    final places = await _search(body).search('Ro');

    expect(places, hasLength(1));
    expect(places.single.name, 'Roma');
    expect(places.single.detail, 'Italy');
  });

  test('risposta troppo lenta → PlaceSearchException', () async {
    // Questa risposta non arriva mai: scatta il timeout (breve, per il test).
    final client = MockClient((request) => Completer<http.Response>().future);
    final search = PhotonPlaceSearch(
      client,
      language: 'en',
      timeout: const Duration(milliseconds: 50),
    );

    await expectLater(
      search.search('Send'),
      throwsA(isA<PlaceSearchException>()),
    );
  });
}
