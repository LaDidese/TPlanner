import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/app/theme.dart';
import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/core/widgets/round_back_button.dart';
import 'package:tplanner/features/checklist/data/checklist_repository.dart';
import 'package:tplanner/features/checklist/data/checklist_tables.dart';
import 'package:tplanner/features/trips/data/trip_providers.dart';
import 'package:tplanner/features/trips/ui/trip_form_screen.dart';
import 'package:tplanner/l10n/app_localizations.dart';

import '../../helpers/settle.dart';

void main() {
  testWidgets('creare un viaggio dal modulo crea le due categorie fisse', (
    tester,
  ) async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final db = AppDatabase(NativeDatabase.memory());
    // Il modulo si chiude con context.pop(): serve un GoRouter vero.
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => const Scaffold(body: Text('Elenco')),
        ),
        GoRoute(path: '/nuovo', builder: (_, _) => const TripFormScreen()),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: MaterialApp.router(
          routerConfig: router,
          locale: const Locale('it'),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
        ),
      ),
    );
    router.push('/nuovo');
    await settle(tester);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nome del viaggio'),
      'Toscana',
    );
    await tester.tap(find.byIcon(Icons.date_range));
    await settle(tester);
    final dialog = find.byType(DateRangePickerDialog);
    await tester.tap(
      find.descendant(of: dialog, matching: find.text('10')).first,
    );
    await tester.pump();
    await tester.tap(
      find.descendant(of: dialog, matching: find.text('12')).first,
    );
    await tester.pump();
    await tester.tap(find.descendant(of: dialog, matching: find.text('Salva')));
    await settle(tester);
    await tester.tap(
      find.descendant(of: find.byType(AppBar), matching: find.text('Salva')),
    );
    await settle(tester);

    expect(find.byType(TripFormScreen), findsNothing);
    final trips = (await tester.runAsync(db.select(db.trips).get))!;
    expect(trips, hasLength(1));
    final categories = (await tester.runAsync(
      () => ChecklistRepository(db).watchCategories(trips.single.id).first,
    ))!;
    expect(
      [for (final c in categories) c.kind],
      [ChecklistCategoryKind.preparation, ChecklistCategoryKind.during],
    );
    await closeDatabase(tester, db.close);
  });

  testWidgets('modulo: X tonda, campi pieni, Salva pieno a tutta larghezza', (
    tester,
  ) async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final db = AppDatabase(NativeDatabase.memory());
    tester.view.physicalSize = const Size(320 * 3, 640 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: MaterialApp(
          theme: AppTheme.light,
          locale: const Locale('it'),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery.withClampedTextScaling(
            minScaleFactor: 1.5,
            maxScaleFactor: 1.5,
            child: child!,
          ),
          home: const TripFormScreen(),
        ),
      ),
    );
    await settle(tester);

    expect(find.byType(RoundBackButton), findsOneWidget);
    expect(find.byIcon(Icons.close), findsOneWidget);
    final decorator = tester.widget<InputDecorator>(
      find.byType(InputDecorator).first,
    );
    expect(decorator.decoration.filled ?? true, isTrue);
    final colors = Theme.of(tester.element(find.byType(TripFormScreen)))
        .colorScheme;
    expect(
      Theme.of(tester.element(find.byType(TripFormScreen)))
          .inputDecorationTheme
          .fillColor,
      colors.surfaceContainerHigh,
    );

    // "Salva" in fondo: FilledButton largo come lo schermo (meno i margini)
    // e alto almeno 48.
    final save = find.descendant(
      of: find.byType(ListView),
      matching: find.byType(FilledButton),
    );
    await tester.scrollUntilVisible(
      save,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    final size = tester.getSize(save);
    expect(size.width, 320 - 2 * AppSpacing.page);
    expect(size.height, greaterThanOrEqualTo(48));
    expect(tester.takeException(), isNull);
    await closeDatabase(tester, db.close);
  });
}
