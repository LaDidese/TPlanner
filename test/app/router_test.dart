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

    test('le sottopagine dell\'itinerario hanno una rotta con il tripId', () {
      for (final path in [
        'items/new',
        'items/x1',
        'stops',
        'stops/new',
        'stops/s1',
      ]) {
        final match = appRouter.configuration.findMatch(
          Uri.parse('/trips/abc/itinerary/$path'),
        );
        expect(match.isError, isFalse, reason: path);
        expect(match.pathParameters['tripId'], 'abc', reason: path);
      }
    });

    test('items/new e stops/new non sono scambiati per un ID', () {
      final newItem = appRouter.configuration.findMatch(
        Uri.parse('/trips/abc/itinerary/items/new'),
      );
      expect(newItem.pathParameters.containsKey('itemId'), isFalse);
      final item = appRouter.configuration.findMatch(
        Uri.parse('/trips/abc/itinerary/items/x1'),
      );
      expect(item.pathParameters['itemId'], 'x1');
      final newStop = appRouter.configuration.findMatch(
        Uri.parse('/trips/abc/itinerary/stops/new'),
      );
      expect(newStop.pathParameters.containsKey('stopId'), isFalse);
    });

    test('le sottopagine della checklist hanno una rotta con il tripId', () {
      for (final path in ['items/new', 'items/x1', 'categories']) {
        final match = appRouter.configuration.findMatch(
          Uri.parse('/trips/abc/checklist/$path'),
        );
        expect(match.isError, isFalse, reason: path);
        expect(match.pathParameters['tripId'], 'abc', reason: path);
      }
    });
  });
}
