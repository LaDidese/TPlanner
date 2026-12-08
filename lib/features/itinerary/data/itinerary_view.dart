import '../../../core/database/app_database.dart';
import '../../../core/utils/dates.dart';

/// Un giorno dell'itinerario, con le sue voci già ordinate.
class ItineraryDay {
  const ItineraryDay({
    required this.date,
    required this.dayNumber,
    required this.timed,
    required this.untimed,
  });

  /// Il giorno, come mezzanotte UTC.
  final DateTime date;

  /// "Giorno 1", "Giorno 2"... dall'inizio del viaggio.
  final int dayNumber;

  /// Voci con orario, in ordine di orario (a parità, di creazione).
  final List<ItineraryItem> timed;

  /// Voci senza orario ("da fare in giornata"), in ordine di creazione.
  final List<ItineraryItem> untimed;

  /// Tutte le voci del giorno: prima quelle con orario, poi le altre.
  List<ItineraryItem> get items => [...timed, ...untimed];
}

/// Una serie di giorni consecutivi che appartengono alla stessa tappa.
class ItinerarySection {
  const ItinerarySection({required this.stop, required this.days});

  /// La tappa, oppure null per i giorni "Senza tappa".
  final Stop? stop;
  final List<ItineraryDay> days;
}

/// Tutto quello che la pagina Itinerario deve mostrare.
class ItineraryView {
  const ItineraryView({required this.sections, required this.outOfRange});

  final List<ItinerarySection> sections;

  /// Voci con una data fuori dal viaggio: si mostrano in fondo,
  /// mai nascoste.
  final List<ItineraryItem> outOfRange;

  /// Tutti i giorni del viaggio, in ordine, senza le sezioni.
  List<ItineraryDay> get days => [for (final s in sections) ...s.days];

  /// La tappa del giorno [date] (mezzanotte UTC), o null se non ne ha.
  Stop? stopOf(DateTime date) {
    for (final section in sections) {
      if (section.days.any((day) => day.date == date)) return section.stop;
    }
    return null;
  }
}

/// Costruisce la vista dell'itinerario.
///
/// È una funzione "pura": non legge il database e non ha effetti
/// collaterali, come una funzione C che lavora solo sui suoi parametri.
/// Per questo si può testare a fondo con dati scritti a mano.
///
/// [stops] e [items] devono già essere senza i record cancellati.
ItineraryView buildItineraryView({
  required Trip trip,
  required List<Stop> stops,
  required List<ItineraryItem> items,
}) {
  final days = tripDays(trip.startDate, trip.endDate);
  final firstDay = days.first;
  final lastDay = days.last;

  // Divide le voci per giorno. Le chiavi sono le mezzanotti UTC.
  final itemsByDay = <DateTime, List<ItineraryItem>>{};
  final outOfRange = <ItineraryItem>[];
  for (final item in items) {
    final day = calendarDateUtc(item.date);
    if (day.isBefore(firstDay) || day.isAfter(lastDay)) {
      outOfRange.add(item);
    } else {
      (itemsByDay[day] ??= []).add(item);
    }
  }

  final sections = <ItinerarySection>[];
  for (final (index, date) in days.indexed) {
    final dayItems = itemsByDay[date] ?? const [];
    final day = ItineraryDay(
      date: date,
      dayNumber: index + 1,
      timed: dayItems.where((i) => i.startMinutes != null).toList()
        ..sort(_byTime),
      untimed: dayItems.where((i) => i.startMinutes == null).toList()
        ..sort(_byCreation),
    );

    final stop = _stopFor(date, stops);
    // Nuova sezione quando la tappa cambia rispetto al giorno prima.
    if (sections.isEmpty || sections.last.stop?.id != stop?.id) {
      sections.add(ItinerarySection(stop: stop, days: [day]));
    } else {
      sections.last.days.add(day);
    }
  }

  outOfRange.sort((a, b) {
    final byDate = calendarDateUtc(a.date).compareTo(calendarDateUtc(b.date));
    if (byDate != 0) return byDate;
    // Senza orario in fondo al proprio giorno.
    final aMin = a.startMinutes ?? 24 * 60;
    final bMin = b.startMinutes ?? 24 * 60;
    if (aMin != bMin) return aMin.compareTo(bMin);
    return _byCreation(a, b);
  });

  return ItineraryView(sections: sections, outOfRange: outOfRange);
}

/// La tappa di un giorno: fra quelle che lo contengono, quella con
/// l'arrivo più recente (nel giorno di trasferimento conta la città
/// d'arrivo); a parità, quella creata per prima.
Stop? _stopFor(DateTime date, List<Stop> stops) {
  Stop? best;
  for (final stop in stops) {
    final arrival = calendarDateUtc(stop.arrivalDate);
    final departure = calendarDateUtc(stop.departureDate);
    if (date.isBefore(arrival) || date.isAfter(departure)) continue;

    if (best == null) {
      best = stop;
      continue;
    }
    final byArrival = arrival.compareTo(calendarDateUtc(best.arrivalDate));
    if (byArrival > 0 ||
        (byArrival == 0 && stop.createdAt.isBefore(best.createdAt))) {
      best = stop;
    }
  }
  return best;
}

int _byTime(ItineraryItem a, ItineraryItem b) {
  final byMinutes = a.startMinutes!.compareTo(b.startMinutes!);
  return byMinutes != 0 ? byMinutes : _byCreation(a, b);
}

int _byCreation(ItineraryItem a, ItineraryItem b) =>
    a.createdAt.compareTo(b.createdAt);
