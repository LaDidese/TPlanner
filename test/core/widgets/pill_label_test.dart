import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/core/widgets/pill_label.dart';

import '../../helpers/themed_app.dart';

void main() {
  testWidgets('PillLabel: pillola con i colori passati, labelMedium 700, '
      'spazio sopra e sotto il testo', (tester) async {
    const background = Color(0xFF112233);
    const foreground = Color(0xFFAABBCC);
    await tester.pumpWidget(
      themedApp(
        const Align(
          alignment: Alignment.topLeft,
          child: PillLabel(
            'ADESSO · 10:00',
            background: background,
            foreground: foreground,
          ),
        ),
      ),
    );
    final box = tester.widget<DecoratedBox>(
      find.descendant(
        of: find.byType(PillLabel),
        matching: find.byType(DecoratedBox),
      ),
    );
    final decoration = box.decoration as ShapeDecoration;
    expect(decoration.color, background);
    expect(decoration.shape, const StadiumBorder());

    final text = tester.widget<Text>(find.text('ADESSO · 10:00'));
    expect(text.style?.color, foreground);
    expect(text.style?.fontSize, 12);
    expect(text.style?.fontWeight, FontWeight.w700);
    expect(
      text.style?.fontFeatures,
      contains(const FontFeature.tabularFigures()),
    );

    // Il testo non tocca i bordi: 2 sopra e sotto, 10 ai lati; alta 20.
    final pill = tester.getRect(find.byType(PillLabel));
    final label = tester.getRect(find.text('ADESSO · 10:00'));
    expect(label.top - pill.top, 2);
    expect(pill.bottom - label.bottom, 2);
    expect(label.left - pill.left, 10);
    expect(pill.height, 20);
  });

  testWidgets('320 px e testo 1,5×: si accorcia con i puntini', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(320, 640),
          textScaler: TextScaler.linear(1.5),
        ),
        child: themedApp(
          const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              PillLabel(
                'In corso · giorno 12 di un viaggio molto lungo',
                background: Colors.black,
                foreground: Colors.white,
              ),
            ],
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });
}
