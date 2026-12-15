import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/app/theme.dart';
import 'package:tplanner/core/widgets/icon_square.dart';

import '../../helpers/themed_app.dart';

void main() {
  testWidgets('IconSquare: 48 px, raggio medium, colori passati', (
    tester,
  ) async {
    const background = Color(0xFF112233);
    const foreground = Color(0xFFAABBCC);
    await tester.pumpWidget(
      themedApp(
        const Align(
          alignment: Alignment.topLeft,
          child: IconSquare(
            Icons.luggage_outlined,
            background: background,
            foreground: foreground,
          ),
        ),
      ),
    );
    expect(tester.getSize(find.byType(IconSquare)), const Size(48, 48));
    final decoration =
        tester
                .widget<Container>(
                  find.descendant(
                    of: find.byType(IconSquare),
                    matching: find.byType(Container),
                  ),
                )
                .decoration!
            as BoxDecoration;
    expect(decoration.color, background);
    expect(decoration.borderRadius, BorderRadius.circular(AppShapes.medium));
    final icon = tester.widget<Icon>(find.byIcon(Icons.luggage_outlined));
    expect(icon.color, foreground);
  });
}
