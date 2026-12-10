import 'package:flutter_test/flutter_test.dart';

import 'package:tplanner/core/widgets/text_validation.dart';

void main() {
  group('checkText', () {
    test('obbligatorio: vuoto o di soli spazi è "mancante"', () {
      expect(checkText(null, max: 10), TextProblem.missing);
      expect(checkText('   ', max: 10), TextProblem.missing);
    });

    test('facoltativo: vuoto va bene', () {
      expect(checkText('', max: 10, required: false), isNull);
    });

    test('conta come il database (unità UTF-16), non come lo schermo', () {
      // Una emoji "famiglia" è 1 carattere a schermo ma 8 unità UTF-16.
      expect(checkText('👨‍👩‍👧', max: 8), isNull);
      expect(checkText('👨‍👩‍👧', max: 7), TextProblem.tooLong);
    });

    test('gli spazi ai bordi non contano (il repository li toglie)', () {
      expect(checkText('  abc  ', max: 3), isNull);
    });
  });
}
