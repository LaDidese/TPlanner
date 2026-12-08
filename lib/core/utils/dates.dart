/// Utilità per le date.
///
/// Regola del progetto: nel database ogni data è in UTC.
library;

/// Istante attuale in UTC (per createdAt, updatedAt, deletedAt).
DateTime nowUtc() => DateTime.now().toUtc();

/// Converte un giorno del calendario in "mezzanotte UTC" di quel giorno.
///
/// Le date di inizio e fine di un viaggio sono giorni del calendario, senza ora.
/// Li salviamo sempre come mezzanotte UTC, così il giorno resta lo stesso
/// in qualunque fuso orario si trovi il telefono.
/// Esempio: 1 aprile 2027 alle 23:30 ora locale → 2027-04-01T00:00:00Z.
DateTime calendarDateUtc(DateTime date) =>
    DateTime.utc(date.year, date.month, date.day);

/// Numero di giorni di un viaggio, contando sia il primo sia l'ultimo giorno.
/// Esempio: dal 1 al 3 aprile → 3 giorni.
int tripLengthInDays(DateTime start, DateTime end) =>
    calendarDateUtc(end).difference(calendarDateUtc(start)).inDays + 1;

/// Tutti i giorni di un viaggio, dal primo all'ultimo compresi,
/// come mezzanotte UTC.
///
/// Si conta in UTC, dove un giorno dura sempre 24 ore: così il cambio
/// dell'ora legale non fa saltare né ripetere giorni.
List<DateTime> tripDays(DateTime start, DateTime end) {
  final first = calendarDateUtc(start);
  return List.generate(
    tripLengthInDays(start, end),
    (i) => first.add(Duration(days: i)),
  );
}

/// Orario di una voce: da minuti dalla mezzanotte a testo "HH:mm".
/// Esempio: 492 → "08:12".
String formatMinutes(int minutes) {
  final hours = (minutes ~/ 60).toString().padLeft(2, '0');
  final mins = (minutes % 60).toString().padLeft(2, '0');
  return '$hours:$mins';
}

/// Da ore e minuti a minuti dalla mezzanotte. Esempio: (8, 12) → 492.
int minutesOf(int hour, int minute) => hour * 60 + minute;

/// Giorno da mettere in un indirizzo dell'app, es. `?date=2027-05-04`.
String formatDayParam(DateTime day) {
  final d = calendarDateUtc(day);
  final mm = d.month.toString().padLeft(2, '0');
  final dd = d.day.toString().padLeft(2, '0');
  return '${d.year}-$mm-$dd';
}

/// Rilegge un giorno scritto da [formatDayParam], come mezzanotte UTC.
/// Restituisce null se il testo manca o non è una data.
DateTime? parseDayParam(String? text) {
  if (text == null) return null;
  final parsed = DateTime.tryParse(text);
  return parsed == null ? null : calendarDateUtc(parsed);
}
