import 'package:drift/drift.dart';

import '../../../core/database/sync_columns.dart';

/// Tipo di un documento.
///
/// Nel database si salva il nome (`'pdf'`, `'image'`), non la posizione:
/// così aggiungere un tipo in futuro non rompe i dati.
enum DocumentKind { pdf, image }

/// Documento di un viaggio (PDF o immagine) copiato dentro l'app.
///
/// Il file sta nella cartella `documents/` dell'app (vedi
/// `DocumentFileStore`); qui si tiene solo il suo nome relativo, perché su
/// iOS il percorso assoluto della cartella cambia a ogni aggiornamento.
@DataClassName('Document')
class Documents extends Table with SyncColumns {
  /// Viaggio a cui appartiene il documento (`Trips.id`).
  TextColumn get tripId => text()();

  TextColumn get title => text().withLength(min: 1, max: 200)();

  TextColumn get kind => textEnum<DocumentKind>()();

  /// Nome del file dentro la cartella documenti, es. `<id>.pdf`.
  TextColumn get fileName => text()();

  /// Voce dell'itinerario collegata (`ItineraryItems.id`), se c'è.
  TextColumn get itemId => text().nullable()();

  /// Voce della checklist collegata (`ChecklistItems.id`), se c'è.
  /// Indipendente da [itemId]: un documento può avere entrambi i link.
  TextColumn get checklistItemId => text().nullable()();

  /// Scadenza facoltativa, come mezzanotte UTC (vedi `calendarDateUtc`).
  DateTimeColumn get expiresAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
