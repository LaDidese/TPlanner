import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/app/theme.dart';
import 'package:tplanner/core/widgets/button_group.dart';

import '../../helpers/themed_app.dart';

enum _Kind { activity, transport, stay }

/// La forma del pulsante che contiene [text].
BorderRadius _radiusOf(WidgetTester tester, String text) {
  final button = tester.widget<FilledButton>(
    find.ancestor(of: find.text(text), matching: find.byType(FilledButton)),
  );
  final shape = button.style!.shape!.resolve({})! as RoundedRectangleBorder;
  return shape.borderRadius as BorderRadius;
}

Color? _backgroundOf(WidgetTester tester, String text) {
  final button = tester.widget<FilledButton>(
    find.ancestor(of: find.text(text), matching: find.byType(FilledButton)),
  );
  return button.style!.backgroundColor!.resolve({});
}

void main() {
  const outer = Radius.circular(24);
  const inner = Radius.circular(8);

  group('ChoiceButtonGroup', () {
    Widget group(_Kind selected, ValueChanged<_Kind>? onChanged) =>
        ChoiceButtonGroup<_Kind>(
          choices: const [
            ButtonGroupChoice(value: _Kind.activity, label: 'Attività'),
            ButtonGroupChoice(value: _Kind.transport, label: 'Trasporto'),
            ButtonGroupChoice(value: _Kind.stay, label: 'Alloggio'),
          ],
          selected: selected,
          onChanged: onChanged,
        );

    testWidgets('tocco su un segmento: onChanged con il suo valore', (
      tester,
    ) async {
      _Kind? chosen;
      await tester.pumpWidget(
        themedApp(group(_Kind.activity, (v) => chosen = v)),
      );
      await tester.tap(find.text('Alloggio'));
      expect(chosen, _Kind.stay);
    });

    testWidgets('scelto in primary, gli altri in surfaceContainerHigh', (
      tester,
    ) async {
      await tester.pumpWidget(themedApp(group(_Kind.transport, (_) {})));
      final colors = AppTheme.light.colorScheme;
      expect(_backgroundOf(tester, 'Trasporto'), colors.primary);
      expect(_backgroundOf(tester, 'Attività'), colors.surfaceContainerHigh);
      expect(_backgroundOf(tester, 'Alloggio'), colors.surfaceContainerHigh);
    });

    testWidgets('forme: 24 all\'esterno, 8 all\'interno', (tester) async {
      await tester.pumpWidget(themedApp(group(_Kind.activity, (_) {})));
      expect(
        _radiusOf(tester, 'Attività'),
        const BorderRadius.horizontal(left: outer, right: inner),
      );
      expect(_radiusOf(tester, 'Trasporto'), const BorderRadius.all(inner));
      expect(
        _radiusOf(tester, 'Alloggio'),
        const BorderRadius.horizontal(left: inner, right: outer),
      );
    });

    testWidgets('semantica: il segmento scelto è "selezionato"', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(themedApp(group(_Kind.transport, (_) {})));
      expect(
        tester.getSemantics(find.text('Trasporto')),
        isSemantics(
          label: 'Trasporto',
          isButton: true,
          isSelected: true,
          isInMutuallyExclusiveGroup: true,
        ),
      );
      expect(
        tester.getSemantics(find.text('Attività')),
        isSemantics(label: 'Attività', isButton: true, isSelected: false),
      );
      handle.dispose();
    });

    testWidgets('alto almeno 48 (area di tocco)', (tester) async {
      await tester.pumpWidget(themedApp(group(_Kind.activity, (_) {})));
      final size = tester.getSize(
        find.ancestor(
          of: find.text('Attività'),
          matching: find.byType(FilledButton),
        ),
      );
      expect(size.height, greaterThanOrEqualTo(48));
    });

    testWidgets('senza onChanged i pulsanti sono disattivati', (tester) async {
      await tester.pumpWidget(themedApp(group(_Kind.activity, null)));
      final button = tester.widget<FilledButton>(
        find.ancestor(
          of: find.text('Alloggio'),
          matching: find.byType(FilledButton),
        ),
      );
      expect(button.onPressed, isNull);
    });
  });

  group('ActionButtonGroup', () {
    testWidgets('due azioni affiancate, forme unite e tocchi', (tester) async {
      var ticket = 0;
      var directions = 0;
      await tester.pumpWidget(
        themedApp(
          ActionButtonGroup(
            actions: [
              ButtonGroupAction(
                icon: Icons.confirmation_number_outlined,
                label: 'Biglietto',
                onPressed: () => ticket++,
              ),
              ButtonGroupAction(
                icon: Icons.directions_outlined,
                label: 'Indicazioni',
                onPressed: () => directions++,
              ),
            ],
          ),
        ),
      );
      expect(
        _radiusOf(tester, 'Biglietto'),
        const BorderRadius.horizontal(left: outer, right: inner),
      );
      expect(
        _radiusOf(tester, 'Indicazioni'),
        const BorderRadius.horizontal(left: inner, right: outer),
      );
      // Colore predefinito: tonale.
      expect(
        _backgroundOf(tester, 'Biglietto'),
        AppTheme.light.colorScheme.secondaryContainer,
      );
      await tester.tap(find.text('Biglietto'));
      await tester.tap(find.text('Indicazioni'));
      await tester.tap(find.text('Indicazioni'));
      expect(ticket, 1);
      expect(directions, 2);
    });

    testWidgets('colori su misura (es. sopra una card primary)', (
      tester,
    ) async {
      final colors = AppTheme.light.colorScheme;
      await tester.pumpWidget(
        themedApp(
          ActionButtonGroup(
            backgroundColor: colors.primaryContainer,
            foregroundColor: colors.onPrimaryContainer,
            actions: [ButtonGroupAction(label: 'Biglietto', onPressed: () {})],
          ),
        ),
      );
      expect(_backgroundOf(tester, 'Biglietto'), colors.primaryContainer);
      // Un solo pulsante: tondo da tutti i lati.
      expect(_radiusOf(tester, 'Biglietto'), const BorderRadius.all(outer));
    });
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
        child: themedApp(
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                ChoiceButtonGroup<_Kind>(
                  choices: const [
                    ButtonGroupChoice(value: _Kind.activity, label: 'Attività'),
                    ButtonGroupChoice(
                      value: _Kind.transport,
                      label: 'Trasporto',
                    ),
                    ButtonGroupChoice(value: _Kind.stay, label: 'Alloggio'),
                  ],
                  selected: _Kind.activity,
                  onChanged: (_) {},
                ),
                const SizedBox(height: 16),
                ActionButtonGroup(
                  actions: [
                    ButtonGroupAction(
                      icon: Icons.confirmation_number_outlined,
                      label: 'Biglietto',
                      onPressed: () {},
                    ),
                    ButtonGroupAction(
                      icon: Icons.directions_outlined,
                      label: 'Indicazioni',
                      onPressed: () {},
                    ),
                  ],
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
