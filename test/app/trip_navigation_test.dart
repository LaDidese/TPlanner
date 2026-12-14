import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/app/app.dart';
import 'package:tplanner/app/router.dart';
import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/core/widgets/app_navigation_bar.dart';
import 'package:tplanner/core/widgets/round_back_button.dart';
import 'package:tplanner/features/itinerary/data/itinerary_repository.dart';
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
    // Con una tappa: su Oggi il titolo grande è la tappa e la barra in alto
    // mostra il nome del viaggio (senza tappe non lo ripeterebbe).
    await tester.runAsync(
      () => ItineraryRepository(db).createStop(
        tripId: tripId,
        name: 'Shinjuku',
        arrivalDate: DateTime(2027, 4, 1),
        departureDate: DateTime(2027, 4, 15),
      ),
    );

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

    // Barra in alto della variante B: indietro tondo e nome del viaggio
    // piccolo (16, peso 600, onSurfaceVariant).
    final appBar = find.byType(AppBar).hitTestable();
    expect(
      find.descendant(of: appBar.first, matching: find.byType(RoundBackButton)),
      findsOneWidget,
    );
    expect(find.byType(BackButton), findsNothing);
    final name = tester.renderObject<RenderParagraph>(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.text('Giappone 2027'),
      ),
    );
    final colors = Theme.of(tester.element(appBar.first)).colorScheme;
    expect(name.text.style?.fontSize, 16);
    expect(name.text.style?.fontWeight, FontWeight.w600);
    expect(name.text.style?.color, colors.onSurfaceVariant);

    // Tocco la scheda "Spese".
    await tester.tap(find.text('Spese'));
    await _settle(tester);
    expect(
      appRouter.routerDelegate.currentConfiguration.uri.path,
      '/trips/$tripId/expenses',
    );
    expect(tester.takeException(), isNull);

    // Il pulsante tondo riporta a "I miei viaggi", come la freccia di prima.
    await tester.tap(find.byType(RoundBackButton).hitTestable());
    await _settle(tester);
    await tester.pump(const Duration(milliseconds: 500));
    expect(appRouter.routerDelegate.currentConfiguration.uri.path, '/trips');

    // Smonto l'app, poi chiudo il database. La chiusura di Drift usa dei
    // timer: la avvio e faccio avanzare l'orologio finto del test finché
    // non ha finito (con runAsync resterebbe in attesa per sempre).
    await tester.pumpWidget(const SizedBox());
    final closing = db.close();
    await tester.pump(const Duration(seconds: 1));
    await closing;
  });

  testWidgets('barra del viaggio e Itinerario a 320 px con testo 1,5x', (
    tester,
  ) async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final db = AppDatabase(NativeDatabase.memory());
    final tripId = (await tester.runAsync(
      () => TripRepository(db).createTrip(
        title: 'Un viaggio dal nome davvero molto lungo',
        destination: 'Una destinazione lunga anche lei',
        startDate: DateTime(2027, 4, 1),
        endDate: DateTime(2027, 4, 3),
        timeZone: 'Asia/Tokyo',
        baseCurrency: 'JPY',
      ),
    ))!;
    tester.view.physicalSize = const Size(320 * 3, 640 * 3);
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: const TPlannerApp(),
      ),
    );
    appRouter.go('/trips/$tripId/itinerary');
    await _settle(tester);

    expect(find.byType(RoundBackButton).hitTestable(), findsOneWidget);
    expect(find.text('Giorno 1'), findsOneWidget);
    expect(tester.takeException(), isNull);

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
