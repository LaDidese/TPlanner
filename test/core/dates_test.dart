import 'package:flutter_test/flutter_test.dart';

import 'package:tplanner/core/utils/dates.dart';

void main() {
  group('calendarDateUtc', () {
    test('tiene il giorno del calendario e azzera l\'ora, in UTC', () {
      // 1 aprile 2027 alle 23:30, ora locale del telefono.
      final local = DateTime(2027, 4, 1, 23, 30);
      final result = calendarDateUtc(local);

      expect(result.isUtc, isTrue);
      expect(result, DateTime.utc(2027, 4, 1));
    });

    test('una data già UTC resta lo stesso giorno', () {
      final utc = DateTime.utc(2027, 12, 31, 18);
      expect(calendarDateUtc(utc), DateTime.utc(2027, 12, 31));
    });
  });

  group('tripLengthInDays', () {
    test('conta il primo e l\'ultimo giorno', () {
      expect(
        tripLengthInDays(DateTime.utc(2027, 4, 1), DateTime.utc(2027, 4, 3)),
        3,
      );
    });

    test('un viaggio di un giorno dura 1 giorno', () {
      final day = DateTime.utc(2027, 4, 1);
      expect(tripLengthInDays(day, day), 1);
    });

    test('attraversa il cambio dell\'ora legale senza errori', () {
      // In Italia l'ora legale inizia il 28 marzo 2027.
      expect(tripLengthInDays(DateTime(2027, 3, 27), DateTime(2027, 3, 29)), 3);
    });
  });
}
