import 'package:material_ui/material_ui.dart';

/// Temi dell'app: chiaro e scuro, generati dallo stesso colore "seme".
///
/// Material 3 ricava dal seme l'intera tavolozza (sfondi, pulsanti, barre),
/// quindi per cambiare l'aspetto dell'app basta cambiare [_seed].
abstract final class AppTheme {
  static const Color _seed = Color(0xFF2E6B8A); // blu petrolio

  static ThemeData get light => _build(Brightness.light);
  static ThemeData get dark => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final colors = ColorScheme.fromSeed(
      seedColor: _seed,
      brightness: brightness,
    );
    return ThemeData(
      colorScheme: colors,
      appBarTheme: const AppBarTheme(centerTitle: false),
      inputDecorationTheme: const InputDecorationTheme(
        border: OutlineInputBorder(),
      ),
    );
  }
}
