import 'package:flutter_riverpod/flutter_riverpod.dart';

/// L'orologio dell'app: restituisce "adesso" (data e ora del telefono).
///
/// Passa da un provider invece di chiamare DateTime.now() direttamente,
/// così i test possono fissare il giorno (come un timer finto nel firmware).
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);
