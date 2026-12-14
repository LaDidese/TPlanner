import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/app/theme.dart';
import 'package:tplanner/core/widgets/round_back_button.dart';

import '../../helpers/themed_app.dart';

void main() {
  testWidgets('tondo, 48 px, sfondo surfaceContainer, tooltip "Indietro"', (
    tester,
  ) async {
    await tester.pumpWidget(themedApp(const Center(child: RoundBackButton())));

    final button = find.byType(IconButton);
    expect(tester.getSize(button), const Size(48, 48));
    final style = tester.widget<IconButton>(button).style!;
    expect(
      style.backgroundColor!.resolve({}),
      AppTheme.light.colorScheme.surfaceContainer,
    );
    expect(find.byTooltip('Indietro'), findsOneWidget);
    expect(find.byIcon(Icons.arrow_back), findsOneWidget);
  });

  testWidgets('senza onPressed torna alla pagina precedente', (tester) async {
    await tester.pumpWidget(
      themedApp(
        Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) =>
                    const Scaffold(body: Center(child: RoundBackButton())),
              ),
            ),
            child: const Text('Apri'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Apri'));
    await tester.pumpAndSettle();
    expect(find.byType(RoundBackButton), findsOneWidget);

    await tester.tap(find.byType(RoundBackButton));
    await tester.pumpAndSettle();
    expect(find.byType(RoundBackButton), findsNothing);
    expect(find.text('Apri'), findsOneWidget);
  });

  testWidgets('variante "chiudi": X e tooltip "Chiudi"', (tester) async {
    var closed = false;
    await tester.pumpWidget(
      themedApp(
        Center(child: RoundBackButton.close(onPressed: () => closed = true)),
      ),
    );
    expect(find.byIcon(Icons.close), findsOneWidget);
    expect(find.byTooltip('Chiudi'), findsOneWidget);
    await tester.tap(find.byType(RoundBackButton));
    expect(closed, isTrue);
  });
}
