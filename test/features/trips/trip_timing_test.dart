import 'package:flutter_test/flutter_test.dart';

import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/features/trips/data/trip_timing.dart';

Trip _trip(String title, DateTime start, DateTime end) => Trip(
  id: title,
  title: title,
  destination: '',
  startDate: start,
  endDate: end,
  timeZone: 'Europe/Rome',
  baseCurrency: 'EUR',
  createdAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026),
);

void main() {
  final may13 = DateTime.utc(2027, 5, 13);
  final may17 = DateTime.utc(2027, 5, 17);
  final trip = _trip('toscana', may13, may17);

  group('tripTiming', () {
    test('prima della partenza conta i giorni mancanti', () {
      final t = tripTiming(trip, DateTime(2027, 5, 10, 23, 59));
      expect(t.phase, TripPhase.upcoming);
      expect(t.daysUntilStart, 3);
    });

    test('il giorno prima mancano 1 giorno', () {
      expect(tripTiming(trip, DateTime(2027, 5, 12)).daysUntilStart, 1);
    });

    test('dal primo all\'ultimo giorno compresi è in corso', () {
      expect(
        tripTiming(trip, DateTime(2027, 5, 13, 8)).phase,
        TripPhase.ongoing,
      );
      expect(
        tripTiming(trip, DateTime(2027, 5, 17, 23)).phase,
        TripPhase.ongoing,
      );
    });

    test('il giorno in corso ha il suo numero', () {
      expect(tripTiming(trip, DateTime(2027, 5, 13)).dayNumber, 1);
      expect(tripTiming(trip, DateTime(2027, 5, 15)).dayNumber, 3);
    });

    test('dopo l\'ultimo giorno è passato', () {
      expect(tripTiming(trip, DateTime(2027, 5, 18)).phase, TripPhase.past);
    });
  });

  group('splitTrips', () {
    test('in arrivo per data di partenza, passati dal più recente', () {
      final old1 = _trip(
        'old1',
        DateTime.utc(2025, 1, 1),
        DateTime.utc(2025, 1, 5),
      );
      final old2 = _trip(
        'old2',
        DateTime.utc(2026, 3, 1),
        DateTime.utc(2026, 3, 5),
      );
      final now = _trip(
        'now',
        DateTime.utc(2026, 12, 1),
        DateTime.utc(2026, 12, 20),
      );
      final next = _trip(
        'next',
        DateTime.utc(2027, 5, 13),
        DateTime.utc(2027, 5, 17),
      );

      final split = splitTrips([old1, old2, now, next], DateTime(2026, 12, 8));

      expect(split.upcoming.map((t) => t.id), ['now', 'next']);
      expect(split.past.map((t) => t.id), ['old2', 'old1']);
    });
  });

  group('nightsBetween', () {
    test('conta le notti tra arrivo e partenza', () {
      expect(nightsBetween(may13, may17), 4);
      expect(nightsBetween(may13, may13), 0);
    });
  });
}
