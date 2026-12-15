import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Mentre si scrive una data da tastiera, aggiunge da solo le barre:
/// "25122026" diventa "25/12/2026".
///
/// Tiene solo le cifre (al massimo 8: GG MM AAAA) e rimette le barre
/// prima della 3ª e della 5ª cifra. Così anche cancellare funziona:
/// togliendo la barra si toglie la cifra che la "chiedeva".
class DateSlashFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    var digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length > 8) digits = digits.substring(0, 8);

    final text = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i == 2 || i == 4) text.write('/');
      text.write(digits[i]);
    }
    final result = text.toString();
    return TextEditingValue(
      text: result,
      selection: TextSelection.collapsed(offset: result.length),
    );
  }
}

/// Il calendario dei selettori di data dell'app: quello standard
/// (gregoriano) con in più le barre automatiche quando si scrive la data.
///
/// Va passato come `calendarDelegate:` a ogni showDatePicker e
/// showDateRangePicker, insieme a `builder: AppTheme.datePickerBuilder`
/// (campi da tastiera con il bordo).
class AppCalendarDelegate extends GregorianCalendarDelegate {
  const AppCalendarDelegate();

  @override
  List<TextInputFormatter>? keyboardInputFormatters(
    MaterialLocalizations localizations,
  ) => [DateSlashFormatter()];
}
