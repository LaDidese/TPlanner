import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:tplanner/app/app.dart';

/// Punto di ingresso, come main() in C.
void main() {
  // ProviderScope è il "contenitore" di tutti i provider di Riverpod:
  // deve avvolgere l'intera app.
  runApp(const ProviderScope(child: TPlannerApp()));
}
