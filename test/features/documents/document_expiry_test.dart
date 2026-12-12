import 'package:flutter_test/flutter_test.dart';

import 'package:tplanner/features/documents/data/document_expiry.dart';

void main() {
  final today = DateTime.utc(2027, 4, 5);
  final tripEnd = DateTime.utc(2027, 4, 15);

  DocumentExpiry? check(DateTime? expiresAt) =>
      documentExpiry(expiresAt: expiresAt, tripEnd: tripEnd, today: today);

  test('scaduto: prima di oggi', () {
    expect(check(DateTime.utc(2027, 4, 4)), DocumentExpiry.expired);
  });

  test('scaduto vince anche se è prima della fine del viaggio', () {
    expect(check(DateTime.utc(2027, 1, 1)), DocumentExpiry.expired);
  });

  test('scade oggi: non ancora scaduto, ma prima della fine', () {
    expect(check(today), DocumentExpiry.beforeTripEnd);
  });

  test('scade prima della fine del viaggio', () {
    expect(check(DateTime.utc(2027, 4, 14)), DocumentExpiry.beforeTripEnd);
  });

  test('scade proprio l\'ultimo giorno: nessun avviso', () {
    expect(check(tripEnd), isNull);
  });

  test('scade dopo la fine: nessun avviso', () {
    expect(check(DateTime.utc(2028, 1, 1)), isNull);
  });

  test('nessuna scadenza: nessun avviso', () {
    expect(check(null), isNull);
  });
}
