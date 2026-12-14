import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/app/theme.dart';
import 'package:tplanner/core/widgets/app_navigation_bar.dart';

const _labels = ['Oggi', 'Itinerario', 'Checklist', 'Spese', 'Altro'];

Widget _bar(int selected, ValueChanged<int> onSelected) => AppNavigationBar(
  selectedIndex: selected,
  onDestinationSelected: onSelected,
  destinations: [
    for (final label in _labels)
      AppNavigationDestination(
        icon: Icons.circle_outlined,
        selectedIcon: Icons.circle,
        label: label,
      ),
  ],
);

Widget _app(Widget bar, {Brightness brightness = Brightness.light}) =>
    MaterialApp(
      theme: brightness == Brightness.light ? AppTheme.light : AppTheme.dark,
      home: Scaffold(bottomNavigationBar: bar),
    );

void main() {
  testWidgets('scheda attiva: "selezionata" per VoiceOver, le altre no', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_app(_bar(2, (_) {})));

    expect(
      tester.getSemantics(find.text('Checklist')),
      isSemantics(
        label: 'Checklist',
        isSelected: true,
        isButton: true,
        hasTapAction: true,
      ),
    );
    for (final other in ['Oggi', 'Itinerario', 'Spese', 'Altro']) {
      expect(
        tester.getSemantics(find.text(other)),
        isSemantics(label: other, isSelected: false, isButton: true),
      );
    }
    handle.dispose();
  });

  testWidgets('un tocco sceglie la scheda', (tester) async {
    int? tapped;
    await tester.pumpWidget(_app(_bar(0, (i) => tapped = i)));
    await tester.tap(find.text('Spese'));
    expect(tapped, 3);
  });

  testWidgets('scheda attiva: pillola primary con icona piena', (tester) async {
    await tester.pumpWidget(_app(_bar(1, (_) {})));
    final colors = AppTheme.light.colorScheme;

    final pill = find.ancestor(
      of: find.text('Itinerario'),
      matching: find.byKey(const ValueKey('app-navigation-bar-pill')),
    );
    expect(pill, findsOneWidget);
    final decoration =
        tester.widget<DecoratedBox>(pill).decoration as ShapeDecoration;
    expect(decoration.color, colors.primary);
    expect(decoration.shape, isA<StadiumBorder>());
    // L'icona piena c'è solo sulla scheda attiva.
    expect(find.byIcon(Icons.circle), findsOneWidget);
    expect(find.byIcon(Icons.circle_outlined), findsNWidgets(4));
    // Il resto della barra è surfaceContainer.
    final material = tester.widget<Material>(
      find
          .descendant(
            of: find.byType(AppNavigationBar),
            matching: find.byType(Material),
          )
          .first,
    );
    expect(material.color, colors.surfaceContainer);
  });

  testWidgets('alta 72, anche se lo Scaffold le lascia tutto lo schermo', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_bar(0, (_) {})));
    expect(tester.getSize(find.byType(AppNavigationBar)).height, 72);
  });

  testWidgets('aree di tocco alte almeno 48', (tester) async {
    await tester.pumpWidget(_app(_bar(0, (_) {})));
    for (final label in _labels) {
      final inkWell = find.ancestor(
        of: find.text(label),
        matching: find.byType(InkWell),
      );
      expect(tester.getSize(inkWell).height, greaterThanOrEqualTo(48));
    }
  });

  for (final brightness in Brightness.values) {
    testWidgets('320 px e testo 1,5× (${brightness.name}): niente overflow', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      for (var selected = 0; selected < _labels.length; selected++) {
        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 640),
              textScaler: TextScaler.linear(1.5),
            ),
            child: _app(_bar(selected, (_) {}), brightness: brightness),
          ),
        );
        expect(tester.takeException(), isNull);
      }
    });
  }
}
