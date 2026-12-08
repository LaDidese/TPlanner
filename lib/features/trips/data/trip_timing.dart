import '../../../core/database/app_database.dart';
import '../../../core/utils/dates.dart';

/// In che fase si trova un viaggio rispetto a oggi.
enum TripPhase { upcoming, ongoing, past }

/// Fase di un viaggio, con i numeri che servono all'etichetta della card.
class TripTiming {
  const TripTiming(this.phase, {this.daysUntilStart = 0, this.dayNumber = 0});

  final TripPhase phase;

  /// Giorni alla partenza (solo per [TripPhase.upcoming]).
  final int daysUntilStart;

  /// Numero del giorno di viaggio, dal 1 (solo per [TripPhase.ongoing]).
  final int dayNumber;
}

/// Calcola la fase di [trip] rispetto al giorno [now] (data del telefono).
///
/// Si confrontano giorni del calendario, non istanti: alle 23:59 del giorno
/// prima della partenza manca ancora "1 giorno".
TripTiming tripTiming(Trip trip, DateTime now) {
  final today = calendarDateUtc(now);
  final start = calendarDateUtc(trip.startDate);
  final end = calendarDateUtc(trip.endDate);
  if (today.isBefore(start)) {
    return TripTiming(
      TripPhase.upcoming,
      daysUntilStart: start.difference(today).inDays,
    );
  }
  if (today.isAfter(end)) return const TripTiming(TripPhase.past);
  return TripTiming(
    TripPhase.ongoing,
    dayNumber: today.difference(start).inDays + 1,
  );
}

/// I viaggi divisi per la pagina iniziale.
///
/// [upcoming]: in corso e futuri, dal più vicino; [past]: dal più recente.
({List<Trip> upcoming, List<Trip> past}) splitTrips(
  List<Trip> trips,
  DateTime now,
) {
  final upcoming = <Trip>[];
  final past = <Trip>[];
  for (final trip in trips) {
    (tripTiming(trip, now).phase == TripPhase.past ? past : upcoming).add(trip);
  }
  upcoming.sort((a, b) => a.startDate.compareTo(b.startDate));
  past.sort((a, b) => b.endDate.compareTo(a.endDate));
  return (upcoming: upcoming, past: past);
}

/// Notti passate in un posto tra il giorno d'arrivo e quello di partenza.
int nightsBetween(DateTime arrival, DateTime departure) =>
    calendarDateUtc(departure).difference(calendarDateUtc(arrival)).inDays;
