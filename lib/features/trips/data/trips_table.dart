import 'package:drift/drift.dart';

import '../../../core/database/sync_columns.dart';

/// Tabella dei viaggi.
///
/// Drift genera da questa definizione:
/// - la classe `Trip` (una riga della tabella);
/// - la classe `TripsCompanion` (per inserire o modificare righe).
@DataClassName('Trip')
class Trips extends Table with SyncColumns {
  TextColumn get title => text().withLength(min: 1, max: 100)();
  TextColumn get destination => text().withLength(max: 200)();

  /// Primo e ultimo giorno del viaggio, come mezzanotte UTC
  /// (vedi `calendarDateUtc`).
  DateTimeColumn get startDate => dateTime()();
  DateTimeColumn get endDate => dateTime()();

  /// Fuso orario IANA del viaggio, es. "Asia/Tokyo".
  TextColumn get timeZone => text()();

  /// Valuta di riferimento, codice ISO 4217 di 3 lettere, es. "EUR".
  TextColumn get baseCurrency => text().withLength(min: 3, max: 3)();

  /// Percorso locale dell'immagine di copertina (facoltativa).
  TextColumn get coverImage => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
