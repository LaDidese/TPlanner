import 'package:drift/drift.dart';

import '../utils/dates.dart';
import '../utils/ids.dart';

/// Colonne comuni a ogni tabella, richieste dalle regole sui dati.
///
/// Una tabella le ottiene scrivendo `with SyncColumns`.
/// Ricorda di dichiarare anche `primaryKey => {id}` nella tabella.
mixin SyncColumns on Table {
  /// ID UUID v4 generato sul telefono.
  TextColumn get id => text().clientDefault(newId)();

  /// Quando il record è stato creato (UTC).
  DateTimeColumn get createdAt => dateTime().clientDefault(nowUtc)();

  /// Ultima modifica (UTC). Servirà per capire quale versione è più recente.
  DateTimeColumn get updatedAt => dateTime().clientDefault(nowUtc)();

  /// Cancellazione morbida: se non è null, il record è "cancellato".
  DateTimeColumn get deletedAt => dateTime().nullable()();
}
