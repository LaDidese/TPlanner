import 'package:drift/drift.dart';

import '../../../core/database/sync_columns.dart';

/// Tabella delle tappe di un viaggio (una città o una zona).
///
/// Drift genera da questa definizione la classe `Stop` (una riga)
/// e `StopsCompanion` (per inserire o modificare righe).
@DataClassName('Stop')
class Stops extends Table with SyncColumns {
  /// Viaggio a cui appartiene la tappa (`Trips.id`).
  TextColumn get tripId => text()();

  TextColumn get name => text().withLength(min: 1, max: 100)();

  /// Giorno di arrivo e di partenza, come mezzanotte UTC
  /// (vedi `calendarDateUtc`). La partenza non è mai prima dell'arrivo.
  DateTimeColumn get arrivalDate => dateTime()();
  DateTimeColumn get departureDate => dateTime()();

  TextColumn get notes => text().withDefault(const Constant(''))();

  /// Coordinate facoltative, per la mappa dei passi successivi.
  RealColumn get lat => real().nullable()();
  RealColumn get lng => real().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
