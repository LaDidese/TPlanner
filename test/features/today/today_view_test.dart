import 'package:flutter_test/flutter_test.dart';

import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/features/checklist/data/checklist_tables.dart';
import 'package:tplanner/features/itinerary/data/itinerary_items_table.dart';
import 'package:tplanner/features/today/data/today_view.dart';

// Dati scritti a mano: la vista è pura, niente database.

DateTime d(int day, [int month = 3]) => DateTime.utc(2027, month, day);

Trip trip() => Trip(
  id: 't',
  createdAt: d(1),
  updatedAt: d(1),
  title: 'Viaggio',
  destination: 'Roma',
  startDate: d(20),
  endDate: d(25),
  timeZone: 'Europe/Rome',
  baseCurrency: 'EUR',
);

Stop stop(String id, int arrival, int departure, {int created = 0}) => Stop(
  id: id,
  createdAt: d(1).add(Duration(minutes: created)),
  updatedAt: d(1),
  tripId: 't',
  name: id,
  arrivalDate: d(arrival),
  departureDate: d(departure),
  notes: '',
);

ItineraryItem item(String id, int day, {int? minutes, int created = 0}) =>
    ItineraryItem(
      id: id,
      createdAt: d(1).add(Duration(minutes: created)),
      updatedAt: d(1),
      tripId: 't',
      date: d(day),
      startMinutes: minutes,
      kind: ItemKind.activity,
      title: id,
      place: '',
      notes: '',
    );

ChecklistCategory cat(
  String id,
  int position, {
  ChecklistCategoryKind kind = ChecklistCategoryKind.during,
  String sortMode = 'due',
}) => ChecklistCategory(
  id: id,
  createdAt: d(1),
  updatedAt: d(1),
  tripId: 't',
  name: id,
  kind: kind,
  position: position,
  sortMode: sortMode,
);

ChecklistItem todo(
  String id, {
  String categoryId = 'a',
  DateTime? due,
  bool done = false,
  int created = 0,
  int position = 0,
}) => ChecklistItem(
  id: id,
  createdAt: d(1).add(Duration(minutes: created)),
  updatedAt: d(1),
  tripId: 't',
  categoryId: categoryId,
  title: id,
  dueDate: due,
  done: done,
  position: position,
);

TodayView build({
  required DateTime now,
  List<Stop> stops = const [],
  List<ItineraryItem> items = const [],
  List<ChecklistCategory> categories = const [],
  List<ChecklistItem> todos = const [],
}) => buildTodayView(
  trip: trip(),
  stops: stops,
  items: items,
  categories: categories,
  checklistItems: todos,
  nowLocal: now,
);

List<String> ids(Iterable<ItineraryItem> l) => [for (final i in l) i.id];

void main() {
  test('before: giorni mancanti e prima tappa nel radar', () {
    final view = build(
      now: DateTime(2027, 3, 8, 9),
      stops: [stop('b', 23, 25), stop('a', 20, 22)],
      items: [item('x', 20, minutes: 600)],
    );
    expect(view.phase, TodayPhase.before);
    expect(view.daysUntilStart, 12);
    expect(view.radarStop!.id, 'a');
    expect(view.stop, isNull);
    expect(view.dayNumber, isNull);
    expect(view.current, isNull);
    expect(view.laterTimed, isEmpty);
    expect(view.untimed, isEmpty);
  });

  group('during', () {
    final items = [
      item('dieci', 21, minutes: 600),
      item('tredici', 21, minutes: 780),
      item('altro-giorno', 22, minutes: 700),
    ];

    test('prima di tutto: la prima è PROSSIMO', () {
      final view = build(now: DateTime(2027, 3, 21, 8), items: items);
      expect(view.phase, TodayPhase.during);
      expect(view.daysUntilStart, 0);
      expect(view.dayNumber, 2);
      expect(view.totalDays, 6);
      expect(view.current!.item.id, 'dieci');
      expect(view.current!.isNext, isTrue);
      expect(ids(view.laterTimed), ['tredici']);
    });

    test('dopo l\'inizio: in corso', () {
      final view = build(now: DateTime(2027, 3, 21, 11), items: items);
      expect(view.current!.item.id, 'dieci');
      expect(view.current!.isNext, isFalse);
      expect(ids(view.laterTimed), ['tredici']);
    });

    test('oltre 3 ore non è più in corso', () {
      final only = [item('nove', 21, minutes: 540)];
      final late = build(now: DateTime(2027, 3, 21, 12, 59), items: only);
      expect(late.current, isNull);
      final ok = build(now: DateTime(2027, 3, 21, 11, 59), items: only);
      expect(ok.current!.item.id, 'nove');
      // Esattamente 3 ore dopo l'inizio non è più in corso.
      final edge = build(now: DateTime(2027, 3, 21, 12), items: only);
      expect(edge.current, isNull);
    });

    test('quella delle 13 iniziata sostituisce quella delle 10', () {
      final view = build(now: DateTime(2027, 3, 21, 13), items: items);
      expect(view.current!.item.id, 'tredici');
      expect(view.current!.isNext, isFalse);
      expect(view.laterTimed, isEmpty);
    });

    test('senza orario: in untimed, mai in current', () {
      final view = build(
        now: DateTime(2027, 3, 21, 8),
        items: [item('libera', 21), item('libera2', 21, created: 1)],
      );
      expect(view.current, isNull);
      expect(ids(view.untimed), ['libera', 'libera2']);
    });

    test('giorno di trasferimento: tappa d\'arrivo', () {
      final view = build(
        now: DateTime(2027, 3, 22, 8),
        stops: [stop('a', 20, 22), stop('b', 22, 25)],
      );
      expect(view.stop!.id, 'b');
      expect(view.radarStop!.id, 'b');
    });
  });

  test('after: ultima tappa e itinerario vuoto', () {
    final view = build(
      now: DateTime(2027, 3, 26, 10),
      stops: [stop('a', 20, 22), stop('b', 23, 25)],
      items: [item('x', 25, minutes: 600), item('y', 25)],
    );
    expect(view.phase, TodayPhase.after);
    expect(view.radarStop!.id, 'b');
    expect(view.stop, isNull);
    expect(view.current, isNull);
    expect(view.laterTimed, isEmpty);
    expect(view.untimed, isEmpty);
  });

  test('todos: scadute prima, poi oggi; fatte, future, senza data escluse', () {
    final view = build(
      now: DateTime(2027, 3, 21, 8),
      categories: [cat('a', 0), cat('b', 1)],
      todos: [
        todo('oggi-a', due: d(21)),
        todo('ieri-b', categoryId: 'b', due: d(20)),
        todo('oggi-b', categoryId: 'b', due: d(21)),
        todo('ieri-a', due: d(20), created: 5),
        todo('fatta', due: d(20), done: true),
        todo('domani', due: d(22)),
        todo('senza'),
      ],
    );
    expect(
      [for (final t in view.todos) t.id],
      ['ieri-a', 'ieri-b', 'oggi-a', 'oggi-b'],
    );
  });

  test('todos presenti anche prima del viaggio', () {
    final view = build(
      now: DateTime(2027, 3, 8, 9),
      categories: [cat('a', 0)],
      todos: [todo('x', due: d(8))],
    );
    expect(view.todos, hasLength(1));
  });

  test('senza tappe radarStop è null; senza dati isEmpty', () {
    final before = build(now: DateTime(2027, 3, 8, 9));
    expect(before.radarStop, isNull);
    expect(before.isEmpty, isTrue);
    final during = build(now: DateTime(2027, 3, 21, 9));
    expect(during.isEmpty, isTrue);
    final withStop = build(
      now: DateTime(2027, 3, 21, 9),
      stops: [stop('a', 20, 25)],
    );
    expect(withStop.isEmpty, isFalse);
  });

  group('preparation', () {
    // Preparazione in ordine manuale: l'ordine della Checklist è position.
    final categories = [
      cat('p', 0, kind: ChecklistCategoryKind.preparation, sortMode: 'manual'),
      cat('a', 1),
    ];
    List<String> prepIds(TodayView v) => [for (final t in v.preparation) t.id];
    List<String> todoIds(TodayView v) => [for (final t in v.todos) t.id];

    test('prima della partenza: in ritardo, con scadenza, senza data', () {
      final view = build(
        now: DateTime(2027, 3, 8, 9),
        categories: categories,
        todos: [
          todo('senza-2', categoryId: 'p', position: 2),
          todo('futura-12', categoryId: 'p', due: d(12), position: 1),
          todo('oggi', categoryId: 'p', due: d(8), position: 3),
          todo('ritardo-5', categoryId: 'p', due: d(5), position: 4),
          todo('senza-0', categoryId: 'p', position: 0),
          todo('ritardo-2', categoryId: 'p', due: d(2), position: 5),
          todo('fatta', categoryId: 'p', due: d(2), done: true),
          todo('fatta-senza', categoryId: 'p', done: true),
        ],
      );
      expect(prepIds(view), [
        'ritardo-2',
        'ritardo-5',
        'oggi',
        'futura-12',
        'senza-0',
        'senza-2',
      ]);
      // Le voci di preparazione non vanno mai in Da fare oggi.
      expect(view.todos, isEmpty);
      expect(view.isEmpty, isFalse);
    });

    test('il giorno prima c\'è anche una voce in ritardo', () {
      final view = build(
        now: DateTime(2027, 3, 19, 9),
        categories: categories,
        todos: [todo('ritardo', categoryId: 'p', due: d(10))],
      );
      expect(prepIds(view), ['ritardo']);
      expect(view.todos, isEmpty);
    });

    test('dal primo giorno di viaggio sparisce, anche se non spuntata', () {
      final prep = [
        todo('ritardo', categoryId: 'p', due: d(10)),
        todo('oggi', categoryId: 'p', due: d(20)),
        todo('senza', categoryId: 'p'),
      ];
      final during = build(
        now: DateTime(2027, 3, 20, 0, 1),
        categories: categories,
        todos: prep,
      );
      expect(during.preparation, isEmpty);
      expect(during.todos, isEmpty);
      final after = build(
        now: DateTime(2027, 3, 26, 9),
        categories: categories,
        todos: prep,
      );
      expect(after.preparation, isEmpty);
      expect(after.todos, isEmpty);
    });

    test('voce di Durante in ritardo prima della partenza: in todos', () {
      final view = build(
        now: DateTime(2027, 3, 8, 9),
        categories: categories,
        todos: [
          todo('durante', due: d(7)),
          todo('prep', categoryId: 'p', due: d(7)),
        ],
      );
      expect(todoIds(view), ['durante']);
      expect(prepIds(view), ['prep']);
    });

    test('solo preparazione: la pagina non è vuota', () {
      final view = build(
        now: DateTime(2027, 3, 8, 9),
        categories: categories,
        todos: [todo('senza', categoryId: 'p')],
      );
      expect(view.isEmpty, isFalse);
    });
  });
}
