import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/core/database/app_database.dart';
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
}
