import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/app/theme.dart';
import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/core/utils/clock.dart';
import 'package:tplanner/core/widgets/button_group.dart';
import 'package:tplanner/core/widgets/list_block.dart';
import 'package:tplanner/core/widgets/page_title.dart';
import 'package:tplanner/core/widgets/round_back_button.dart';
import 'package:tplanner/features/checklist/data/checklist_repository.dart';
import 'package:tplanner/features/checklist/data/checklist_tables.dart';
import 'package:tplanner/features/checklist/ui/checklist_checkbox.dart';
import 'package:tplanner/features/checklist/ui/checklist_item_form_screen.dart';
import 'package:tplanner/features/checklist/ui/checklist_item_row.dart';
import 'package:tplanner/features/checklist/ui/checklist_screen.dart';
import 'package:tplanner/features/checklist/ui/checklist_section_view.dart';
import 'package:tplanner/features/trips/data/trip_providers.dart';
import 'package:tplanner/features/trips/data/trip_repository.dart';
import 'package:tplanner/l10n/app_localizations.dart';

import '../../helpers/settle.dart';

const _prep = 'Preparazione viaggio';
const _during = 'Durante il viaggio';

/// Prove dell'aspetto M3 Expressive (variante B) della Checklist e del
/// modulo della voce: titolo grande, intestazioni con il contatore in un
/// chip, voci in un blocco con la `Checkbox`, niente overflow a 320 px con
/// il testo ingrandito 1,5×, anche in scuro.
void main() {
  late AppDatabase db;
  late String tripId;
  late Map<String, String> ids;

  /// Viaggio con: in Preparazione una voce lunga da fare e "Passaporto"
  /// fatta; in Durante (ordine manuale) "Ombrello" in ritardo.
  Future<void> prepareData(WidgetTester tester) async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    db = AppDatabase(NativeDatabase.memory());
    final repo = ChecklistRepository(db);
    ids = {};
    await tester.runAsync(() async {
      tripId = await TripRepository(db).createTrip(
        title: 'Toscana',
        destination: 'Italia',
        startDate: DateTime(2027, 5, 13),
        endDate: DateTime(2027, 5, 15),
        timeZone: 'Europe/Rome',
        baseCurrency: 'EUR',
      );
      final cats = await repo.watchCategories(tripId).first;
      String cat(ChecklistCategoryKind kind) =>
          cats.firstWhere((c) => c.kind == kind).id;
      final prep = cat(ChecklistCategoryKind.preparation);
      final during = cat(ChecklistCategoryKind.during);
      ids['lungo'] = await repo.createItem(
        tripId: tripId,
        categoryId: prep,
        title: 'Prenotare il traghetto per l\'isola e il parcheggio al porto',
        dueDate: DateTime.utc(2027, 5, 12),
      );
      ids['Passaporto'] = await repo.createItem(
        tripId: tripId,
        categoryId: prep,
        title: 'Passaporto',
      );
      await repo.setDone(ids['Passaporto']!, true);
      ids['Ombrello'] = await repo.createItem(
        tripId: tripId,
        categoryId: during,
        title: 'Ombrello',
        dueDate: DateTime.utc(2027, 5, 9),
      );
      await repo.setSortMode(during, ChecklistSortMode.manual);
    });
  }

  /// Monta [screen] con il tema vero, in italiano, largo 320 e con il
  /// testo a 1,5×. Oggi è il 10 maggio 2027.
  Future<void> pumpScreen(
    WidgetTester tester,
    Widget screen, {
    Brightness brightness = Brightness.light,
  }) async {
    // Alto, così tutte le righe della lista sono costruite.
    tester.view.physicalSize = const Size(320 * 3, 2000 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          clockProvider.overrideWithValue(() => DateTime(2027, 5, 10, 9)),
        ],
        child: MaterialApp(
          theme: brightness == Brightness.light
              ? AppTheme.light
              : AppTheme.dark,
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
          home: screen,
        ),
      ),
    );
    await settle(tester);
  }

  Future<void> closeDb(WidgetTester tester) => closeDatabase(tester, db.close);

  ColorScheme colorsOf(WidgetTester tester) =>
      Theme.of(tester.element(find.byType(Scaffold).first)).colorScheme;

  Finder rowOf(String title) => find.ancestor(
    of: find.text(title),
    matching: find.byType(ChecklistItemRow),
  );

  /// L'elemento del blocco di lista che contiene [finder].
  ListBlockItem blockItemOf(WidgetTester tester, Finder finder) =>
      tester.widget<ListBlockItem>(
        find.ancestor(of: finder, matching: find.byType(ListBlockItem)).first,
      );

  /// L'intestazione della sezione [name].
  Finder headerOf(String name) =>
      find.ancestor(of: find.text(name), matching: find.byType(SectionHeader));

  group('Checklist', () {
    testWidgets('titolo grande, intestazioni 18/700 con contatore in un chip '
        'secondaryContainer, voci in un blocco con la Checkbox, "Aggiungi '
        'voce" ultima riga, "Completata (1)" chip tonale; 320 px e 1,5×', (
      tester,
    ) async {
      await prepareData(tester);
      await pumpScreen(tester, ChecklistScreen(tripId: tripId));
      final colors = colorsOf(tester);

      expect(find.widgetWithText(PageTitle, 'Checklist'), findsOneWidget);

      // Intestazioni: SectionHeader con il contatore nel chip a pillola.
      expect(headerOf(_prep), findsOneWidget);
      expect(headerOf(_during), findsOneWidget);
      final counter = find.descendant(
        of: headerOf(_prep),
        matching: find.text('1/2'),
      );
      expect(counter, findsOneWidget);
      final chip = tester.widget<DecoratedBox>(
        find.ancestor(of: counter, matching: find.byType(DecoratedBox)).first,
      );
      final decoration = chip.decoration as ShapeDecoration;
      expect(decoration.color, colors.secondaryContainer);
      expect(decoration.shape, const StadiumBorder());
      expect(
        tester.widget<Text>(counter).style?.color,
        colors.onSecondaryContainer,
      );
      expect(
        find.descendant(of: headerOf(_during), matching: find.text('0/1')),
        findsOneWidget,
      );
      // Il modo di ordinare resta scritto sotto il nome.
      expect(find.text('manuale'), findsOneWidget);
      expect(find.text('per scadenza'), findsOneWidget);

      // Voci da fare: Checkbox di Material dentro un blocco di lista.
      expect(find.byType(ChecklistCheckbox), findsNWidgets(2));
      final ombrello = find.descendant(
        of: rowOf('Ombrello'),
        matching: find.byType(Checkbox),
      );
      expect(ombrello, findsOneWidget);
      expect(tester.widget<Checkbox>(ombrello).value, isFalse);
      final ombrelloItem = blockItemOf(tester, find.text('Ombrello'));
      expect(ombrelloItem.index, 0);
      expect(ombrelloItem.count, 2);

      // "Aggiungi voce" è l'ultima riga del blocco (una per sezione).
      final quickAdd = find.text('Aggiungi voce');
      expect(quickAdd, findsNWidgets(2));
      for (var i = 0; i < 2; i++) {
        final item = blockItemOf(tester, quickAdd.at(i));
        expect(item.index, item.count - 1);
      }
      final quickAddPrep = blockItemOf(tester, quickAdd.at(0));
      expect(quickAddPrep.count, 2); // la voce lunga + Aggiungi voce

      // Colore del blocco dal widget comune.
      final material = tester.widget<Material>(
        find
            .ancestor(
              of: find.text('Ombrello'),
              matching: find.byType(Material),
            )
            .first,
      );
      expect(material.color, colors.surfaceContainerLowest);

      // "Completata (1)": pulsante tonale a pillola.
      final completed = find.ancestor(
        of: find.text('Completata (1)'),
        matching: find.byType(FilledButton),
      );
      expect(completed, findsOneWidget);
      final completedMaterial = tester.widget<Material>(
        find.descendant(of: completed, matching: find.byType(Material)).first,
      );
      expect(completedMaterial.color, colors.secondaryContainer);
      expect(completedMaterial.shape, isA<StadiumBorder>());
      expect(tester.getSize(completed).height, greaterThanOrEqualTo(48));
      expect(tester.takeException(), isNull);

      // Aperto, la voce fatta sta in un blocco con la Checkbox spuntata.
      await tester.tap(completed);
      await settle(tester);
      final passaporto = find.descendant(
        of: rowOf('Passaporto'),
        matching: find.byType(Checkbox),
      );
      expect(tester.widget<Checkbox>(passaporto).value, isTrue);
      final done = blockItemOf(tester, find.text('Passaporto'));
      expect(done.index, 0);
      expect(done.count, 1);
      expect(tester.takeException(), isNull);
      await closeDb(tester);
    });

    testWidgets('tema scuro: blocchi su surfaceContainer, niente overflow', (
      tester,
    ) async {
      await prepareData(tester);
      await pumpScreen(
        tester,
        ChecklistScreen(tripId: tripId),
        brightness: Brightness.dark,
      );
      final colors = colorsOf(tester);
      final material = tester.widget<Material>(
        find
            .ancestor(
              of: find.text('Ombrello'),
              matching: find.byType(Material),
            )
            .first,
      );
      expect(material.color, colors.surfaceContainer);
      await tester.tap(find.text('Completata (1)'));
      await settle(tester);
      expect(find.text('Passaporto'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await closeDb(tester);
    });

    testWidgets('"Nessuna voce" parte a 20, come il nome della categoria', (
      tester,
    ) async {
      await prepareData(tester);
      await tester.runAsync(
        () => ChecklistRepository(db).deleteItem(ids['Ombrello']!),
      );
      await pumpScreen(tester, ChecklistScreen(tripId: tripId));
      final empty = find.text('Nessuna voce');
      expect(empty, findsOneWidget);
      final headerX = tester.getTopLeft(find.text(_during)).dx;
      expect(headerX, SectionHeader.inset);
      expect(tester.getTopLeft(empty).dx, headerX);
      await closeDb(tester);
    });

    testWidgets('voce fatta: per VoiceOver la casella è selezionata', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await prepareData(tester);
      await pumpScreen(tester, ChecklistScreen(tripId: tripId));
      await tester.tap(find.text('Completata (1)'));
      await settle(tester);
      expect(
        tester.getSemantics(
          find.descendant(
            of: rowOf('Passaporto'),
            matching: find.byType(Checkbox),
          ),
        ),
        isSemantics(
          label: 'Passaporto',
          hasCheckedState: true,
          isChecked: true,
          hasTapAction: true,
        ),
      );
      semantics.dispose();
      await closeDb(tester);
    });

    testWidgets('intestazione chiusa: resta il contatore, a 320 px e 1,5×', (
      tester,
    ) async {
      await prepareData(tester);
      await pumpScreen(tester, ChecklistScreen(tripId: tripId));
      await tester.tap(find.text(_prep));
      await settle(tester);
      expect(find.text('Aggiungi voce'), findsOneWidget);
      expect(find.text('1/2'), findsOneWidget);
      expect(find.byType(ChecklistSectionHeader), findsNWidgets(2));
      expect(tester.takeException(), isNull);
      await closeDb(tester);
    });
  });

  group('Barra con Annulla', () {
    testWidgets('dopo lo swipe: barra staccata con raggio 28 (dal tema), '
        'Allega e Annulla; Annulla funziona; 320 px e 1,5×', (tester) async {
      await prepareData(tester);
      await pumpScreen(tester, ChecklistScreen(tripId: tripId));

      await tester.drag(find.text('Ombrello'), const Offset(400, 0));
      await settle(tester);

      final bar = tester.widget<SnackBar>(find.byType(SnackBar));
      expect(bar.shape, isNull); // nessuna forma scritta a mano
      final theme = Theme.of(tester.element(find.byType(SnackBar)));
      expect(theme.snackBarTheme.behavior, SnackBarBehavior.floating);
      expect(
        theme.snackBarTheme.shape,
        const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(AppShapes.extraLarge)),
        ),
      );
      final material = tester.widget<Material>(
        find
            .descendant(
              of: find.byType(SnackBar),
              matching: find.byType(Material),
            )
            .first,
      );
      expect(material.shape, theme.snackBarTheme.shape);
      expect(find.text('Allega'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Annulla'));
      await settle(tester);
      expect(find.text('Completata (1)'), findsOneWidget); // solo Passaporto
      expect(find.text('Ombrello'), findsOneWidget);
      await closeDb(tester);
    });
  });

  group('Modulo della voce', () {
    testWidgets('X tonda, categoria con il gruppo di pulsanti uniti, Salva '
        'alto 48, Elimina in error; 320 px e 1,5×', (tester) async {
      await prepareData(tester);
      await pumpScreen(
        tester,
        ChecklistItemFormScreen(tripId: tripId, itemId: ids['Ombrello']),
      );
      final colors = colorsOf(tester);

      expect(find.byType(RoundBackButton), findsOneWidget);
      expect(find.byIcon(Icons.close), findsOneWidget);
      expect(find.byType(CloseButton), findsNothing);

      final group = find.byType(ChoiceButtonGroup<String>);
      expect(group, findsOneWidget);
      for (final name in [_prep, _during]) {
        expect(
          find.descendant(of: group, matching: find.text(name)),
          findsOneWidget,
        );
        expect(
          find.ancestor(of: find.text(name), matching: find.byType(ChoiceChip)),
          findsNothing,
        );
      }

      // Il "Salva" in fondo (l'altro è nella barra in alto).
      final save = find.ancestor(
        of: find.text('Salva'),
        matching: find.byWidgetPredicate((w) => w is FilledButton),
      );
      expect(save, findsOneWidget);
      expect(tester.getSize(save).height, greaterThanOrEqualTo(48));
      expect(
        tester.getSize(save).width,
        tester.getSize(find.byType(Scaffold)).width - 32,
      );

      final delete = find.ancestor(
        of: find.text('Elimina'),
        matching: find.byWidgetPredicate((w) => w is TextButton),
      );
      expect(delete, findsOneWidget);
      expect(
        tester.widget<TextButton>(delete).style?.foregroundColor?.resolve({}),
        colors.error,
      );
      expect(tester.takeException(), isNull);
      await closeDb(tester);
    });
  });
}
