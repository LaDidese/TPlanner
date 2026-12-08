import 'package:uuid/uuid.dart';

const _uuid = Uuid();

/// Genera un nuovo ID univoco (UUID v4), es. "3f2b8c1e-...".
///
/// Gli ID nascono sul telefono, quindi due dispositivi offline non possono
/// mai creare lo stesso ID: serve per la sincronizzazione futura.
String newId() => _uuid.v4();
