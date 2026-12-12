import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:screen_brightness/screen_brightness.dart';

/// Luminosità dello schermo per "Mostra QR".
///
/// È un'interfaccia (in C: una struct di puntatori a funzione) così nei
/// test la si sostituisce con una finta che registra le chiamate.
abstract class ScreenBrightnessController {
  /// Luminosità al massimo, solo mentre si usa l'app.
  Future<void> setMax();

  /// Torna alla luminosità scelta dall'utente nel sistema.
  Future<void> reset();
}

/// Implementazione con `screen_brightness`: cambia la luminosità
/// **dell'app** (non quella di sistema), quindi uscendo dall'app il
/// telefono torna comunque alla sua luminosità.
class AppScreenBrightnessController implements ScreenBrightnessController {
  const AppScreenBrightnessController();

  @override
  Future<void> setMax() async {
    try {
      await ScreenBrightness.instance.setApplicationScreenBrightness(1.0);
    } catch (e) {
      // La luminosità è un aiuto, non un dato: se il sistema la rifiuta
      // (es. alcuni simulatori) il documento resta comunque visibile.
      debugPrint('Luminosità non impostata: $e');
    }
  }

  @override
  Future<void> reset() async {
    try {
      await ScreenBrightness.instance.resetApplicationScreenBrightness();
    } catch (e) {
      debugPrint('Luminosità non ripristinata: $e');
    }
  }
}

/// La luminosità usata dal visualizzatore; nei test la si sostituisce.
final screenBrightnessControllerProvider = Provider<ScreenBrightnessController>(
  (ref) => const AppScreenBrightnessController(),
);
