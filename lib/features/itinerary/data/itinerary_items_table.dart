import 'package:drift/drift.dart';

import '../../../core/database/sync_columns.dart';

/// Tipo di una voce dell'itinerario.
///
/// Nel database si salva il nome (`'activity'`, `'transport'`, `'stay'`),
/// non la posizione: così aggiungere un tipo in futuro non rompe i dati.
enum ItemKind { activity, transport, stay }

/// Tabella delle voci dell'itinerario: attività, trasporti, pernottamenti.
///
/// La tappa di una voce non si salva: si ricava dalla data
/// (vedi `buildItineraryView`).
@DataClassName('ItineraryItem')
class ItineraryItems extends Table with SyncColumns {
  /// Viaggio a cui appartiene la voce (`Trips.id`).
  TextColumn get tripId => text()();

  /// Giorno della voce, come mezzanotte UTC (vedi `calendarDateUtc`).
  DateTimeColumn get date => dateTime()();

  /// Orario come minuti dalla mezzanotte, nell'ora locale del viaggio
  /// (08:12 → 492). Null = nessun orario, "da fare in giornata".
  IntColumn get startMinutes => integer().nullable()();

  TextColumn get kind => textEnum<ItemKind>()();

  TextColumn get title => text().withLength(min: 1, max: 200)();

  /// Luogo o indirizzo, testo libero.
  TextColumn get place => text().withDefault(const Constant(''))();

  TextColumn get notes => text().withDefault(const Constant(''))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
