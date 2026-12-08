import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:tplanner/app/router.dart';

void main() {
  group('appRouter', () {
    // go_router controlla la configurazione con degli assert quando il
    // router viene creato. Nei test gli assert sono attivi, come in debug:
    // se la struttura delle rotte è sbagliata (es. una scheda con un
    // parametro nel percorso di partenza), questo test fallisce.
    test('si crea senza errori di configurazione', () {
      expect(() => appRouter, returnsNormally);
    });

    test('ogni scheda di un viaggio corrisponde a una rotta con il tripId', () {
      for (final tab in [
        'today',
        'itinerary',
        'checklist',
        'expenses',
        'more',
      ]) {
        final match = appRouter.configuration.findMatch(
          Uri.parse('/trips/abc-123/$tab'),
        );
        expect(match.isError, isFalse, reason: 'scheda $tab');
        expect(match.pathParameters['tripId'], 'abc-123', reason: tab);
        expect(match.routes.last, isA<GoRoute>());
        expect((match.routes.last as GoRoute).path, tab);
      }
    });

    test('elenco e nuovo viaggio esistono ancora', () {
      expect(
        appRouter.configuration.findMatch(Uri.parse('/trips')).isError,
        isFalse,
      );
      final newTrip = appRouter.configuration.findMatch(
        Uri.parse('/trips/new'),
      );
      expect(newTrip.isError, isFalse);
      // 'new' non deve essere scambiato per un ID di viaggio.
      expect(newTrip.pathParameters.containsKey('tripId'), isFalse);
    });
  });
}
