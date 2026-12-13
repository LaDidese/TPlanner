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

/// Implementazione con `screen_brightness`: usa la luminosità "dell'app".
/// Su Android vale solo per la finestra dell'app; su iOS è la luminosità
/// dello schermo (`UIScreen.brightness`), che il plugin ripristina quando
/// l'app smette di essere attiva. In ogni caso il viewer chiama `reset`
/// uscendo, in background e prima di aprire altre schermate.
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
