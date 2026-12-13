import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/features/checklist/data/checklist_providers.dart';
import 'package:tplanner/features/checklist/data/checklist_repository.dart';
import 'package:tplanner/features/checklist/ui/quick_add_row.dart';
import 'package:tplanner/features/trips/data/trip_providers.dart';
import 'package:tplanner/features/trips/data/trip_repository.dart';

import '../../helpers/localized_app.dart';
import '../../helpers/named_categories.dart';
import '../../helpers/settle.dart';

void main() {
  late AppDatabase db;
  late ChecklistRepository repo;
  late String tripId;
  late String categoryId;

  Future<void> open(
    WidgetTester tester, {
    ChecklistRepository Function(AppDatabase db)? failing,
  }) async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    db = AppDatabase(NativeDatabase.memory());
    repo = ChecklistRepository(db);
    tripId = (await tester.runAsync(
      () => TripRepository(db).createTrip(
        title: 'Toscana',
        destination: 'Italia',
        startDate: DateTime(2027, 5, 13),
        endDate: DateTime(2027, 5, 15),
        timeZone: 'Europe/Rome',
        baseCurrency: 'EUR',
      ),
    ))!;
    await tester.runAsync(() => useNamedCategories(db, tripId, ['Varie']));
    categoryId = (await tester.runAsync(
      () => repo.watchCategories(tripId).first,
    ))!.single.id;
    addTearDown(db.close);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          if (failing != null)
            checklistRepositoryProvider.overrideWithValue(failing(db)),
        ],
        child: localizedApp(
          Scaffold(
            body: QuickAddRow(tripId: tripId, categoryId: categoryId),
          ),
        ),
      ),
    );
    await settle(tester);
  }

  Future<List<String>> titles(WidgetTester tester) async =>
      (await tester.runAsync(() => repo.watchItems(tripId).first))!
          .map((i) => i.title)
          .toList();

  Future<void> enter(WidgetTester tester) async {
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await settle(tester);
  }

  Future<void> openField(WidgetTester tester) async {
    await tester.tap(find.text('Aggiungi voce'));
    await settle(tester);
  }

  bool hasFocus(WidgetTester tester) =>
      tester.widget<TextField>(find.byType(TextField)).focusNode!.hasFocus;

  testWidgets('tre voci di seguito con Invio, il focus resta', (tester) async {
    await open(tester);
    await openField(tester);
    for (final t in ['Uno', 'Due', 'Tre']) {
      await tester.enterText(find.byType(TextField), t);
      await enter(tester);
      expect(find.byType(TextField), findsOneWidget);
      expect(hasFocus(tester), isTrue);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        isEmpty,
      );
    }
    expect(await titles(tester), ['Uno', 'Due', 'Tre']);
  });

  testWidgets('Invio a vuoto chiude il campo', (tester) async {
    await open(tester);
    await openField(tester);
    await enter(tester);
    expect(find.byType(TextField), findsNothing);
    expect(find.text('Aggiungi voce'), findsOneWidget);
    expect(await titles(tester), isEmpty);
  });

  testWidgets('solo spazi: nessuna voce', (tester) async {
    await open(tester);
    await openField(tester);
    await tester.enterText(find.byType(TextField), '   ');
    await enter(tester);
    expect(find.byType(TextField), findsNothing);
    expect(await titles(tester), isEmpty);
  });

  testWidgets('201 caratteri: errore, niente voce, campo aperto', (
    tester,
  ) async {
    await open(tester);
    await openField(tester);
    await tester.enterText(find.byType(TextField), 'a' * 201);
    await enter(tester);
    expect(find.text('Testo troppo lungo'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
    expect(await titles(tester), isEmpty);
  });

  testWidgets('perdita del focus salva il testo valido e chiude', (
    tester,
  ) async {
    await open(tester);
    await openField(tester);
    await tester.enterText(find.byType(TextField), 'Passaporto');
    tester.widget<TextField>(find.byType(TextField)).focusNode!.unfocus();
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await settle(tester);
    expect(find.byType(TextField), findsNothing);
    expect(await titles(tester), ['Passaporto']);
  });

  Future<void> blur(WidgetTester tester) async {
    tester.widget<TextField>(find.byType(TextField)).focusNode!.unfocus();
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await settle(tester);
  }

  testWidgets('errore del repository alla perdita del focus: testo resta', (
    tester,
  ) async {
    await open(tester, failing: _FailingRepository.new);
    await openField(tester);
    await tester.enterText(find.byType(TextField), 'Passaporto');
    await blur(tester);
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('Passaporto'), findsOneWidget);
    expect(find.textContaining('Salvataggio non riuscito'), findsOneWidget);
    expect(await titles(tester), isEmpty);
  });

  testWidgets('201 caratteri alla perdita del focus: campo aperto con errore', (
    tester,
  ) async {
    await open(tester);
    await openField(tester);
    await tester.enterText(find.byType(TextField), 'a' * 201);
    await blur(tester);
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('Testo troppo lungo'), findsOneWidget);
    expect(find.text('a' * 201), findsOneWidget);
    expect(await titles(tester), isEmpty);
  });

  testWidgets('doppio Invio veloce crea una sola voce', (tester) async {
    await open(tester);
    await openField(tester);
    await tester.enterText(find.byType(TextField), 'Uno');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await settle(tester);
    expect(await titles(tester), ['Uno']);
  });
}

/// Un repository che non riesce mai a salvare.
class _FailingRepository extends ChecklistRepository {
  _FailingRepository(super.db);

  @override
  Future<String> createItem({
    required String tripId,
    required String categoryId,
    required String title,
    DateTime? dueDate,
  }) => throw StateError('errore di prova');
}
