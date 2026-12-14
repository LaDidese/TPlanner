import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/app/theme.dart';
import 'package:tplanner/core/widgets/list_block.dart';

import '../../helpers/themed_app.dart';

/// Il Material (sfondo e forma) che avvolge la riga con il testo [text].
Material _itemMaterial(WidgetTester tester, String text) {
  final item = find.ancestor(
    of: find.text(text),
    matching: find.byType(ListBlockItem),
  );
  return tester.widget<Material>(
    find.descendant(of: item, matching: find.byType(Material)).first,
  );
}

BorderRadius _radius(Material m) =>
    (m.shape! as RoundedRectangleBorder).borderRadius as BorderRadius;

void main() {
  const outer = Radius.circular(20);
  const inner = Radius.circular(6);

  Widget block(List<String> titles) =>
      ListBlock(children: [for (final t in titles) ListTile(title: Text(t))]);

  testWidgets('primo, intermedio e ultimo: 20 fuori, 6 dentro', (tester) async {
    await tester.pumpWidget(themedApp(block(['Uno', 'Due', 'Tre'])));

    expect(
      _radius(_itemMaterial(tester, 'Uno')),
      const BorderRadius.vertical(top: outer, bottom: inner),
    );
    expect(
      _radius(_itemMaterial(tester, 'Due')),
      const BorderRadius.all(inner),
    );
    expect(
      _radius(_itemMaterial(tester, 'Tre')),
      const BorderRadius.vertical(top: inner, bottom: outer),
    );
  });

  testWidgets('un solo elemento: 20 su tutti gli angoli', (tester) async {
    await tester.pumpWidget(themedApp(block(['Solo'])));
    expect(
      _radius(_itemMaterial(tester, 'Solo')),
      const BorderRadius.all(outer),
    );
  });

  testWidgets('2 px tra un elemento e l\'altro', (tester) async {
    await tester.pumpWidget(themedApp(block(['Uno', 'Due'])));
    Rect materialRect(String text) => tester.getRect(
      find
          .descendant(
            of: find.ancestor(
              of: find.text(text),
              matching: find.byType(ListBlockItem),
            ),
            matching: find.byType(Material),
          )
          .first,
    );
    final first = materialRect('Uno');
    final second = materialRect('Due');
    expect(second.top - first.bottom, AppShapes.listGap);
  });

  test('borderRadiusFor', () {
    expect(ListBlock.borderRadiusFor(0, 3).topLeft, outer);
    expect(ListBlock.borderRadiusFor(0, 3).bottomLeft, inner);
    expect(ListBlock.borderRadiusFor(1, 3), const BorderRadius.all(inner));
    expect(ListBlock.borderRadiusFor(2, 3).bottomRight, outer);
  });

  testWidgets('colore: surfaceContainerLowest in chiaro', (tester) async {
    await tester.pumpWidget(themedApp(block(['Uno', 'Due'])));
    expect(
      _itemMaterial(tester, 'Uno').color,
      AppTheme.light.colorScheme.surfaceContainerLowest,
    );
  });

  testWidgets('colore: surfaceContainer in scuro', (tester) async {
    await tester.pumpWidget(
      themedApp(block(['Uno', 'Due']), brightness: Brightness.dark),
    );
    expect(
      _itemMaterial(tester, 'Uno').color,
      AppTheme.dark.colorScheme.surfaceContainer,
    );
  });

  testWidgets('320 px e testo 1,5×: niente overflow', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(320, 640),
          textScaler: TextScaler.linear(1.5),
        ),
        // Come nelle schermate vere, il contenuto scorre in verticale:
        // qui conta che nulla esca ai lati.
        child: themedApp(
          SingleChildScrollView(
            child: ListBlock(
              children: [
                for (var i = 0; i < 3; i++)
                  ListTile(
                    leading: const Icon(Icons.flight_outlined),
                    title: const Text('Prenotare i voli per il ritorno a casa'),
                    subtitle: const Text('Entro 10 gen · Preparazione viaggio'),
                    trailing: const Icon(Icons.attach_file),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });
}
