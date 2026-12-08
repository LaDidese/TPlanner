import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Lascia girare il database (I/O vero) e poi ridisegna lo schermo.
///
/// Nei test dei widget il tempo è "finto": le operazioni di Drift vanno
/// fatte avanzare con runAsync, poi si ridisegna con pump.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump(const Duration(milliseconds: 100));
  }
  // Tempo per finire le animazioni (es. la chiusura di una pagina).
  await tester.pump(const Duration(milliseconds: 500));
}

/// Smonta l'app e chiude il database di un test di widget.
///
/// Drift ha lavori in sospeso sia nel tempo "finto" del test (che avanza
/// con pump) sia nel tempo vero (che avanza con runAsync): li faccio
/// avanzare a turno finché la chiusura non termina.
Future<void> closeDatabase(
  WidgetTester tester,
  Future<void> Function() close,
) async {
  await tester.pumpWidget(const SizedBox());
  var done = false;
  final closing = close().whenComplete(() => done = true);
  for (var i = 0; i < 50 && !done; i++) {
    await tester.pump(const Duration(milliseconds: 100));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
  }
  await closing;
}
