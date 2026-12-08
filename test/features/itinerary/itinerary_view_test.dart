import 'package:flutter_test/flutter_test.dart';

import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/features/itinerary/data/itinerary_items_table.dart';
import 'package:tplanner/features/itinerary/data/itinerary_view.dart';

// Righe costruite a mano: questa funzione non usa il database,
// quindi i test non ne hanno bisogno.

DateTime d(int day) => DateTime.utc(2027, 5, day);

/// Viaggio dal 13 al 17 maggio 2027, salvo diversa indicazione.
Trip trip({int start = 13, int end = 17}) => Trip(
  id: 'trip-1',
  createdAt: d(1),
  updatedAt: d(1),
  title: 'Toscana',
  destination: 'Firenze',
  startDate: d(start),
  endDate: d(end),
  timeZone: 'Europe/Rome',
  baseCurrency: 'EUR',
);

Stop stop(String id, int arrival, int departure, {int createdMinute = 0}) =>
    Stop(
      id: id,
      createdAt: d(1).add(Duration(minutes: createdMinute)),
      updatedAt: d(1),
      tripId: 'trip-1',
      name: id,
      arrivalDate: d(arrival),
      departureDate: d(departure),
      notes: '',
    );

ItineraryItem item(String id, int day, {int? minutes, int createdMinute = 0}) =>
    ItineraryItem(
      id: id,
      createdAt: d(1).add(Duration(minutes: createdMinute)),
      updatedAt: d(1),
      tripId: 'trip-1',
      date: d(day),
      startMinutes: minutes,
      kind: ItemKind.activity,
      title: id,
      place: '',
      notes: '',
    );

/// Riassunto leggibile delle sezioni, es. ['firenze: 13 14', '-: 15'].
/// Testo e non liste: in Dart due liste diverse con lo stesso contenuto
/// non sono uguali con `==` (si confronta l'identità, come due puntatori).
List<String> shape(ItineraryView view) => [
  for (final s in view.sections)
    '${s.stop?.id ?? '-'}: ${s.days.map((day) => day.date.day).join(' ')}',
];

void main() {
  test('senza tappe: una sezione Senza tappa con tutti i giorni', () {
    final view = buildItineraryView(trip: trip(), stops: [], items: []);

    expect(view.sections, hasLength(1));
    expect(view.sections.single.stop, isNull);
    final days = view.sections.single.days;
    expect([for (final day in days) day.dayNumber], [1, 2, 3, 4, 5]);
    expect(days.first.date, d(13));
    expect(days.last.date, d(17));
    expect(view.outOfRange, isEmpty);
  });

  test('viaggio di un giorno', () {
    final view = buildItineraryView(
      trip: trip(start: 13, end: 13),
      stops: [],
      items: [],
    );

    expect(shape(view), ['-: 13']);
    expect(view.sections.single.days.single.dayNumber, 1);
  });

  test('giorno di trasferimento va alla tappa di arrivo', () {
    final view = buildItineraryView(
      trip: trip(),
      stops: [stop('firenze', 13, 15), stop('siena', 15, 16)],
      items: [],
    );

    expect(shape(view), ['firenze: 13 14', 'siena: 15 16', '-: 17']);
  });

  test('a parità di arrivo vince la tappa creata prima', () {
    final view = buildItineraryView(
      trip: trip(),
      stops: [
        stop('seconda', 13, 17, createdMinute: 5),
        stop('prima', 13, 17, createdMinute: 1),
      ],
      items: [],
    );

    expect(shape(view), ['prima: 13 14 15 16 17']);
  });

  test('ritorno nella stessa città: due sezioni separate', () {
    final view = buildItineraryView(
      trip: trip(),
      stops: [
        stop('roma-1', 13, 14),
        stop('napoli', 15, 15),
        stop('roma-2', 16, 17),
      ],
      items: [],
    );

    expect(shape(view), ['roma-1: 13 14', 'napoli: 15', 'roma-2: 16 17']);
  });

  test('giorni consecutivi della stessa tappa in una sola sezione', () {
    final view = buildItineraryView(
      trip: trip(),
      stops: [stop('firenze', 14, 16)],
      items: [],
    );

    expect(shape(view), ['-: 13', 'firenze: 14 15 16', '-: 17']);
    // I numeri dei giorni continuano attraverso le sezioni.
    expect(view.sections[1].days.first.dayNumber, 2);
  });

  test('voce alle 00:00 è con orario', () {
    final view = buildItineraryView(
      trip: trip(),
      stops: [],
      items: [item('mezzanotte', 13, minutes: 0)],
    );

    final day = view.sections.single.days.first;
    expect([for (final i in day.timed) i.id], ['mezzanotte']);
    expect(day.untimed, isEmpty);
  });

  test(
    'ordine: con orario per minuti poi createdAt, senza orario per createdAt',
    () {
      final view = buildItineraryView(
        trip: trip(),
        stops: [],
        items: [
          item('libera-b', 14, createdMinute: 9),
          item('cena', 14, minutes: 1170),
          item('museo-2', 14, minutes: 600, createdMinute: 2),
          item('libera-a', 14, createdMinute: 3),
          item('museo-1', 14, minutes: 600, createdMinute: 1),
          item('treno', 14, minutes: 492),
        ],
      );

      final day = view.sections.single.days[1];
      expect(
        [for (final i in day.timed) i.id],
        ['treno', 'museo-1', 'museo-2', 'cena'],
      );
      expect([for (final i in day.untimed) i.id], ['libera-a', 'libera-b']);
    },
  );

  test('voci fuori dalle date vanno in outOfRange', () {
    final view = buildItineraryView(
      trip: trip(),
      stops: [],
      items: [
        item('dopo', 20),
        item('prima', 10, minutes: 600),
        item('dentro', 15),
      ],
    );

    final allDayItems = [
      for (final s in view.sections)
        for (final day in s.days) ...[...day.timed, ...day.untimed],
    ];
    expect([for (final i in allDayItems) i.id], ['dentro']);
    expect([for (final i in view.outOfRange) i.id], ['prima', 'dopo']);
  });

  test('tappa assente (cancellata): i suoi giorni vanno in Senza tappa', () {
    // Le tappe cancellate non arrivano alla funzione: la lista è vuota.
    final view = buildItineraryView(
      trip: trip(),
      stops: [],
      items: [item('uffizi', 14, minutes: 600)],
    );

    expect(shape(view), ['-: 13 14 15 16 17']);
    expect(view.sections.single.days[1].timed.single.id, 'uffizi');
  });

  group('aiuti per le card e il dettaglio del giorno', () {
    final view = buildItineraryView(
      trip: trip(),
      stops: [stop('firenze', 13, 15), stop('siena', 15, 16)],
      items: [
        item('gelato', 14),
        item('uffizi', 14, minutes: 600),
        item('cena', 14, minutes: 1200),
      ],
    );

    test('days elenca tutti i giorni in ordine', () {
      expect(view.days.map((day) => day.date.day), [13, 14, 15, 16, 17]);
    });

    test('items mette prima le voci con orario, poi le altre', () {
      expect(view.days[1].items.map((i) => i.id), ['uffizi', 'cena', 'gelato']);
    });

    test('stopOf restituisce la tappa del giorno, o null', () {
      expect(view.stopOf(d(13))?.id, 'firenze');
      expect(view.stopOf(d(15))?.id, 'siena');
      expect(view.stopOf(d(17)), isNull);
    });
  });
}
