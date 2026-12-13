import '../../../core/database/app_database.dart';
import '../../../core/utils/dates.dart';
import '../../checklist/data/checklist_view.dart';
import '../../itinerary/data/itinerary_view.dart';

/// In quale momento si trova il viaggio rispetto a oggi.
enum TodayPhase { before, during, after }

/// Quanto dura una voce con orario per la sezione "Adesso", dato che
/// l'itinerario non ha una durata: dopo 3 ore smette di essere "in corso".
const todayNowWindow = Duration(hours: 3);

/// La voce della sezione "Adesso".
class TodayCurrent {
  const TodayCurrent({required this.item, required this.isNext});

  final ItineraryItem item;

  /// True se la voce non è ancora iniziata ("PROSSIMO").
  final bool isNext;
}

/// Tutto quello che la schermata Oggi deve mostrare.
class TodayView {
  const TodayView({
    required this.phase,
    required this.daysUntilStart,
    required this.dayNumber,
    required this.totalDays,
    required this.stop,
    required this.radarStop,
    required this.current,
    required this.laterTimed,
    required this.untimed,
    required this.todos,
    required this.hasDayItems,
  });

  final TodayPhase phase;

  /// Giorni di calendario da oggi all'inizio (solo prima del viaggio).
  final int daysUntilStart;

  /// "Giorno N" (solo durante il viaggio).
  final int? dayNumber;
  final int totalDays;

  /// La tappa di oggi (solo durante il viaggio).
  final Stop? stop;

  /// La tappa da mostrare nel radar, in ogni fase.
  final Stop? radarStop;

  final TodayCurrent? current;

  /// Voci con orario che iniziano dopo adesso, escluso [current].
  final List<ItineraryItem> laterTimed;

  /// Voci di oggi senza orario.
  final List<ItineraryItem> untimed;

  /// Voci della checklist da fare, in scadenza oggi o in ritardo.
  final List<ChecklistItem> todos;

  /// True se oggi (durante il viaggio) c'è almeno una voce, anche se
  /// nessuna è più da mostrare (es. oltre 3 ore dall'ultima).
  final bool hasDayItems;

  bool get isEmpty =>
      current == null &&
      laterTimed.isEmpty &&
      untimed.isEmpty &&
      todos.isEmpty &&
      radarStop == null;
}

/// Costruisce la vista di Oggi. Funzione pura: tutto arriva dai parametri,
/// "adesso" compreso ([nowLocal], ora del telefono).
TodayView buildTodayView({
  required Trip trip,
  required List<Stop> stops,
  required List<ItineraryItem> items,
  required List<ChecklistCategory> categories,
  required List<ChecklistItem> checklistItems,
  required DateTime nowLocal,
}) {
  final today = calendarDateUtc(nowLocal);
  final start = calendarDateUtc(trip.startDate);
  final end = calendarDateUtc(trip.endDate);
  final phase = today.isBefore(start)
      ? TodayPhase.before
      : today.isAfter(end)
      ? TodayPhase.after
      : TodayPhase.during;

  final itinerary = buildItineraryView(trip: trip, stops: stops, items: items);

  ItineraryDay? day;
  Stop? stop;
  if (phase == TodayPhase.during) {
    // Con date incoerenti (fine prima dell'inizio) il giorno può mancare.
    day = itinerary.days.where((d) => d.date == today).firstOrNull;
    stop = itinerary.stopOf(today);
  }

  TodayCurrent? current;
  var laterTimed = <ItineraryItem>[];
  var untimed = <ItineraryItem>[];
  if (day != null) {
    final nowMinutes = minutesOf(nowLocal.hour, nowLocal.minute);
    final started = day.timed.where((i) => i.startMinutes! <= nowMinutes);
    final upcoming = day.timed
        .where((i) => i.startMinutes! > nowMinutes)
        .toList();
    if (started.isNotEmpty) {
      final last = started.last;
      if (nowMinutes < last.startMinutes! + todayNowWindow.inMinutes) {
        current = TodayCurrent(item: last, isNext: false);
      }
      laterTimed = upcoming;
    } else if (upcoming.isNotEmpty) {
      current = TodayCurrent(item: upcoming.first, isNext: true);
      laterTimed = upcoming.skip(1).toList();
    }
    untimed = day.untimed;
  }

  return TodayView(
    phase: phase,
    daysUntilStart: phase == TodayPhase.before
        ? start.difference(today).inDays
        : 0,
    dayNumber: day?.dayNumber,
    totalDays: tripLengthInDays(trip.startDate, trip.endDate),
    stop: stop,
    radarStop: switch (phase) {
      TodayPhase.during => stop,
      TodayPhase.before => _firstStop(stops),
      TodayPhase.after => _lastStop(stops),
    },
    current: current,
    laterTimed: laterTimed,
    untimed: untimed,
    todos: _todos(categories, checklistItems, today),
    hasDayItems:
        day != null && (day.timed.isNotEmpty || day.untimed.isNotEmpty),
  );
}

/// Voci non fatte con scadenza fino a oggi, per scadenza e poi
/// nell'ordine della Checklist.
List<ChecklistItem> _todos(
  List<ChecklistCategory> categories,
  List<ChecklistItem> items,
  DateTime today,
) {
  final view = buildChecklistView(categories: categories, items: items);
  final ordered = [for (final section in view.sections) ...section.active]
      .where((i) => i.dueDate != null && !i.dueDate!.isAfter(today))
      .toList();
  // List.sort non è stabile: l'indice mantiene l'ordine della Checklist.
  final indexed = ordered.indexed.toList()
    ..sort((a, b) {
      final byDue = a.$2.dueDate!.compareTo(b.$2.dueDate!);
      return byDue != 0 ? byDue : a.$1.compareTo(b.$1);
    });
  return [for (final e in indexed) e.$2];
}

Stop? _firstStop(List<Stop> stops) {
  Stop? best;
  for (final s in stops) {
    if (best == null) {
      best = s;
      continue;
    }
    final c = calendarDateUtc(s.arrivalDate)
        .compareTo(calendarDateUtc(best.arrivalDate));
    if (c < 0 || (c == 0 && s.createdAt.isBefore(best.createdAt))) best = s;
  }
  return best;
}

Stop? _lastStop(List<Stop> stops) {
  Stop? best;
  for (final s in stops) {
    if (best == null) {
      best = s;
      continue;
    }
    final c = calendarDateUtc(s.departureDate)
        .compareTo(calendarDateUtc(best.departureDate));
    if (c > 0 || (c == 0 && s.createdAt.isAfter(best.createdAt))) best = s;
  }
  return best;
}
