import '../../../core/database/app_database.dart';
import '../../../core/utils/dates.dart';
import '../../checklist/data/checklist_tables.dart';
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
    required this.preparation,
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

  /// La tappa del titolo grande di Oggi: la stessa del radar (oggi, prima
  /// del viaggio la prima, dopo l'ultima). Null quando non c'è nessuna
  /// tappa da mostrare oggi (viaggio senza tappe o giorno senza tappa): il
  /// titolo è il nome del viaggio, e allora la barra in alto non lo ripete.
  Stop? get titleStop => radarStop;

  /// Voci con orario che iniziano dopo adesso, escluso [current].
  final List<ItineraryItem> laterTimed;

  /// Voci di oggi senza orario.
  final List<ItineraryItem> untimed;

  /// Voci di "Durante il viaggio" da fare, in scadenza oggi o in ritardo.
  final List<ChecklistItem> todos;

  /// Voci di "Preparazione viaggio" non spuntate, solo prima della
  /// partenza: in ritardo e con scadenza (dalla più vecchia), poi senza
  /// data nell'ordine della Checklist.
  final List<ChecklistItem> preparation;

  /// True se oggi (durante il viaggio) c'è almeno una voce, anche se
  /// nessuna è più da mostrare (es. oltre 3 ore dall'ultima).
  final bool hasDayItems;

  bool get isEmpty =>
      current == null &&
      laterTimed.isEmpty &&
      untimed.isEmpty &&
      todos.isEmpty &&
      preparation.isEmpty &&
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
  final checklist = buildChecklistView(
    categories: categories,
    items: checklistItems,
  );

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
    todos: _todos(checklist, today),
    preparation: phase == TodayPhase.before
        ? _preparation(checklist)
        : const [],
    hasDayItems:
        day != null && (day.timed.isNotEmpty || day.untimed.isNotEmpty),
  );
}

/// Le voci non fatte delle categorie [kind], nell'ordine della Checklist.
List<ChecklistItem> _active(ChecklistView view, ChecklistCategoryKind kind) => [
  for (final section in view.sections)
    if (section.category.kind == kind) ...section.active,
];

/// Ordina per scadenza crescente; a parità, e per le voci senza data
/// (in fondo), vale l'ordine di partenza.
List<ChecklistItem> _byDueStable(List<ChecklistItem> items) {
  // List.sort non è stabile: l'indice mantiene l'ordine della Checklist.
  final indexed = items.indexed.toList()
    ..sort((a, b) {
      final da = a.$2.dueDate, db = b.$2.dueDate;
      if (da != null && db != null) {
        final byDue = da.compareTo(db);
        if (byDue != 0) return byDue;
      } else if (da != null || db != null) {
        return da != null ? -1 : 1;
      }
      return a.$1.compareTo(b.$1);
    });
  return [for (final e in indexed) e.$2];
}

/// Voci di "Durante il viaggio" non fatte con scadenza fino a oggi, per
/// scadenza e poi nell'ordine della Checklist.
List<ChecklistItem> _todos(ChecklistView view, DateTime today) => _byDueStable(
  _active(
    view,
    ChecklistCategoryKind.during,
  ).where((i) => i.dueDate != null && !i.dueDate!.isAfter(today)).toList(),
);

/// Tutte le voci di "Preparazione viaggio" non fatte: con data per
/// scadenza (le scadute sono le più vecchie, quindi vengono prima), poi
/// senza data nell'ordine della Checklist.
List<ChecklistItem> _preparation(ChecklistView view) =>
    _byDueStable(_active(view, ChecklistCategoryKind.preparation));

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
