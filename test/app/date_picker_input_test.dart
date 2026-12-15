import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/app/theme.dart';
import 'package:tplanner/core/utils/date_input.dart';

import '../helpers/themed_app.dart';

/// I campi da tastiera dei selettori di data (matita in alto) non devono
/// sparire nella finestra: hanno il bordo, come i selettori di M3, e non
/// il riempimento senza bordo dei moduli.
void main() {
  Future<void> openPicker(
    WidgetTester tester,
    Future<void> Function(BuildContext context) show,
  ) async {
    await tester.pumpWidget(
      themedApp(
        Builder(
          builder: (context) => TextButton(
            onPressed: () => show(context),
            child: const Text('Apri'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Apri'));
    await tester.pumpAndSettle();
  }

  void expectOutlinedFields(WidgetTester tester) {
    final fields = find.descendant(
      of: find.byType(Dialog),
      matching: find.byType(InputDecorator),
    );
    expect(fields, findsWidgets);
    for (final field in tester.widgetList<InputDecorator>(fields)) {
      final decoration = field.decoration;
      expect(decoration.border, isA<OutlineInputBorder>());
      expect(decoration.border!.borderSide, isNot(BorderSide.none));
      // Senza un bordo "a riposo" proprio: vale quello con la linea.
      expect(decoration.enabledBorder, isNull);
      expect(decoration.filled ?? false, isFalse);
    }
  }

  testWidgets('showDatePicker da tastiera: campo con il bordo', (tester) async {
    await openPicker(
      tester,
      (context) => showDatePicker(
        context: context,
        calendarDelegate: const AppCalendarDelegate(),
        initialEntryMode: DatePickerEntryMode.input,
        initialDate: DateTime(2027, 3, 18),
        firstDate: DateTime(2027),
        lastDate: DateTime(2028),
        builder: AppTheme.datePickerBuilder,
      ),
    );
    expectOutlinedFields(tester);
  });

  testWidgets('showDateRangePicker da tastiera: campi con il bordo', (
    tester,
  ) async {
    await openPicker(
      tester,
      (context) => showDateRangePicker(
        context: context,
        calendarDelegate: const AppCalendarDelegate(),
        initialEntryMode: DatePickerEntryMode.input,
        firstDate: DateTime(2027),
        lastDate: DateTime(2028),
        builder: AppTheme.datePickerBuilder,
      ),
    );
    expectOutlinedFields(tester);
  });
}
