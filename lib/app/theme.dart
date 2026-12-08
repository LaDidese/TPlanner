import 'package:material_ui/material_ui.dart';

/// Raggi degli angoli, come da linee guida (docs/design/linee-guida.md §4).
///
/// Sono costanti, come i `#define` in C: un solo punto da cambiare.
abstract final class AppShapes {
  /// Chip ed etichette piccole.
  static const double small = 8;

  /// Card normali, riquadri informativi, icone in un quadrato.
  static const double medium = 12;

  /// Card in evidenza e FAB.
  static const double large = 16;

  /// Finestre di dialogo e fogli dal basso.
  static const double extraLarge = 28;
}

/// Spazi, sulla griglia da 4 px.
abstract final class AppSpacing {
  /// Margine laterale della pagina.
  static const double page = 16;

  /// Spazio tra card.
  static const double cardGap = 12;

  /// Spazio tra i campi di un modulo.
  static const double field = 24;

  /// Spazio libero in fondo a ciò che scorre, così il FAB non copre nulla.
  static const double fabClearance = 96;
}

/// Temi dell'app: chiaro e scuro, generati dallo stesso colore "seme".
///
/// Material 3 ricava dal seme l'intera tavolozza (sfondi, pulsanti, barre),
/// quindi per cambiare l'aspetto dell'app basta cambiare [_seed].
/// Qui si impostano anche le forme dei componenti: le schermate non
/// devono ripeterle.
abstract final class AppTheme {
  static const Color _seed = Color(0xFF2E6B8A); // blu petrolio

  static ThemeData get light => _build(Brightness.light);
  static ThemeData get dark => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final colors = ColorScheme.fromSeed(
      seedColor: _seed,
      brightness: brightness,
    );
    RoundedRectangleBorder rounded(double radius) =>
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius));

    return ThemeData(
      colorScheme: colors,
      appBarTheme: const AppBarTheme(centerTitle: false),
      cardTheme: CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        shape: rounded(AppShapes.medium),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        shape: rounded(AppShapes.large),
      ),
      chipTheme: ChipThemeData(shape: rounded(AppShapes.small)),
      dialogTheme: DialogThemeData(shape: rounded(AppShapes.extraLarge)),
      inputDecorationTheme: const InputDecorationTheme(
        border: OutlineInputBorder(),
      ),
    );
  }
}
