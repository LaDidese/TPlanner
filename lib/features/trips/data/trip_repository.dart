import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../../../core/utils/dates.dart';

/// Unico punto di accesso ai viaggi salvati nel database locale.
///
/// Le schermate non scrivono query: chiamano questi metodi.
class TripRepository {
  TripRepository(this._db);

  final AppDatabase _db;

  /// Elenco dei viaggi non cancellati, dal più vicino al più lontano.
  ///
  /// Restituisce uno Stream: emette un nuovo elenco ogni volta che
  /// la tabella cambia, così l'interfaccia si aggiorna da sola.
  Stream<List<Trip>> watchTrips() {
    final query = _db.select(_db.trips)
      ..where((t) => t.deletedAt.isNull())
      ..orderBy([
        (t) => OrderingTerm.asc(t.startDate),
        (t) => OrderingTerm.asc(t.title),
      ]);
    return query.watch();
  }

  /// Un singolo viaggio (o null se non esiste o è cancellato).
  Stream<Trip?> watchTrip(String id) {
    final query = _db.select(_db.trips)
      ..where((t) => t.id.equals(id) & t.deletedAt.isNull());
    return query.watchSingleOrNull();
  }

  /// Crea un viaggio e restituisce il suo ID.
  ///
  /// Le date vengono convertite in giorni del calendario UTC.
  /// Insieme al viaggio crea una categoria della checklist per ogni nome
  /// in [defaultCategoryNames] (`position` 0..n-1), tutto in una
  /// transazione: se una categoria fallisce non resta nemmeno il viaggio.
  /// Lancia [ArgumentError] se la fine è prima dell'inizio.
  Future<String> createTrip({
    required String title,
    required String destination,
    required DateTime startDate,
    required DateTime endDate,
    required String timeZone,
    required String baseCurrency,
    required List<String> defaultCategoryNames,
  }) async {
    final start = calendarDateUtc(startDate);
    final end = calendarDateUtc(endDate);
    if (end.isBefore(start)) {
      throw ArgumentError('La data di fine è prima della data di inizio');
    }

    return _db.transaction(() async {
      final row = await _db
          .into(_db.trips)
          .insertReturning(
            TripsCompanion.insert(
              title: title.trim(),
              destination: destination.trim(),
              startDate: start,
              endDate: end,
              timeZone: timeZone,
              baseCurrency: baseCurrency.toUpperCase(),
            ),
          );
      for (final (i, name) in defaultCategoryNames.indexed) {
        await _db
            .into(_db.checklistCategories)
            .insert(
              ChecklistCategoriesCompanion.insert(
                tripId: row.id,
                name: name,
                position: i,
              ),
            );
      }
      return row.id;
    });
  }

  /// Cancellazione morbida: segna il viaggio come cancellato.
  Future<void> deleteTrip(String id) async {
    final now = nowUtc();
    await (_db.update(_db.trips)..where((t) => t.id.equals(id))).write(
      TripsCompanion(deletedAt: Value(now), updatedAt: Value(now)),
    );
  }
}
