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
