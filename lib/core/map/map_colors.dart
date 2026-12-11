import 'package:material_ui/material_ui.dart';

/// Colore Flutter -> stringa "#rrggbb" come la vuole MapLibre.
String hexColor(Color c) {
  int channel(double v) => (v * 255).round() & 0xFF;
  final rgb = (channel(c.r) << 16) | (channel(c.g) << 8) | channel(c.b);
  return '#${rgb.toRadixString(16).padLeft(6, '0')}';
}
