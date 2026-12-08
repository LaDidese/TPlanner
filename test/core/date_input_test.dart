import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:tplanner/core/utils/date_input.dart';

/// Simula la digitazione: dal testo [old] al testo [typed].
String type(String old, String typed) {
  return DateSlashFormatter()
      .formatEditUpdate(
        TextEditingValue(
          text: old,
          selection: TextSelection.collapsed(offset: old.length),
        ),
        TextEditingValue(
          text: typed,
          selection: TextSelection.collapsed(offset: typed.length),
        ),
      )
      .text;
}

void main() {
  group('DateSlashFormatter', () {
    test('inserisce le barre dopo giorno e mese', () {
      expect(type('', '2'), '2');
      expect(type('2', '25'), '25');
      expect(type('25', '251'), '25/1');
      expect(type('25/1', '25/12'), '25/12');
      expect(type('25/12', '25/122'), '25/12/2');
      expect(type('25/12/202', '25/12/2026'), '25/12/2026');
    });

    test('incollare 8 cifre di fila dà la data completa', () {
      expect(type('', '25122026'), '25/12/2026');
    });

    test('ignora le cifre oltre l\'anno e i caratteri non numerici', () {
      expect(type('25/12/2026', '25/12/20261'), '25/12/2026');
      expect(type('', '25-12.2026'), '25/12/2026');
    });

    test('cancellando la barra si torna indietro senza blocchi', () {
      expect(type('25/1', '25/'), '25');
      expect(type('25/12/2', '25/12/'), '25/12');
    });

    test('il cursore va alla fine del testo', () {
      final result = DateSlashFormatter().formatEditUpdate(
        TextEditingValue.empty,
        const TextEditingValue(
          text: '2512',
          selection: TextSelection.collapsed(offset: 4),
        ),
      );
      expect(result.selection, const TextSelection.collapsed(offset: 5));
    });
  });
}
