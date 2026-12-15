import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/app/theme.dart';
import 'package:tplanner/core/widgets/page_title.dart';

import '../../helpers/themed_app.dart';

void main() {
  testWidgets('PageTitle: 36/44, peso 700, intestazione per VoiceOver', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(themedApp(const PageTitle('Checklist')));

    final text = tester.widget<Text>(find.text('Checklist'));
    final style = DefaultTextStyle.of(tester.element(find.text('Checklist')))
        .style
        .merge(text.style);
    expect(style.fontSize, 36);
    expect(style.fontWeight, FontWeight.w700);
    expect(style.fontFamily, AppTheme.fontFamily);
    expect(
      tester.getSemantics(find.text('Checklist')),
      isSemantics(label: 'Checklist', isHeader: true),
    );
    handle.dispose();
  });

  testWidgets('SectionHeader: 18/24, peso 700, onSurface, con coda', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      themedApp(
        const SectionHeader('Preparazione viaggio', trailing: Text('3/8')),
      ),
    );
    final text = tester.widget<Text>(find.text('Preparazione viaggio'));
    expect(text.style?.fontSize, 18);
    expect(text.style!.height! * 18, closeTo(24, 0.01));
    expect(text.style?.fontWeight, FontWeight.w700);
    expect(text.style?.color, AppTheme.light.colorScheme.onSurface);
    expect(find.text('3/8'), findsOneWidget);
    expect(
      tester.getSemantics(find.text('Preparazione viaggio')),
      isSemantics(isHeader: true),
    );
    handle.dispose();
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
          const SingleChildScrollView(
            child: Column(
              children: [
                PageTitle('Preparazione del viaggio in Giappone'),
                SectionHeader(
                  'Preparazione viaggio e documenti',
                  trailing: Text('12/30'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('SectionHeader.inBlock: dentro un margine di blocco il testo '
      'resta a 20, come PageTitle', (tester) async {
    await tester.pumpWidget(
      themedApp(
        const Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PageTitle('Titolo'),
            SectionHeader('Fuori'),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: AppSpacing.block),
              child: SectionHeader.inBlock('Dentro'),
            ),
          ],
        ),
      ),
    );
    final x = tester.getTopLeft(find.text('Titolo')).dx;
    expect(x, SectionHeader.inset);
    expect(tester.getTopLeft(find.text('Fuori')).dx, x);
    expect(tester.getTopLeft(find.text('Dentro')).dx, x);
  });
}
