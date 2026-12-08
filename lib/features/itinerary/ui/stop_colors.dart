import 'package:material_ui/material_ui.dart';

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
