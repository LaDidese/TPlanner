import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/app/app.dart';
import 'package:tplanner/app/router.dart';
import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/core/widgets/app_navigation_bar.dart';
import 'package:tplanner/features/trips/data/trip_providers.dart';
import 'package:tplanner/features/trips/data/trip_repository.dart';

void main() {
  // Prova "dal vivo" la navigazione dentro un viaggio: è il caso che
  // mostrava la schermata rossa all'apertura dell'app.
  testWidgets('apre un viaggio e passa da una scheda all\'altra', (
    tester,
  ) async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final db = AppDatabase(NativeDatabase.memory());

    // Le operazioni sul database sono vero I/O: vanno fatte con runAsync,
    // fuori dal "tempo finto" che i test dei widget usano.
    final tripId = (await tester.runAsync(
      () => TripRepository(db).createTrip(
        title: 'Giappone 2027',
        destination: 'Tokyo',
        startDate: DateTime(2027, 4, 1),
        endDate: DateTime(2027, 4, 15),
        timeZone: 'Asia/Tokyo',
        baseCurrency: 'JPY',
      ),
    ))!;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: const TPlannerApp(),
      ),
    );

    appRouter.go('/trips/$tripId');
    await _settle(tester);

    // /trips/<id> senza scheda porta a "Oggi".
    expect(
      appRouter.routerDelegate.currentConfiguration.uri.path,
      '/trips/$tripId/today',
    );
    expect(find.byType(AppNavigationBar), findsOneWidget);
    // Il titolo nella barra in alto (l'elenco viaggi resta sotto, nella pila).
    expect(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.text('Giappone 2027'),
      ),
      findsOneWidget,
    );
    // Sotto il nome, la destinazione.
    expect(
      find.descendant(of: find.byType(AppBar), matching: find.text('Tokyo')),
      findsOneWidget,
    );

    // Tocco la scheda "Spese".
    await tester.tap(find.text('Spese'));
    await _settle(tester);
    expect(
      appRouter.routerDelegate.currentConfiguration.uri.path,
      '/trips/$tripId/expenses',
    );
    expect(tester.takeException(), isNull);

    // Smonto l'app, poi chiudo il database. La chiusura di Drift usa dei
    // timer: la avvio e faccio avanzare l'orologio finto del test finché
    // non ha finito (con runAsync resterebbe in attesa per sempre).
    await tester.pumpWidget(const SizedBox());
    final closing = db.close();
    await tester.pump(const Duration(seconds: 1));
    await closing;
  });
}

/// Lascia girare il database (I/O vero) e poi ridisegna lo schermo.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump(const Duration(milliseconds: 50));
  }
}
