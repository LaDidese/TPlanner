import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../../../core/map/geo_point.dart';
import '../../../core/utils/dates.dart';
import 'itinerary_items_table.dart';
import 'stop_dates.dart';

/// Errore: le date di una tappa si sovrappongono a quelle di [other].
class StopOverlapException implements Exception {
  StopOverlapException(this.other);

  final Stop other;

  @override
  String toString() => 'Le date si sovrappongono alla tappa "${other.name}"';
}

/// Unico punto di accesso a tappe e voci dell'itinerario.
///
/// Le schermate non scrivono query: chiamano questi metodi.
/// I metodi `watch...` restituiscono uno Stream, che emette un nuovo
/// valore ogni volta che la tabella cambia.
class ItineraryRepository {
  ItineraryRepository(this._db);

  final AppDatabase _db;

  // ---------------------------------------------------------------- tappe

  /// Tappe non cancellate di un viaggio, in ordine di arrivo.
  Stream<List<Stop>> watchStops(String tripId) {
    final query = _db.select(_db.stops)
      ..where((s) => s.tripId.equals(tripId) & s.deletedAt.isNull())
      ..orderBy([
        (s) => OrderingTerm.asc(s.arrivalDate),
        (s) => OrderingTerm.asc(s.createdAt),
      ]);
    return query.watch();
  }

  /// Una tappa (o null se non esiste o è cancellata).
  Stream<Stop?> watchStop(String id) {
    final query = _db.select(_db.stops)
      ..where((s) => s.id.equals(id) & s.deletedAt.isNull());
    return query.watchSingleOrNull();
  }

  /// Crea una tappa e restituisce il suo ID.
  /// Lancia [ArgumentError] se la partenza è prima dell'arrivo.
  Future<String> createStop({
    required String tripId,
    required String name,
    required DateTime arrivalDate,
    required DateTime departureDate,
    String notes = '',
    GeoPoint? position,
  }) async {
    final (arrival, departure) = _checkedStopDates(arrivalDate, departureDate);
    await _checkNoOverlap(tripId, arrival, departure);
    final row = await _db
        .into(_db.stops)
        .insertReturning(
          StopsCompanion.insert(
            tripId: tripId,
            name: name.trim(),
            arrivalDate: arrival,
            departureDate: departure,
            notes: Value(notes.trim()),
            lat: Value(position?.lat),
            lng: Value(position?.lng),
          ),
        );
    return row.id;
  }

  /// Modifica una tappa esistente.
  ///
  /// [position] si scrive sempre, anche quando è null: null toglie la
  /// posizione (lat e lng insieme).
  Future<void> updateStop(
    String id, {
    required String name,
    required DateTime arrivalDate,
    required DateTime departureDate,
    required String notes,
    required GeoPoint? position,
  }) async {
    final (arrival, departure) = _checkedStopDates(arrivalDate, departureDate);
    final current = await (_db.select(
      _db.stops,
    )..where((s) => s.id.equals(id))).getSingle();
    await _checkNoOverlap(current.tripId, arrival, departure, ignoreId: id);
    await (_db.update(_db.stops)..where((s) => s.id.equals(id))).write(
      StopsCompanion(
        name: Value(name.trim()),
        arrivalDate: Value(arrival),
        departureDate: Value(departure),
        notes: Value(notes.trim()),
        lat: Value(position?.lat),
        lng: Value(position?.lng),
        updatedAt: Value(nowUtc()),
      ),
    );
  }

  /// Cancellazione morbida di una tappa. Le voci non vengono toccate.
  Future<void> deleteStop(String id) async {
    final now = nowUtc();
    await (_db.update(_db.stops)..where((s) => s.id.equals(id))).write(
      StopsCompanion(deletedAt: Value(now), updatedAt: Value(now)),
    );
  }

  // ----------------------------------------------------------------- voci

  /// Voci non cancellate di un viaggio (l'ordine lo decide
  /// `buildItineraryView`).
  Stream<List<ItineraryItem>> watchItems(String tripId) {
    final query = _db.select(_db.itineraryItems)
      ..where((i) => i.tripId.equals(tripId) & i.deletedAt.isNull());
    return query.watch();
  }

  /// Una voce (o null se non esiste o è cancellata).
  Stream<ItineraryItem?> watchItem(String id) {
    final query = _db.select(_db.itineraryItems)
      ..where((i) => i.id.equals(id) & i.deletedAt.isNull());
    return query.watchSingleOrNull();
  }

  /// Crea una voce e restituisce il suo ID.
  /// [startMinutes] null = nessun orario. Lancia [ArgumentError] se è
  /// fuori da 0..1439.
  Future<String> createItem({
    required String tripId,
    required DateTime date,
    int? startMinutes,
    required ItemKind kind,
    required String title,
    String place = '',
    String notes = '',
  }) async {
    _checkMinutes(startMinutes);
    final row = await _db
        .into(_db.itineraryItems)
        .insertReturning(
          ItineraryItemsCompanion.insert(
            tripId: tripId,
            date: calendarDateUtc(date),
            startMinutes: Value(startMinutes),
            kind: kind,
            title: title.trim(),
            place: Value(place.trim()),
            notes: Value(notes.trim()),
          ),
        );
    return row.id;
  }

  /// Modifica una voce esistente.
  ///
  /// [startMinutes] si scrive sempre, anche quando è null: così togliere
  /// l'orario nel modulo lo toglie davvero dal database.
  Future<void> updateItem(
    String id, {
    required DateTime date,
    required int? startMinutes,
    required ItemKind kind,
    required String title,
    required String place,
    required String notes,
  }) async {
    _checkMinutes(startMinutes);
    await (_db.update(_db.itineraryItems)..where((i) => i.id.equals(id))).write(
      ItineraryItemsCompanion(
        date: Value(calendarDateUtc(date)),
        startMinutes: Value(startMinutes),
        kind: Value(kind),
        title: Value(title.trim()),
        place: Value(place.trim()),
        notes: Value(notes.trim()),
        updatedAt: Value(nowUtc()),
      ),
    );
  }

  /// Cancellazione morbida di una voce. Nella stessa transazione i documenti
  /// collegati perdono il collegamento (`itemId` null, `updatedAt` nuovo).
  Future<void> deleteItem(String id) async {
    final now = nowUtc();
    await _db.transaction(() async {
      await (_db.update(
        _db.itineraryItems,
      )..where((i) => i.id.equals(id))).write(
        ItineraryItemsCompanion(deletedAt: Value(now), updatedAt: Value(now)),
      );
      // I documenti collegati restano, ma senza voce.
      await (_db.update(
        _db.documents,
      )..where((d) => d.itemId.equals(id))).write(
        DocumentsCompanion(itemId: const Value(null), updatedAt: Value(now)),
      );
    });
  }

  // ------------------------------------------------------------ controlli

  /// Date di una tappa come giorni UTC; la partenza non può precedere
  /// l'arrivo. Restituisce due valori insieme (un "record" di Dart,
  /// simile a una piccola struct senza nome).
  (DateTime, DateTime) _checkedStopDates(DateTime arrival, DateTime departure) {
    final a = calendarDateUtc(arrival);
    final d = calendarDateUtc(departure);
    if (d.isBefore(a)) {
      throw ArgumentError('La partenza è prima dell\'arrivo');
    }
    return (a, d);
  }

  /// Lancia [StopOverlapException] se l'intervallo si sovrappone a
  /// un'altra tappa (non cancellata) dello stesso viaggio.
  Future<void> _checkNoOverlap(
    String tripId,
    DateTime arrival,
    DateTime departure, {
    String? ignoreId,
  }) async {
    final others = await watchStops(tripId).first;
    final other = findOverlappingStop(
      arrival: arrival,
      departure: departure,
      stops: others,
      ignoreId: ignoreId,
    );
    if (other != null) throw StopOverlapException(other);
  }

  void _checkMinutes(int? minutes) {
    if (minutes != null && (minutes < 0 || minutes >= 24 * 60)) {
      throw ArgumentError.value(minutes, 'startMinutes', 'fuori da 0..1439');
    }
  }
}
