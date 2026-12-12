import '../../../core/utils/dates.dart';

/// Avviso sulla scadenza di un documento.
enum DocumentExpiry {
  /// Già scaduto (scadenza prima di oggi).
  expired,

  /// Valido oggi, ma scade prima dell'ultimo giorno del viaggio.
  beforeTripEnd,
}

/// Avviso da mostrare per un documento, o null se va tutto bene.
///
/// Si confrontano giorni del calendario (mezzanotte UTC). "Scaduto" si
/// controlla per primo; scadere proprio l'ultimo giorno del viaggio non dà
/// avviso.
DocumentExpiry? documentExpiry({
  required DateTime? expiresAt,
  required DateTime tripEnd,
  required DateTime today,
}) {
  if (expiresAt == null) return null;
  final expires = calendarDateUtc(expiresAt);
  if (expires.isBefore(calendarDateUtc(today))) return DocumentExpiry.expired;
  if (expires.isBefore(calendarDateUtc(tripEnd))) {
    return DocumentExpiry.beforeTripEnd;
  }
  return null;
}
