import 'package:material_ui/material_ui.dart';

/// Raggi degli angoli, come da linee guida (docs/design/linee-guida.md §4).
///
/// Sono costanti, come i `#define` in C: un solo punto da cambiare.
/// Pulsanti, chip e campi di ricerca non hanno un numero: sono a pillola
/// (`StadiumBorder`, tutto tondo).
abstract final class AppShapes {
  /// Etichette piccole.
  static const double small = 8;

  /// Card normali, riquadri informativi, icone in un quadrato.
  static const double medium = 12;

  /// Riquadro della data e orario in un riquadro (12–14 nel mock).
  static const double box = 14;

  /// Raggio 16 delle card vecchie in evidenza (lo stesso dei campi).
  static const double large = 16;

  /// Campi dei moduli (pieni, senza bordo).
  static const double field = 16;

  /// FAB esteso (alto 64).
  static const double fab = 20;

  /// Blocco di lista: lato esterno del primo e dell'ultimo elemento.
  static const double listOuter = 20;

  /// Blocco di lista: lati interni, tra un elemento e l'altro.
  static const double listInner = 6;

  /// Blocco di lista: spazio tra un elemento e l'altro.
  static const double listGap = 2;

  /// Card del giorno (Itinerario).
  static const double dayCard = 22;

  /// Gruppo di pulsanti uniti: lato esterno.
  static const double groupOuter = 24;

  /// Gruppo di pulsanti uniti: lati interni.
  static const double groupInner = 8;

  /// Contenuto dentro una card grande, staccato dal bordo (la mappa del
  /// radar dentro la sua card da 28).
  static const double inset = 20;

  /// Pulsante quadrato-arrotondato da 56 (play del radar).
  static const double squareButton = 16;

  /// Card grandi (radar, Adesso, viaggio in evidenza, tappa), finestre di
  /// dialogo e fogli dal basso.
  static const double extraLarge = 28;
}

/// Spazi, sulla griglia da 4 px.
abstract final class AppSpacing {
  /// Margine laterale della pagina.
  static const double page = 16;

  /// Margine laterale dei blocchi di lista (più stretto: il blocco ha già
  /// il suo spazio interno).
  static const double block = 12;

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
/// Qui si impostano anche font, pesi e forme dei componenti: le schermate
/// non devono ripeterli.
abstract final class AppTheme {
  static const Color _seed = Color(0xFF2E6B8A); // blu petrolio

  /// Famiglia del font incluso nell'app (`assets/fonts/RobotoFlex.ttf`,
  /// licenza OFL). È un font "variabile": un solo file con tutti i pesi.
  /// Il motore di Flutter traduce `fontWeight` nell'asse del peso (`wght`)
  /// da solo, quindi basta `FontWeight.w600`/`w700` come per un font
  /// normale (lo prova `test/app/theme_test.dart`).
  static const String fontFamily = 'RobotoFlex';

  static ThemeData get light => _build(Brightness.light);
  static ThemeData get dark => _build(Brightness.dark);

  /// Da passare come `builder:` a ogni showDatePicker e showDateRangePicker.
  ///
  /// I campi dei moduli sono pieni `surfaceContainerHigh` senza bordo, lo
  /// stesso colore della finestra del calendario: nella scrittura da
  /// tastiera (la matita) i campi sparirebbero. Qui dentro tornano i campi
  /// con il bordo dei selettori di data di M3. Non basta
  /// `datePickerTheme.inputDecorationTheme`: Flutter lo unisce al tema dei
  /// campi lasciando vincere quest'ultimo (bordo a riposo compreso), e il
  /// selettore di un intervallo non lo legge affatto.
  static Widget datePickerBuilder(BuildContext context, Widget? child) {
    final theme = Theme.of(context);
    return Theme(
      data: theme.copyWith(
        inputDecorationTheme: const InputDecorationThemeData(
          border: OutlineInputBorder(),
        ),
      ),
      child: child!,
    );
  }

  /// Scala tipografica M3 con pesi più decisi (variante "Expressive").
  /// Le dimensioni restano quelle di M3; cambiano solo i pesi.
  /// `displaySmall` (36/44) è il titolo grande della pagina.
  static const TextTheme _weights = TextTheme(
    displayLarge: TextStyle(fontWeight: FontWeight.w700),
    displayMedium: TextStyle(fontWeight: FontWeight.w700),
    displaySmall: TextStyle(fontWeight: FontWeight.w700, letterSpacing: -0.5),
    headlineLarge: TextStyle(fontWeight: FontWeight.w700),
    headlineMedium: TextStyle(fontWeight: FontWeight.w700),
    headlineSmall: TextStyle(fontWeight: FontWeight.w700),
    titleLarge: TextStyle(fontWeight: FontWeight.w700),
    titleMedium: TextStyle(fontWeight: FontWeight.w600),
    titleSmall: TextStyle(fontWeight: FontWeight.w600),
    labelLarge: TextStyle(fontWeight: FontWeight.w600),
    labelMedium: TextStyle(fontWeight: FontWeight.w600),
    labelSmall: TextStyle(fontWeight: FontWeight.w600),
  );

  static ThemeData _build(Brightness brightness) {
    final colors = ColorScheme.fromSeed(
      seedColor: _seed,
      brightness: brightness,
    );
    // Prima un tema "base" con font e pesi: da lui si prendono gli stili
    // di testo già completi per i temi dei componenti qui sotto.
    final base = ThemeData(
      colorScheme: colors,
      fontFamily: fontFamily,
      textTheme: _weights,
    );
    // Il tema "grezzo" ha font, pesi e colori ma non le dimensioni (che
    // Flutter aggiunge dopo, in base alla lingua): le unisco qui, così
    // ogni stile è completo (36/44, 16/24…) anche dove lo passo ai
    // componenti. Per l'italiano la geometria è quella "englishLike".
    final text = base.typography.englishLike.merge(base.textTheme);

    RoundedRectangleBorder rounded(double radius) =>
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius));
    OutlineInputBorder fieldBorder([BorderSide side = BorderSide.none]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppShapes.field),
          borderSide: side,
        );

    return base.copyWith(
      textTheme: text,
      appBarTheme: const AppBarTheme(centerTitle: false),
      cardTheme: CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        shape: rounded(AppShapes.medium),
      ),
      // Pulsanti a icona: stile M3 Expressive di material_ui (tondi, con
      // la forma che cambia alla pressione).
      iconButtonTheme: const IconButtonThemeData(
        variant: StyleVariant.material3Expressive,
      ),
      // I pulsanti pieni sono già a pillola in M3; qui solo l'etichetta
      // (FilledButtonThemeData non ha ancora la variante Expressive).
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(textStyle: text.labelLarge),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: colors.primary,
        foregroundColor: colors.onPrimary,
        shape: rounded(AppShapes.fab),
        extendedSizeConstraints: const BoxConstraints.tightFor(height: 64),
        extendedPadding: const EdgeInsetsDirectional.only(start: 20, end: 24),
        extendedIconLabelSpacing: 12,
        extendedTextStyle: text.labelLarge?.copyWith(
          fontSize: 16,
          fontWeight: FontWeight.w700,
        ),
      ),
      // Chip a pillola; l'etichetta è già labelLarge (peso 600).
      chipTheme: const ChipThemeData(shape: StadiumBorder()),
      dialogTheme: DialogThemeData(shape: rounded(AppShapes.extraLarge)),
      // Barra in basso (es. "completata" con Allega e Annulla): staccata
      // dai bordi, sopra il FAB, con gli angoli delle card grandi.
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: rounded(AppShapes.extraLarge),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppShapes.extraLarge),
          ),
        ),
      ),
      // Campi pieni, senza bordo; il bordo compare solo con il fuoco
      // (primary) o con un errore (error), così si vede dove si scrive.
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colors.surfaceContainerHigh,
        border: fieldBorder(),
        enabledBorder: fieldBorder(),
        disabledBorder: fieldBorder(),
        focusedBorder: fieldBorder(BorderSide(color: colors.primary, width: 2)),
        errorBorder: fieldBorder(BorderSide(color: colors.error)),
        focusedErrorBorder: fieldBorder(
          BorderSide(color: colors.error, width: 2),
        ),
      ),
      // Titolo di una riga: 16, peso 600.
      listTileTheme: ListTileThemeData(titleTextStyle: text.titleMedium),
      // Spunte: la Checkbox quadrata di Material (angoli appena smussati).
      checkboxTheme: const CheckboxThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(4)),
        ),
      ),
    );
  }
}
