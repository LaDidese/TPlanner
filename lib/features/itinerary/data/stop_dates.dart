import '../../../core/database/app_database.dart';
import '../../../core/utils/dates.dart';

/// Regole sulle date delle tappe: due tappe non si sovrappongono.
///
/// Si ragiona per "notti": una tappa occupa i giorni da [arrivo] fino al
/// giorno prima della [partenza]. Così il giorno di partenza resta libero
/// e la tappa successiva può arrivare proprio quel giorno (giorno di
/// trasferimento condiviso). Una tappa di un giorno solo (arrivo =
/// partenza) occupa quel giorno intero.
///
/// Tutte le date sono giorni del calendario; si accettano anche date
/// locali (quelle del calendario a schermo) e vengono normalizzate.

/// Fine (esclusa) dei giorni occupati da una tappa.
DateTime _occupiedEnd(DateTime arrival, DateTime departure) =>
    departure.isAfter(arrival)
    ? departure
    : arrival.add(const Duration(days: 1));

/// La prima tappa di [stops] che si sovrappone all'intervallo
/// [arrival]–[departure], oppure null se non ce ne sono.
/// [ignoreId] è la tappa che si sta modificando: non conta.
Stop? findOverlappingStop({
  required DateTime arrival,
  required DateTime departure,
  required List<Stop> stops,
  String? ignoreId,
}) {
  final start = calendarDateUtc(arrival);
  final end = _occupiedEnd(start, calendarDateUtc(departure));
  for (final stop in stops) {
    if (stop.id == ignoreId) continue;
    final otherStart = calendarDateUtc(stop.arrivalDate);
    final otherEnd = _occupiedEnd(
      otherStart,
      calendarDateUtc(stop.departureDate),
    );
    // Due intervalli [a, b) e [c, d) si toccano se a < d e c < b.
    if (start.isBefore(otherEnd) && otherStart.isBefore(end)) return stop;
  }
  return null;
}

/// Vero se nessuna tappa occupa il giorno [day].
bool _isDayFree(DateTime day, List<Stop> stops, String? ignoreId) =>
    findOverlappingStop(
      arrival: day,
      departure: day,
      stops: stops,
      ignoreId: ignoreId,
    ) ==
    null;

/// Per il calendario delle date di una tappa: si può toccare [day]?
///
/// - Scegliendo l'arrivo ([selectedStart] null, o un giorno prima
///   dell'arrivo già scelto): solo giorni liberi.
/// - Scegliendo la partenza: solo se da [selectedStart] a [day] non ci
///   sono sovrapposizioni.
bool isSelectableStopDay(
  DateTime day,
  DateTime? selectedStart,
  List<Stop> stops, {
  String? ignoreId,
}) {
  final d = calendarDateUtc(day);
  if (selectedStart == null || d.isBefore(calendarDateUtc(selectedStart))) {
    return _isDayFree(d, stops, ignoreId);
  }
  return findOverlappingStop(
        arrival: selectedStart,
        departure: d,
        stops: stops,
        ignoreId: ignoreId,
      ) ==
      null;
}

/// Date proposte per una nuova tappa: arrivo nel primo giorno libero del
/// viaggio, partenza il giorno dopo (se è ancora nel viaggio; altrimenti
/// lo stesso giorno). Null se il viaggio non ha giorni liberi.
///
/// Restituisce (arrivo, partenza) come mezzanotti UTC.
(DateTime, DateTime)? suggestStopDates(Trip trip, List<Stop> stops) {
  final days = tripDays(trip.startDate, trip.endDate);
  for (final day in days) {
    if (!_isDayFree(day, stops, null)) continue;
    final next = day.add(const Duration(days: 1));
    return (day, next.isAfter(days.last) ? day : next);
  }
  return null;
}
