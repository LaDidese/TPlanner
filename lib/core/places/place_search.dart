import 'dart:ui' show PlatformDispatcher;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../map/geo_point.dart';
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

/// La ricerca usata dall'app: Photon, nella lingua del telefono.
final placeSearchProvider = Provider<PlaceSearch>(
  (ref) => PhotonPlaceSearch(
    http.Client(),
    language: ref.watch(deviceLanguageProvider),
  ),
);
