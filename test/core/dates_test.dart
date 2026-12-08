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

  group('formatMinutes', () {
    test('scrive ore e minuti con due cifre', () {
      expect(formatMinutes(492), '08:12');
      expect(formatMinutes(0), '00:00');
      expect(formatMinutes(1439), '23:59');
    });
  });

  group('minutesOf', () {
    test('converte ore e minuti in minuti dalla mezzanotte', () {
      expect(minutesOf(8, 12), 492);
      expect(minutesOf(0, 0), 0);
    });
  });

  group('tripDays', () {
    test('elenca ogni giorno, compresi il primo e l\'ultimo', () {
      final days = tripDays(
        DateTime.utc(2027, 5, 13),
        DateTime.utc(2027, 5, 15),
      );
      expect(days, [
        DateTime.utc(2027, 5, 13),
        DateTime.utc(2027, 5, 14),
        DateTime.utc(2027, 5, 15),
      ]);
    });

    test('un viaggio di un giorno ha un solo giorno', () {
      final day = DateTime.utc(2027, 5, 13);
      expect(tripDays(day, day), [day]);
    });

    test('attraversa il cambio dell\'ora legale senza saltare giorni', () {
      final days = tripDays(DateTime(2027, 3, 27), DateTime(2027, 3, 29));
      expect(days, [
        DateTime.utc(2027, 3, 27),
        DateTime.utc(2027, 3, 28),
        DateTime.utc(2027, 3, 29),
      ]);
    });
  });

  group('dayParam', () {
    test('scrive il giorno come AAAA-MM-GG', () {
      expect(formatDayParam(DateTime.utc(2027, 5, 4)), '2027-05-04');
    });

    test('rilegge il giorno come mezzanotte UTC', () {
      expect(parseDayParam('2027-05-04'), DateTime.utc(2027, 5, 4));
    });

    test('testo assente o non valido: null', () {
      expect(parseDayParam(null), isNull);
      expect(parseDayParam(''), isNull);
      expect(parseDayParam('domani'), isNull);
    });
  });
}
