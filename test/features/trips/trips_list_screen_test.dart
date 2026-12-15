import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/app/theme.dart';
import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/core/utils/clock.dart';
import 'package:tplanner/features/trips/data/trip_providers.dart';
import 'package:tplanner/features/trips/data/trip_repository.dart';
import 'package:tplanner/core/widgets/icon_square.dart';
import 'package:tplanner/core/widgets/list_block.dart';
import 'package:tplanner/core/widgets/page_title.dart';
import 'package:tplanner/core/widgets/pill_label.dart';
import 'package:tplanner/features/trips/ui/trips_list_screen.dart';

import '../../helpers/settle.dart';
import '../../helpers/themed_app.dart';

void main() {
  late AppDatabase db;

  Future<void> pumpList(
    WidgetTester tester, {
    required DateTime today,
    List<(String, DateTime, DateTime)> trips = const [],
    double textScale = 1,
    Brightness brightness = Brightness.light,
  }) async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    db = AppDatabase(NativeDatabase.memory());
    final repo = TripRepository(db);
    for (final (title, start, end) in trips) {
      await tester.runAsync(
        () => repo.createTrip(
          title: title,
          destination: '',
          startDate: start,
          endDate: end,
          timeZone: 'Europe/Rome',
          baseCurrency: 'EUR',
        ),
      );
    }
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          clockProvider.overrideWithValue(() => today),
        ],
        child: themedApp(
          MediaQuery.withClampedTextScaling(
            minScaleFactor: textScale,
            maxScaleFactor: textScale,
            child: const TripsListScreen(),
          ),
          brightness: brightness,
        ),
      ),
    );
    await settle(tester);
  }

  testWidgets('divide i viaggi tra In arrivo e Passati', (tester) async {
    await pumpList(
      tester,
      today: DateTime(2026, 12, 8),
      trips: [
        ('Vecchio', DateTime(2025, 1, 1), DateTime(2025, 1, 5)),
        ('Toscana', DateTime(2027, 5, 13), DateTime(2027, 5, 17)),
        ('Tohoku', DateTime(2026, 12, 25), DateTime(2027, 1, 7)),
      ],
    );

    expect(find.text('In arrivo'), findsOneWidget);
    expect(find.text('Passati'), findsOneWidget);
    // Il più vicino è in evidenza, con i giorni che mancano e la durata.
    expect(find.text('Fra 17 giorni'), findsOneWidget);
    expect(find.textContaining('14 giorni'), findsOneWidget);
    // Ordine: Tohoku, Toscana, poi i passati.
    final y = [
      'Tohoku',
      'Toscana',
      'Vecchio',
    ].map((t) => tester.getTopLeft(find.text(t)).dy).toList();
    expect(y[0] < y[1] && y[1] < y[2], isTrue);
    await closeDatabase(tester, db.close);
  });

  testWidgets('un viaggio in corso mostra il giorno', (tester) async {
    await pumpList(
      tester,
      today: DateTime(2027, 5, 15),
      trips: [('Toscana', DateTime(2027, 5, 13), DateTime(2027, 5, 17))],
    );

    expect(find.text('In corso · giorno 3'), findsOneWidget);
    expect(find.text('Passati'), findsNothing);
    await closeDatabase(tester, db.close);
  });

  testWidgets('il giorno prima dice Domani', (tester) async {
    await pumpList(
      tester,
      today: DateTime(2027, 5, 12),
      trips: [('Toscana', DateTime(2027, 5, 13), DateTime(2027, 5, 17))],
    );

    expect(find.text('Domani'), findsOneWidget);
    await closeDatabase(tester, db.close);
  });

  group('aspetto M3 Expressive', () {
    final trips = [
      ('Vecchio', DateTime(2025, 1, 1), DateTime(2025, 1, 5)),
      ('Toscana', DateTime(2027, 5, 13), DateTime(2027, 5, 17)),
      ('Tohoku', DateTime(2026, 12, 25), DateTime(2027, 1, 7)),
    ];

    testWidgets('titolo grande e card in evidenza primary raggio 28', (
      tester,
    ) async {
      await pumpList(tester, today: DateTime(2026, 12, 8), trips: trips);
      final colors = Theme.of(tester.element(find.byType(PageTitle)))
          .colorScheme;

      expect(find.widgetWithText(PageTitle, 'I miei viaggi'), findsOneWidget);
      final card = tester.widget<Material>(
        find.byKey(const ValueKey('featured-trip-card')),
      );
      expect(card.color, colors.primary);
      expect(
        card.shape,
        const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(AppShapes.extraLarge)),
        ),
      );
      // Il chip "Fra N giorni" sta nella card, su primaryContainer.
      final chip = find.ancestor(
        of: find.text('Fra 17 giorni'),
        matching: find.byType(DecoratedBox),
      );
      expect(
        tester
            .widgetList<DecoratedBox>(chip)
            .any(
              (d) =>
                  d.decoration is ShapeDecoration &&
                  (d.decoration as ShapeDecoration).color ==
                      colors.primaryContainer &&
                  (d.decoration as ShapeDecoration).shape is StadiumBorder,
            ),
        isTrue,
      );
      await closeDatabase(tester, db.close);
    });

    testWidgets('gli altri viaggi stanno in un blocco con quadrato colorato', (
      tester,
    ) async {
      await pumpList(tester, today: DateTime(2026, 12, 8), trips: trips);
      final colors = Theme.of(tester.element(find.byType(PageTitle)))
          .colorScheme;

      // Un blocco per "In arrivo" (Toscana) e uno per "Passati" (Vecchio).
      expect(find.byType(ListBlock), findsNWidgets(2));
      Color? squareColor(String title) {
        final row = find.ancestor(
          of: find.text(title),
          matching: find.byType(ListTile),
        );
        final square = find.descendant(
          of: row,
          matching: find.byKey(const ValueKey('trip-icon-square')),
        );
        return tester.widget<IconSquare>(square).background;
      }

      expect(squareColor('Toscana'), colors.tertiaryContainer);
      expect(squareColor('Vecchio'), colors.surfaceContainerHighest);
      await closeDatabase(tester, db.close);
    });

    testWidgets('le intestazioni partono a 20 come il titolo grande', (
      tester,
    ) async {
      await pumpList(tester, today: DateTime(2026, 12, 8), trips: trips);
      final titleX = tester.getTopLeft(find.text('I miei viaggi')).dx;
      expect(titleX, 20);
      for (final header in ['In arrivo', 'Passati']) {
        expect(tester.getTopLeft(find.text(header)).dx, titleX, reason: header);
      }
      await closeDatabase(tester, db.close);
    });

    testWidgets('spazi: 12 tra la card in evidenza e il blocco, 12 tra il '
        'chip e il nome', (tester) async {
      await pumpList(tester, today: DateTime(2026, 12, 8), trips: trips);
      final card = find.byKey(const ValueKey('featured-trip-card'));
      final block = find.byType(ListBlock).first;
      expect(
        tester.getTopLeft(block).dy - tester.getBottomLeft(card).dy,
        AppSpacing.cardGap,
      );
      final chip = find.byType(PillLabel);
      expect(chip, findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Tohoku')).dy -
            tester.getBottomLeft(chip).dy,
        12,
      );
      await closeDatabase(tester, db.close);
    });

    testWidgets('tema scuro: card in evidenza primary con testi onPrimary', (
      tester,
    ) async {
      await pumpList(
        tester,
        today: DateTime(2026, 12, 8),
        trips: trips,
        brightness: Brightness.dark,
      );
      final colors = Theme.of(tester.element(find.byType(PageTitle)))
          .colorScheme;
      expect(colors.brightness, Brightness.dark);
      final card = tester.widget<Material>(
        find.byKey(const ValueKey('featured-trip-card')),
      );
      expect(card.color, colors.primary);
      expect(
        tester.widget<Text>(find.text('Tohoku')).style?.color,
        colors.onPrimary,
      );
      final pill = tester.widget<PillLabel>(find.byType(PillLabel));
      expect(pill.background, colors.primaryContainer);
      expect(pill.foreground, colors.onPrimaryContainer);
      expect(tester.takeException(), isNull);
      await closeDatabase(tester, db.close);
    });

    testWidgets('a 320 px con testo 1,5x non va in overflow', (tester) async {
      tester.view.physicalSize = const Size(320 * 3, 640 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await pumpList(
        tester,
        today: DateTime(2026, 12, 8),
        trips: trips,
        textScale: 1.5,
      );

      expect(tester.takeException(), isNull);
      await closeDatabase(tester, db.close);
    });
  });
}
