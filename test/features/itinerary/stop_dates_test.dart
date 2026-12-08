import 'package:flutter_test/flutter_test.dart';

import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/features/itinerary/data/stop_dates.dart';

DateTime d(int day) => DateTime.utc(2027, 5, day);

Stop stop(String id, int arrival, int departure) => Stop(
  id: id,
  createdAt: d(1),
  updatedAt: d(1),
  tripId: 'trip-1',
  name: id,
  arrivalDate: d(arrival),
  departureDate: d(departure),
  notes: '',
);

/// Viaggio dal 13 al 17 maggio 2027.
Trip trip({int start = 13, int end = 17}) => Trip(
  id: 'trip-1',
  createdAt: d(1),
  updatedAt: d(1),
  title: 'Toscana',
  destination: '',
  startDate: d(start),
  endDate: d(end),
  timeZone: 'Europe/Rome',
  baseCurrency: 'EUR',
);

void main() {
  group('findOverlappingStop', () {
    final firenze = stop('firenze', 13, 15);

    test('il giorno di confine si può condividere', () {
      expect(
        findOverlappingStop(arrival: d(15), departure: d(17), stops: [firenze]),
        isNull,
      );
      expect(
        findOverlappingStop(arrival: d(10), departure: d(13), stops: [firenze]),
        isNull,
      );
    });

    test('un giorno in comune oltre il confine è una sovrapposizione', () {
      expect(
        findOverlappingStop(arrival: d(14), departure: d(16), stops: [firenze]),
        firenze,
      );
      expect(
        findOverlappingStop(arrival: d(12), departure: d(14), stops: [firenze]),
        firenze,
      );
    });

    test('una tappa contenuta in un\'altra è una sovrapposizione', () {
      expect(
        findOverlappingStop(arrival: d(13), departure: d(14), stops: [firenze]),
        firenze,
      );
    });

    test('una tappa di un giorno occupa tutto quel giorno', () {
      final unGiorno = stop('pisa', 16, 16);
      // Un'altra tappa di un giorno sullo stesso giorno: no.
      expect(
        findOverlappingStop(
          arrival: d(16),
          departure: d(16),
          stops: [unGiorno],
        ),
        unGiorno,
      );
      // Una tappa che arriva quel giorno: no.
      expect(
        findOverlappingStop(
          arrival: d(16),
          departure: d(17),
          stops: [unGiorno],
        ),
        unGiorno,
      );
      // Una tappa che riparte quel giorno: sì (giorno di confine).
      expect(
        findOverlappingStop(
          arrival: d(15),
          departure: d(16),
          stops: [unGiorno],
        ),
        isNull,
      );
      // Una tappa di un giorno nel giorno di partenza di Firenze: sì.
      expect(
        findOverlappingStop(arrival: d(15), departure: d(15), stops: [firenze]),
        isNull,
      );
    });

    test('ignora la tappa che si sta modificando', () {
      expect(
        findOverlappingStop(
          arrival: d(13),
          departure: d(16),
          stops: [firenze],
          ignoreId: 'firenze',
        ),
        isNull,
      );
    });
  });

  group('isSelectableStopDay', () {
    final stops = [stop('firenze', 13, 15)];

    test('scegliendo l\'arrivo: solo giorni liberi o di partenza', () {
      expect(isSelectableStopDay(d(13), null, stops), isFalse);
      expect(isSelectableStopDay(d(14), null, stops), isFalse);
      expect(isSelectableStopDay(d(15), null, stops), isTrue);
      expect(isSelectableStopDay(d(16), null, stops), isTrue);
    });

    test('scegliendo la partenza: l\'intervallo non deve sovrapporsi', () {
      // Arrivo l'11: si può ripartire fino al 13 (arrivo di Firenze).
      expect(isSelectableStopDay(d(12), d(11), stops), isTrue);
      expect(isSelectableStopDay(d(13), d(11), stops), isTrue);
      expect(isSelectableStopDay(d(14), d(11), stops), isFalse);
      expect(isSelectableStopDay(d(16), d(11), stops), isFalse);
    });

    test('accetta le date locali del calendario', () {
      expect(isSelectableStopDay(DateTime(2027, 5, 14), null, stops), isFalse);
      expect(isSelectableStopDay(DateTime(2027, 5, 16), null, stops), isTrue);
    });

    test('ignora la tappa che si sta modificando', () {
      expect(
        isSelectableStopDay(d(14), null, stops, ignoreId: 'firenze'),
        isTrue,
      );
    });
  });

  group('suggestStopDates', () {
    test('nessuna tappa: primo giorno del viaggio, una notte', () {
      expect(suggestStopDates(trip(), []), (d(13), d(14)));
    });

    test('dopo le tappe esistenti: il primo giorno libero', () {
      expect(suggestStopDates(trip(), [stop('firenze', 13, 15)]), (
        d(15),
        d(16),
      ));
    });

    test('un buco tra due tappe viene usato per primo', () {
      expect(
        suggestStopDates(trip(), [
          stop('firenze', 13, 14),
          stop('siena', 15, 17),
        ]),
        (d(14), d(15)),
      );
    });

    test('ultimo giorno libero: arrivo e partenza coincidono', () {
      expect(suggestStopDates(trip(), [stop('firenze', 13, 17)]), (
        d(17),
        d(17),
      ));
    });

    test('nessun giorno libero: null', () {
      expect(
        suggestStopDates(trip(), [
          stop('firenze', 13, 17),
          stop('ultimo', 17, 17),
        ]),
        isNull,
      );
    });
  });
}
