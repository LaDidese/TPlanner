import 'package:material_ui/material_ui.dart';

import 'package:tplanner/core/database/app_database.dart';

/// Colore di una tappa, dalla sua posizione nell'elenco (a rotazione).
///
/// Lo usano la barra della copertura (Tappe) e i gruppi dell'Itinerario,
/// così la stessa tappa ha lo stesso colore ovunque.
/// [index] negativo o null = giorni senza tappa (grigio).
Color stopColor(ColorScheme colors, int? index) {
  if (index == null || index < 0) return colors.outline;
  final palette = [colors.primary, colors.secondary, colors.tertiary];
  return palette[index % palette.length];
}

/// Colore della tappa [stop], dalla sua posizione in [stops]: l'elenco
/// completo delle tappe del viaggio, in ordine di arrivo.
///
/// Tappe e Itinerario usano tutti e due l'elenco completo, così una tappa
/// fuori dalle date del viaggio (che nell'Itinerario non ha giorni) non
/// sposta i colori delle altre. [stop] null = senza tappa (grigio).
Color stopColorIn(ColorScheme colors, Stop? stop, List<Stop> stops) =>
    stopColor(colors, stop == null ? null : stops.indexOf(stop));

/// Colore del testo (bianco o nero) leggibile sopra [background]: in tema
/// scuro i colori delle tappe sono chiari e il bianco non si leggerebbe.
Color textColorOn(Color background) =>
    ThemeData.estimateBrightnessForColor(background) == Brightness.dark
    ? Colors.white
    : Colors.black;
