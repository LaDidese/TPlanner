import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:tplanner/core/map/geo_point.dart';
import 'package:tplanner/core/places/place_search.dart';
import 'package:tplanner/core/places/place_suggester.dart';

/// Ricerca finta: registra i testi chiesti e risponde solo quando il test
/// completa il Completer corrispondente (come azionare a mano un interrupt).
class FakeSearch implements PlaceSearch {
  final texts = <String>[];
  final completers = <Completer<List<Place>>>[];

  @override
  Future<List<Place>> search(String text) {
    texts.add(text);
    final c = Completer<List<Place>>();
    completers.add(c);
    return c.future;
  }
}

Place place(String name) =>
    Place(name: name, detail: '', position: const GeoPoint(1, 2));

void main() {
  late FakeSearch search;
  late PlaceSuggester suggester;

  // Dentro testWidgets il tempo è finto: avanza solo con tester.pump(Duration).
  // `now` legge lo stesso orologio finto, così resta coerente con i Timer.
  void setUpSuggester(WidgetTester tester) {
    search = FakeSearch();
    suggester = PlaceSuggester(search, now: () => tester.binding.clock.now());
    addTearDown(suggester.dispose);
  }

  testWidgets('sotto i 3 caratteri nessuna richiesta', (tester) async {
    setUpSuggester(tester);
    suggester.query('Se');
    await tester.pump(const Duration(seconds: 2));
    expect(search.texts, isEmpty);
    expect(suggester.value, isA<SuggestionsIdle>());
  });

  testWidgets('una sola richiesta 500 ms dopo l\'ultimo tasto', (tester) async {
    setUpSuggester(tester);
    suggester.query('Sen');
    await tester.pump(const Duration(milliseconds: 100));
    suggester.query('Send');
    await tester.pump(const Duration(milliseconds: 100));
    suggester.query('Senda');
    await tester.pump(const Duration(milliseconds: 499));
    expect(search.texts, isEmpty);
    await tester.pump(const Duration(milliseconds: 1));
    expect(search.texts, ['Senda']);
    expect(suggester.value, isA<SuggestionsLoading>());
  });

  testWidgets('al massimo una richiesta al secondo', (tester) async {
    setUpSuggester(tester);
    suggester.query('Sendai');
    await tester.pump(const Duration(milliseconds: 500));
    expect(search.texts, ['Sendai']);
    search.completers[0].complete([place('Sendai')]);
    await tester.pump(const Duration(milliseconds: 100));

    suggester.query('Tokyo'); // a 600 ms dalla prima query
    await tester.pump(const Duration(milliseconds: 500)); // t = 1100
    expect(search.texts, ['Sendai'], reason: 'ancora meno di 1 s dalla prima');
    await tester.pump(const Duration(milliseconds: 399)); // t = 1499
    expect(search.texts, ['Sendai']);
    await tester.pump(const Duration(milliseconds: 1)); // t = 1500
    expect(search.texts, ['Sendai', 'Tokyo']);
  });

  testWidgets('un nuovo tasto toglie subito i risultati vecchi', (
    tester,
  ) async {
    setUpSuggester(tester);
    suggester.query('Sendai');
    await tester.pump(const Duration(milliseconds: 500));
    search.completers[0].complete([place('Sendai')]);
    await tester.pump();
    expect(suggester.value, isA<SuggestionsFound>());

    suggester.query('Sendai-');
    // Subito, senza aspettare il debounce: niente lista vecchia da toccare.
    expect(suggester.value, isA<SuggestionsLoading>());
  });

  testWidgets('la risposta vecchia non sovrascrive la nuova', (tester) async {
    setUpSuggester(tester);
    suggester.query('Sendai');
    await tester.pump(const Duration(milliseconds: 500));
    suggester.query('Tokyo');
    await tester.pump(const Duration(milliseconds: 1000));
    expect(search.texts, ['Sendai', 'Tokyo']);

    search.completers[1].complete([place('Tokyo')]);
    await tester.pump();
    search.completers[0].complete([place('Sendai')]); // arriva in ritardo
    await tester.pump();

    final state = suggester.value as SuggestionsFound;
    expect(state.places.single.name, 'Tokyo');
  });

  testWidgets('la risposta vecchia in errore non cambia lo stato', (
    tester,
  ) async {
    setUpSuggester(tester);
    suggester.query('Sendai');
    await tester.pump(const Duration(milliseconds: 500));
    suggester.query('Tokyo');
    await tester.pump(const Duration(milliseconds: 1000));
    search.completers[1].complete([place('Tokyo')]);
    await tester.pump();
    search.completers[0].completeError(const PlaceSearchException('x'));
    await tester.pump();
    expect(suggester.value, isA<SuggestionsFound>());
  });

  testWidgets('cancellando il testo la risposta in ritardo è ignorata', (
    tester,
  ) async {
    setUpSuggester(tester);
    suggester.query('Sendai');
    await tester.pump(const Duration(milliseconds: 500));
    expect(suggester.value, isA<SuggestionsLoading>());

    suggester.query('');
    expect(suggester.value, isA<SuggestionsIdle>());
    search.completers[0].complete([place('Sendai')]);
    await tester.pump();
    expect(suggester.value, isA<SuggestionsIdle>());
  });

  testWidgets('clear() ignora la risposta in corso', (tester) async {
    setUpSuggester(tester);
    suggester.query('Sendai');
    await tester.pump(const Duration(milliseconds: 500));
    suggester.clear();
    search.completers[0].complete([place('Sendai')]);
    await tester.pump();
    expect(suggester.value, isA<SuggestionsIdle>());
  });

  testWidgets('errore → Unavailable', (tester) async {
    setUpSuggester(tester);
    suggester.query('Sendai');
    await tester.pump(const Duration(milliseconds: 500));
    search.completers[0].completeError(const PlaceSearchException('rete'));
    await tester.pump();
    expect(suggester.value, isA<SuggestionsUnavailable>());
  });

  testWidgets('lista vuota → Found([])', (tester) async {
    setUpSuggester(tester);
    suggester.query('Sendai');
    await tester.pump(const Duration(milliseconds: 500));
    search.completers[0].complete([]);
    await tester.pump();
    final state = suggester.value as SuggestionsFound;
    expect(state.places, isEmpty);
  });

  testWidgets('risposta vecchia durante l\'attesa del nuovo testo è ignorata', (
    tester,
  ) async {
    setUpSuggester(tester);
    suggester.query('Sendai');
    await tester.pump(const Duration(milliseconds: 500));
    expect(suggester.value, isA<SuggestionsLoading>());

    suggester.query('Sendai-s'); // la richiesta in volo non è più attuale
    await tester.pump(const Duration(milliseconds: 100));
    search.completers[0].complete([place('Sendai')]);
    await tester.pump();
    expect(suggester.value, isA<SuggestionsLoading>());
  });

  testWidgets('un errore qualunque → Unavailable, senza errori non gestiti', (
    tester,
  ) async {
    setUpSuggester(tester);
    suggester.query('Sendai');
    await tester.pump(const Duration(milliseconds: 500));
    search.completers[0].completeError(StateError('inatteso'));
    await tester.pump();
    expect(suggester.value, isA<SuggestionsUnavailable>());
  });

  testWidgets('dispose cancella il timer in attesa', (tester) async {
    final s = PlaceSuggester(
      search = FakeSearch(),
      now: () => tester.binding.clock.now(),
    );
    s.query('Sendai');
    s.dispose();
    await tester.pump(const Duration(seconds: 2));
    expect(search.texts, isEmpty);
  });
}
