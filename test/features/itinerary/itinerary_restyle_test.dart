import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/app/theme.dart';
import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/core/map/app_map.dart';
import 'package:tplanner/core/map/geo_point.dart';
import 'package:tplanner/core/map/trip_map.dart';
import 'package:tplanner/core/utils/clock.dart';
import 'package:tplanner/core/widgets/button_group.dart';
import 'package:tplanner/core/widgets/list_block.dart';
import 'package:tplanner/core/widgets/page_title.dart';
import 'package:tplanner/core/widgets/round_back_button.dart';
import 'package:tplanner/features/itinerary/data/itinerary_items_table.dart';
import 'package:tplanner/features/itinerary/data/itinerary_repository.dart';
import 'package:tplanner/features/itinerary/ui/item_form_screen.dart';
import 'package:tplanner/features/itinerary/ui/itinerary_day_screen.dart';
import 'package:tplanner/features/itinerary/ui/itinerary_screen.dart';
import 'package:tplanner/features/itinerary/ui/map_picker_screen.dart';
import 'package:tplanner/features/itinerary/ui/stop_form_screen.dart';
import 'package:tplanner/features/itinerary/ui/stops_screen.dart';
import 'package:tplanner/features/itinerary/ui/trip_map_screen.dart';
import 'package:tplanner/features/trips/data/trip_providers.dart';
import 'package:tplanner/features/trips/data/trip_repository.dart';
import 'package:tplanner/l10n/app_localizations.dart';

import '../../helpers/fake_map.dart';
import '../../helpers/settle.dart';

/// Prove dell'aspetto M3 Expressive (variante B) delle pagine
/// dell'itinerario: forme e ruoli del tema, pulsante indietro tondo, e
/// niente overflow a 320 px con il testo ingrandito 1,5×.
void main() {
  late AppDatabase db;
  late String tripId;
  late String stopId;
  late String itemId;

  /// Viaggio dal 13 al 15 maggio 2027 con una tappa (Firenze, con
  /// posizione, 13–15) e due voci il 14: una con orario, una senza.
  Future<void> prepareData(WidgetTester tester) async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    db = AppDatabase(NativeDatabase.memory());
    await tester.runAsync(() async {
      tripId = await TripRepository(db).createTrip(
        title: 'Toscana',
        destination: 'Italia',
        startDate: DateTime(2027, 5, 13),
        endDate: DateTime(2027, 5, 15),
        timeZone: 'Europe/Rome',
        baseCurrency: 'EUR',
      );
      final repo = ItineraryRepository(db);
      stopId = await repo.createStop(
        tripId: tripId,
        name: 'Firenze',
        arrivalDate: DateTime(2027, 5, 13),
        departureDate: DateTime(2027, 5, 15),
        position: const GeoPoint(43.77, 11.25),
      );
      itemId = await repo.createItem(
        tripId: tripId,
        date: DateTime(2027, 5, 14),
        startMinutes: 540,
        kind: ItemKind.activity,
        title: 'Galleria degli Uffizi',
        place: 'Piazzale degli Uffizi',
      );
      await repo.createItem(
        tripId: tripId,
        date: DateTime(2027, 5, 14),
        kind: ItemKind.activity,
        title: 'Gelato',
      );
    });
  }

  /// Monta [screen] con il tema vero, in italiano, largo [width] e con il
  /// testo scalato di [scale]. Oggi è il 14 maggio 2027 (Giorno 2).
  Future<void> pumpScreen(
    WidgetTester tester,
    Widget screen, {
    double width = 320,
    double scale = 1.5,
    Brightness brightness = Brightness.light,
  }) async {
    tester.view.physicalSize = Size(width * 3, 700 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          clockProvider.overrideWithValue(() => DateTime(2027, 5, 14, 9)),
          tripMapProvider.overrideWithValue(fakeTripMapBuilder),
          appMapProvider.overrideWithValue(fakeMapBuilder),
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
            minScaleFactor: scale,
            maxScaleFactor: scale,
            child: child!,
          ),
          home: screen,
        ),
      ),
    );
    await settle(tester);
  }

  Future<void> closeDb(WidgetTester tester) => closeDatabase(tester, db.close);

  /// La forma (con gli angoli) del Material più vicino sopra [finder].
  ShapeBorder? shapeAbove(WidgetTester tester, Finder finder) => tester
      .widget<Material>(
        find.ancestor(of: finder, matching: find.byType(Material)).first,
      )
      .shape;

  Color? colorAbove(WidgetTester tester, Finder finder) => tester
      .widget<Material>(
        find.ancestor(of: finder, matching: find.byType(Material)).first,
      )
      .color;

  ColorScheme colorsOf(WidgetTester tester) =>
      Theme.of(tester.element(find.byType(Scaffold).first)).colorScheme;

  /// Un pulsante indietro "di sistema" (BackButton o CloseButton) non c'è
  /// più: al suo posto quello tondo.
  void expectRoundBack(WidgetTester tester, IconData icon) {
    expect(find.byType(RoundBackButton), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(RoundBackButton),
        matching: find.byIcon(icon),
      ),
      findsOneWidget,
    );
    expect(find.byType(BackButton), findsNothing);
    expect(find.byType(CloseButton), findsNothing);
  }

  group('Itinerario', () {
    testWidgets('card del giorno raggio 22, oggi su primaryContainer con '
        'riquadro data primary, "Vai a oggi" tonale, a 320 px e 1,5×', (
      tester,
    ) async {
      await prepareData(tester);
      await pumpScreen(tester, ItineraryScreen(tripId: tripId));
      final colors = colorsOf(tester);

      // Nessun titolo grande: l'Itinerario tiene la barra normale.
      expect(find.byType(PageTitle), findsNothing);

      final cards = find.byType(DayCard);
      expect(cards, findsNWidgets(3));
      final day1 = tester.widget<Card>(
        find.descendant(of: cards.at(0), matching: find.byType(Card)),
      );
      expect(
        day1.shape,
        const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(AppShapes.dayCard)),
        ),
      );
      expect(day1.color, ListBlock.colorOf(tester.element(cards.at(0))));
      expect(day1.color, colors.surfaceContainerLowest);

      // Oggi (14 maggio = Giorno 2).
      final today = tester.widget<Card>(
        find.descendant(of: cards.at(1), matching: find.byType(Card)),
      );
      expect(today.color, colors.primaryContainer);
      final todayTile = tester.widget<DateTile>(
        find.descendant(of: cards.at(1), matching: find.byType(DateTile)),
      );
      expect(todayTile.highlighted, isTrue);
      final box = tester.widget<Container>(
        find.descendant(
          of: find.descendant(of: cards.at(1), matching: find.byType(DateTile)),
          matching: find.byType(Container),
        ),
      );
      final decoration = box.decoration! as BoxDecoration;
      expect(decoration.color, colors.primary);
      expect(decoration.borderRadius, BorderRadius.circular(AppShapes.box));
      // Gli altri giorni: riquadro secondaryContainer.
      final otherBox = tester.widget<Container>(
        find.descendant(
          of: find.descendant(of: cards.at(0), matching: find.byType(DateTile)),
          matching: find.byType(Container),
        ),
      );
      expect(
        (otherBox.decoration! as BoxDecoration).color,
        colors.secondaryContainer,
      );

      // "Vai a oggi": pulsante tonale (pieno secondaryContainer) a pillola.
      final goToday = find.ancestor(
        of: find.text('Vai a oggi'),
        matching: find.byType(FilledButton),
      );
      expect(goToday, findsOneWidget);
      expect(
        colorAbove(tester, find.text('Vai a oggi')),
        colors.secondaryContainer,
      );
      expect(shapeAbove(tester, find.text('Vai a oggi')), isA<StadiumBorder>());

      // Tutti i comandi della riga hanno un'area di tocco di almeno 48×48
      // anche a 320 px con il testo 1,5×, e stanno nello schermo.
      for (final control in [
        goToday,
        find.byTooltip('Mappa del viaggio'),
        find.byTooltip('Vai al giorno'),
        find.byTooltip('Tappe'),
      ]) {
        // L'area di tocco è quella del pulsante intero (per i pulsanti a
        // icona il tooltip copre solo l'icona tonda da 40).
        final button = find.ancestor(
          of: control,
          matching: find.byType(IconButton),
        );
        final rect = tester.getRect(
          button.evaluate().isEmpty ? control : button.first,
        );
        expect(rect.width, greaterThanOrEqualTo(48));
        expect(rect.height, greaterThanOrEqualTo(48));
        expect(rect.left, greaterThanOrEqualTo(0));
        expect(rect.right, lessThanOrEqualTo(320));
      }

      expect(tester.takeException(), isNull);
      await closeDb(tester);
    });

    testWidgets('in scuro la card del giorno usa surfaceContainer', (
      tester,
    ) async {
      await prepareData(tester);
      await pumpScreen(
        tester,
        ItineraryScreen(tripId: tripId),
        brightness: Brightness.dark,
        scale: 1,
      );
      final colors = colorsOf(tester);
      final day1 = tester.widget<Card>(
        find.descendant(
          of: find.byType(DayCard).first,
          matching: find.byType(Card),
        ),
      );
      expect(day1.color, colors.surfaceContainer);
      expect(tester.takeException(), isNull);
      await closeDb(tester);
    });
  });

  group('Dettaglio del giorno', () {
    testWidgets('indietro tondo, card della tappa raggio 28, voci in blocchi, '
        'a 320 px e 1,5×', (tester) async {
      await prepareData(tester);
      await pumpScreen(
        tester,
        ItineraryDayScreen(tripId: tripId, date: DateTime.utc(2027, 5, 14)),
      );
      final colors = colorsOf(tester);

      expectRoundBack(tester, Icons.arrow_back);
      expect(find.byType(PageTitle), findsNothing);

      // La tappa in una card grande, secondaryContainer.
      final stopCard = tester.widget<Card>(
        find.ancestor(of: find.text('Firenze'), matching: find.byType(Card)),
      );
      expect(stopCard.color, colors.secondaryContainer);
      expect(
        stopCard.shape,
        const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(AppShapes.extraLarge)),
        ),
      );

      // Voci con orario e "da fare in giornata": ognuna nel suo blocco.
      expect(
        find.ancestor(
          of: find.text('Galleria degli Uffizi'),
          matching: find.byType(ListBlockItem),
        ),
        findsOneWidget,
      );
      expect(
        find.ancestor(
          of: find.text('Gelato'),
          matching: find.byType(ListBlockItem),
        ),
        findsOneWidget,
      );
      // "Da fare in giornata" è un'intestazione di sezione.
      expect(
        find.widgetWithText(SectionHeader, 'Da fare in giornata'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);

      // Lo swipe di lato cambia ancora giorno.
      await tester.drag(find.byType(PageView), const Offset(-300, 0));
      await settle(tester);
      expect(find.textContaining('Giorno 3 di 3'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await closeDb(tester);
    });
  });

  group('Puntini dei giorni', () {
    for (final (name, date) in [
      ('primo', DateTime.utc(2027, 5, 13)),
      ('ultimo', DateTime.utc(2027, 5, 15)),
    ]) {
      testWidgets('al centro della riga anche il $name giorno', (tester) async {
        await prepareData(tester);
        await pumpScreen(
          tester,
          ItineraryDayScreen(tripId: tripId, date: date),
        );
        final dots = find.byKey(const ValueKey('day-pager-dots'));
        expect(dots, findsOneWidget);
        expect(tester.getCenter(dots).dx, moreOrLessEquals(160, epsilon: 1));
        expect(tester.takeException(), isNull);
        await closeDb(tester);
      });
    }
  });

  group('Viaggio lungo (15 giorni)', () {
    /// Viaggio dal 13 al 27 maggio 2027, senza tappe né voci.
    Future<void> prepareLongTrip(WidgetTester tester) async {
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      db = AppDatabase(NativeDatabase.memory());
      tripId = (await tester.runAsync(
        () => TripRepository(db).createTrip(
          title: 'Giro lungo',
          destination: '',
          startDate: DateTime(2027, 5, 13),
          endDate: DateTime(2027, 5, 27),
          timeZone: 'Europe/Rome',
          baseCurrency: 'EUR',
        ),
      ))!;
    }

    /// La data [text] dentro il pulsante con [tooltip].
    RenderParagraph dateOf(WidgetTester tester, String tooltip, String text) =>
        tester.renderObject<RenderParagraph>(
          find.descendant(
            of: find.byTooltip(tooltip),
            matching: find.text(text),
          ),
        );

    testWidgets('a 320 px le date vicine si leggono intere e i puntini '
        'restano al centro', (tester) async {
      await prepareLongTrip(tester);
      await pumpScreen(
        tester,
        ItineraryDayScreen(tripId: tripId, date: DateTime.utc(2027, 5, 20)),
        scale: 1,
      );

      // Data breve: giorno della settimana e numero.
      expect(find.text('mer 19'), findsOneWidget);
      expect(find.text('ven 21'), findsOneWidget);
      for (final (tooltip, text) in [
        ('Giorno precedente', 'mer 19'),
        ('Giorno successivo', 'ven 21'),
      ]) {
        final date = dateOf(tester, tooltip, text);
        expect(date.didExceedMaxLines, isFalse);
        expect(
          date.size.width,
          greaterThanOrEqualTo(
            date.getMaxIntrinsicWidth(double.infinity) - 0.01,
          ),
        );
      }
      final dots = find.byKey(const ValueKey('day-pager-dots'));
      expect(tester.getCenter(dots).dx, moreOrLessEquals(160, epsilon: 1));
      // Si vede solo una finestra di puntini intorno al giorno attuale.
      expect(
        find.descendant(of: dots, matching: find.byType(AnimatedContainer)),
        findsNWidgets(7),
      );
      expect(tester.takeException(), isNull);
      await closeDb(tester);
    });

    testWidgets('a 320 px con testo 1,5× niente sfora', (tester) async {
      await prepareLongTrip(tester);
      await pumpScreen(
        tester,
        ItineraryDayScreen(tripId: tripId, date: DateTime.utc(2027, 5, 20)),
      );
      final dots = find.byKey(const ValueKey('day-pager-dots'));
      expect(tester.getCenter(dots).dx, moreOrLessEquals(160, epsilon: 1));
      expect(tester.takeException(), isNull);
      await closeDb(tester);
    });
  });

  group('Tappe e mappa', () {
    testWidgets('elenco: indietro tondo, copertura raggio 28, tappe in un '
        'blocco, a 320 px e 1,5×', (tester) async {
      await prepareData(tester);
      await pumpScreen(tester, StopsScreen(tripId: tripId));

      expectRoundBack(tester, Icons.arrow_back);
      final coverage = tester.widget<Card>(
        find.ancestor(
          of: find.text('Copertura del viaggio'),
          matching: find.byType(Card),
        ),
      );
      expect(
        coverage.shape,
        const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(AppShapes.extraLarge)),
        ),
      );
      expect(coverage.color, colorsOf(tester).surfaceContainer);
      expect(
        find.ancestor(
          of: find.text('Firenze'),
          matching: find.byType(ListBlockItem),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await closeDb(tester);
    });

    testWidgets('mappa del viaggio: X tonda e scheda della tappa raggio 28, '
        'a 320 px e 1,5×', (tester) async {
      await prepareData(tester);
      await pumpScreen(
        tester,
        TripMapScreen(tripId: tripId, stopsWithDays: {stopId}),
      );

      expectRoundBack(tester, Icons.close);
      await tester.tap(find.byKey(Key('fake-stop-$stopId')));
      await tester.pump();
      final card = tester.widget<Card>(
        find.ancestor(of: find.text('Firenze'), matching: find.byType(Card)),
      );
      expect(
        card.shape,
        const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(AppShapes.extraLarge)),
        ),
      );
      expect(find.text('Giorni'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await closeDb(tester);
    });

    testWidgets('scegli sulla mappa: X tonda, conferma piena alta 48, a 320 '
        'px e 1,5×', (tester) async {
      await prepareData(tester);
      await pumpScreen(tester, MapPickerScreen(tripId: tripId));

      expectRoundBack(tester, Icons.close);
      final confirm = find.widgetWithText(FilledButton, 'Usa questo punto');
      expect(tester.getSize(confirm).height, greaterThanOrEqualTo(48));
      expect(tester.getSize(confirm).width, 320 - 2 * AppSpacing.page);
      expect(tester.takeException(), isNull);
      await closeDb(tester);
    });
  });

  group('Moduli', () {
    /// Il "Salva" in fondo al modulo (non quello nella barra).
    Finder bottomSave() => find.ancestor(
      of: find.descendant(
        of: find.byType(ListView),
        matching: find.text('Salva'),
      ),
      matching: find.byWidgetPredicate((w) => w is FilledButton),
    );

    testWidgets('voce: X tonda, tipo con il gruppo di pulsanti (semantica), '
        'Salva pieno alto 48, Elimina in error, a 320 px e 1,5×', (
      tester,
    ) async {
      await prepareData(tester);
      await pumpScreen(tester, ItemFormScreen(tripId: tripId, itemId: itemId));

      expectRoundBack(tester, Icons.close);
      expect(find.byType(SegmentedButton<ItemKind>), findsNothing);
      expect(find.byType(ChoiceButtonGroup<ItemKind>), findsOneWidget);

      final handle = tester.ensureSemantics();
      expect(
        tester.getSemantics(find.text('Attività')),
        isSemantics(
          label: 'Attività',
          isButton: true,
          isSelected: true,
          isInMutuallyExclusiveGroup: true,
          hasEnabledState: true,
          isEnabled: true,
          isFocusable: true,
          hasTapAction: true,
          hasFocusAction: true,
        ),
      );
      await tester.tap(find.text('Trasporto'));
      await tester.pump();
      expect(
        tester.getSemantics(find.text('Trasporto')),
        isSemantics(
          label: 'Trasporto',
          isButton: true,
          isSelected: true,
          isInMutuallyExclusiveGroup: true,
          hasEnabledState: true,
          isEnabled: true,
          isFocusable: true,
          hasTapAction: true,
          hasFocusAction: true,
        ),
      );
      handle.dispose();

      await tester.scrollUntilVisible(
        bottomSave(),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(tester.getSize(bottomSave()).height, greaterThanOrEqualTo(48));
      expect(tester.getSize(bottomSave()).width, 320 - 2 * AppSpacing.page);

      final delete = find.widgetWithText(TextButton, 'Elimina');
      await tester.scrollUntilVisible(
        delete,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      final deleteText = tester.renderObject<RenderParagraph>(
        find.descendant(of: delete, matching: find.text('Elimina')),
      );
      expect(deleteText.text.style?.color, colorsOf(tester).error);
      expect(tester.takeException(), isNull);
      await closeDb(tester);
    });

    testWidgets('tappa: X tonda, Salva pieno alto 48, a 320 px e 1,5×', (
      tester,
    ) async {
      await prepareData(tester);
      await pumpScreen(tester, StopFormScreen(tripId: tripId, stopId: stopId));

      expectRoundBack(tester, Icons.close);
      await tester.scrollUntilVisible(
        bottomSave(),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(tester.getSize(bottomSave()).height, greaterThanOrEqualTo(48));
      expect(tester.getSize(bottomSave()).width, 320 - 2 * AppSpacing.page);
      expect(tester.takeException(), isNull);
      await closeDb(tester);
    });

    testWidgets('tappa nuova senza posizione: riga "Scegli sulla mappa" in '
        '320 px e 1,5×', (tester) async {
      await prepareData(tester);
      await pumpScreen(tester, StopFormScreen(tripId: tripId));
      expect(find.text('Posizione da aggiungere'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await closeDb(tester);
    });
  });
}
