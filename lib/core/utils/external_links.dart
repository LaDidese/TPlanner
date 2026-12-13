import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

/// Apre un indirizzo fuori dall'app; true se è stato aperto.
typedef ExternalLinkOpener = Future<bool> Function(Uri uri);

/// Apre i link nell'app esterna (Safari, Mappe). I test lo sostituiscono
/// per registrare gli indirizzi senza aprire nulla.
final externalLinkProvider = Provider<ExternalLinkOpener>(
  (ref) =>
      (uri) => launchUrl(uri, mode: LaunchMode.externalApplication),
);

/// Radar meteo di Windy centrato sulla coordinata (zoom 7).
Uri windyUri(double lat, double lng) =>
    Uri.parse('https://www.windy.com/?radar,$lat,$lng,7');

/// Indicazioni stradali verso [place] con Mappe di Apple.
Uri appleMapsDirectionsUri(String place) =>
    Uri.parse('https://maps.apple.com/?daddr=${Uri.encodeComponent(place)}');
