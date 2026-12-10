import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tplanner/core/app_info.dart';
import 'package:tplanner/core/map/geo_point.dart';
import 'package:tplanner/core/places/nominatim_place_search.dart';
import 'package:tplanner/core/places/place_search.dart';

/// Risposta vera di Nominatim (salvata in un file) usata al posto della rete.
String _fixture() =>
    File('test/fixtures/nominatim_monaco.json').readAsStringSync();

/// Un client finto che risponde sempre con [body] e [status]:
/// nessuna richiesta esce dal test.
NominatimPlaceSearch _search(String body, {int status = 200}) {
  final client = MockClient(
    (request) async => http.Response.bytes(
      utf8.encode(body),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    ),
  );
  return NominatimPlaceSearch(client, language: 'it');
}

void main() {
  test('legge la risposta di Nominatim', () async {
    final places = await _search(_fixture()).search('Monaco di Baviera');

    expect(places, hasLength(1));
    expect(places.single.name, 'Monaco di Baviera');
    expect(places.single.detail, 'Baviera, Germania');
    // In questo JSON lat e lon sono stringhe, non numeri.
    expect(places.single.position, const GeoPoint(48.1371079, 11.5753822));
  });

  test('manda la richiesta giusta', () async {
    late http.Request received;
    final client = MockClient((request) async {
      received = request;
      return http.Response(_fixture(), 200);
    });

    await NominatimPlaceSearch(
      client,
      language: 'it',
    ).search('Monaco di Baviera');

    final uri = received.url;
    expect(uri.host, 'nominatim.openstreetmap.org');
    expect(uri.path, '/search');
    expect(uri.queryParameters['q'], 'Monaco di Baviera');
    expect(uri.queryParameters['format'], 'jsonv2');
    expect(uri.queryParameters['limit'], '5');
    expect(uri.queryParameters['addressdetails'], '1');
    expect(uri.queryParameters['accept-language'], 'it');
    expect(received.headers['User-Agent'], appUserAgent);
  });

  test('senza name usa la prima parte di display_name', () async {
    final body = jsonEncode([
      {
        'lat': '1.5',
        'lon': '2.5',
        'name': '',
        'display_name': 'Roma, Lazio, Italia',
        'address': {'state': 'Lazio', 'country': 'Italia'},
      },
    ]);

    final places = await _search(body).search('Roma');

    expect(places.single.name, 'Roma');
    expect(places.single.detail, 'Lazio, Italia');
    expect(places.single.position, const GeoPoint(1.5, 2.5));
  });

  test('HTTP 429 → PlaceSearchException', () async {
    expect(
      _search('troppe richieste', status: 429).search('Roma'),
      throwsA(isA<PlaceSearchException>()),
    );
  });

  test('eccezione di rete → PlaceSearchException', () async {
    final client = MockClient((request) async {
      throw const SocketException('niente rete');
    });
    expect(
      NominatimPlaceSearch(client, language: 'it').search('Roma'),
      throwsA(isA<PlaceSearchException>()),
    );
  });

  test('JSON non lista → PlaceSearchException', () async {
    expect(
      _search('{"error":"x"}').search('Roma'),
      throwsA(isA<PlaceSearchException>()),
    );
    expect(
      _search('non è json').search('Roma'),
      throwsA(isA<PlaceSearchException>()),
    );
  });

  test('risposta troppo lenta → PlaceSearchException', () async {
    // Questa risposta non arriva mai: scatta il timeout (breve, per il test).
    final client = MockClient((request) => Completer<http.Response>().future);
    final search = NominatimPlaceSearch(
      client,
      language: 'it',
      timeout: const Duration(milliseconds: 50),
    );

    await expectLater(
      search.search('Roma'),
      throwsA(isA<PlaceSearchException>()),
    );
  });
}
