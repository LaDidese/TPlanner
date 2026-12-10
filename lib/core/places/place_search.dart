import 'dart:async';
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../map/geo_point.dart';
import 'nominatim_place_search.dart';
import 'photon_place_search.dart';

/// Lingua del telefono come codice ISO a due lettere (es. `it`).
/// Un Provider è un "valore condiviso": i test lo sostituiscono con
/// un valore fisso (override) invece di leggere il telefono vero.
final deviceLanguageProvider = Provider<String>(
  (ref) => PlatformDispatcher.instance.locale.languageCode,
);

/// Un luogo trovato dalla ricerca.
class Place {
  const Place({
    required this.name,
    required this.detail,
    required this.position,
  });

  /// Es. "Sendai".
  final String name;

  /// Es. "Miyagi Prefecture, Japan" (stato e paese, se presenti).
  final String detail;

  final GeoPoint position;
}

/// Contratto di una ricerca di luoghi. Come un'interfaccia in C fatta di
/// puntatori a funzione: chi la usa non sa se dietro c'è Photon o Nominatim.
abstract interface class PlaceSearch {
  Future<List<Place>> search(String text);
}

/// Ogni errore della ricerca (rete, HTTP diverso da 200, JSON inatteso)
/// diventa questa eccezione, così il chiamante ne gestisce una sola.
class PlaceSearchException implements Exception {
  const PlaceSearchException(this.message);

  final String message;

  @override
  String toString() => 'PlaceSearchException: $message';
}

/// Tempo massimo di attesa di una richiesta di ricerca.
const placeSearchTimeout = Duration(seconds: 10);

/// Esegue [request] con un tempo massimo e trasforma ogni errore
/// (timeout, rete, HTTP, JSON inatteso) in [PlaceSearchException].
/// Condivisa da Photon e Nominatim per non ripetere lo stesso codice.
Future<T> runPlaceRequest<T>(
  Duration timeout,
  Future<T> Function() request,
) async {
  try {
    // `.timeout` fa fallire il Future se non finisce in tempo.
    return await request().timeout(timeout);
  } on PlaceSearchException {
    rethrow;
  } on TimeoutException {
    throw PlaceSearchException('nessuna risposta entro ${timeout.inSeconds} s');
  } catch (e) {
    // ClientException, SocketException, FormatException, errori di tipo...
    throw PlaceSearchException('$e');
  }
}

/// La ricerca usata dall'app mentre si scrive: Photon, nella lingua del
/// telefono. Il client HTTP si chiude quando il provider viene eliminato.
final placeSearchProvider = Provider<PlaceSearch>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return PhotonPlaceSearch(client, language: ref.watch(deviceLanguageProvider));
});

/// La ricerca "esplicita" (solo al tocco di "Cerca «…»"): Nominatim,
/// nella lingua del telefono.
final explicitPlaceSearchProvider = Provider<PlaceSearch>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return NominatimPlaceSearch(
    client,
    language: ref.watch(deviceLanguageProvider),
  );
});
