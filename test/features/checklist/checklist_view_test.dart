import 'package:flutter_test/flutter_test.dart';

import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/features/checklist/data/checklist_tables.dart';
import 'package:tplanner/features/checklist/data/checklist_view.dart';

ChecklistCategory cat(String id, int position, {String sortMode = 'due'}) =>
    ChecklistCategory(
      id: id,
      createdAt: DateTime.utc(2027, 1, 1),
      updatedAt: DateTime.utc(2027, 1, 1),
      tripId: 't',
      name: id,
      kind: ChecklistCategoryKind.preparation,
      position: position,
      sortMode: sortMode,
    );

ChecklistItem item(
  String id, {
  String categoryId = 'a',
  DateTime? dueDate,
  bool done = false,
  int created = 0,
  int position = 0,
  DateTime? completedAt,
}) => ChecklistItem(
  id: id,
  createdAt: DateTime.utc(2027, 1, 1, 0, created),
  updatedAt: DateTime.utc(2027, 1, 1),
  tripId: 't',
  categoryId: categoryId,
  title: id,
  dueDate: dueDate,
  done: done,
  completedAt: completedAt,
  position: position,
);

void main() {
  group('buildChecklistView', () {
    test('ordina le attive per scadenza, le fatte a parte', () {
      final view = buildChecklistView(
        categories: [cat('a', 0)],
        items: [
          item('fatta2', done: true, created: 6),
          item('senza2', created: 5),
          item('scad-tardi', dueDate: DateTime.utc(2027, 3, 1), created: 1),
          item('fatta1', done: true, created: 4),
          item('senza1', created: 3),
          item('scad-presto', dueDate: DateTime.utc(2027, 2, 1), created: 2),
        ],
      );
      final section = view.sections.single;
      expect(section.active.map((i) => i.id), [
        'scad-presto',
        'scad-tardi',
        'senza1',
        'senza2',
      ]);
      expect(section.completed.map((i) => i.id), ['fatta1', 'fatta2']);
    });

    test('modo manuale: attive per position, a parità creazione', () {
      final view = buildChecklistView(
        categories: [cat('a', 0, sortMode: 'manual')],
        items: [
          item('c', position: 2, dueDate: DateTime.utc(2027, 1, 1)),
          item('b2', position: 1, created: 2),
          item('a', position: 0),
          item('b1', position: 1, created: 1),
        ],
      );
      expect(view.sections.single.active.map((i) => i.id), [
        'a',
        'b1',
        'b2',
        'c',
      ]);
    });

    test('le fatte vanno per completedAt decrescente', () {
      final view = buildChecklistView(
        categories: [cat('a', 0)],
        items: [
          item('vecchia', done: true, completedAt: DateTime.utc(2027, 1, 1)),
          item('nuova', done: true, completedAt: DateTime.utc(2027, 1, 3)),
          item('media', done: true, completedAt: DateTime.utc(2027, 1, 2)),
        ],
      );
      expect(view.sections.single.completed.map((i) => i.id), [
        'nuova',
        'media',
        'vecchia',
      ]);
    });

    test('conteggi per sezione e totali, categoria vuota presente', () {
      final view = buildChecklistView(
        categories: [cat('a', 0), cat('b', 1), cat('c', 2)],
        items: [
          item('1', done: true),
          item('2'),
          item('3', categoryId: 'b', done: true),
        ],
      );
      expect(view.sections.map((s) => s.category.id), ['a', 'b', 'c']);
      expect(view.sections[0].doneCount, 1);
      expect(view.sections[1].doneCount, 1);
      expect(view.sections[2].active, isEmpty);
      expect(view.sections[2].completed, isEmpty);
      expect(view.doneCount, 2);
      expect(view.totalCount, 3);
    });

    test('ignora le voci con categoria sconosciuta', () {
      final view = buildChecklistView(
        categories: [cat('a', 0)],
        items: [
          item('1'),
          item('x', categoryId: 'zzz'),
        ],
      );
      expect(view.totalCount, 1);
    });
  });

  group('isOverdue', () {
    final now = DateTime(2027, 1, 10, 12);
    test('scadenza ieri: in ritardo', () {
      expect(
        isOverdue(item('i', dueDate: DateTime.utc(2027, 1, 9)), now),
        true,
      );
    });
    test('scadenza oggi: no', () {
      expect(
        isOverdue(item('i', dueDate: DateTime.utc(2027, 1, 10)), now),
        false,
      );
    });
    test('fatta e passata: no', () {
      expect(
        isOverdue(
          item('i', dueDate: DateTime.utc(2027, 1, 9), done: true),
          now,
        ),
        false,
      );
    });
    test('senza scadenza: no', () {
      expect(isOverdue(item('i'), now), false);
    });
    test('usa il giorno locale anche subito dopo mezzanotte', () {
      final late = DateTime(2027, 1, 10, 0, 30);
      expect(
        isOverdue(item('i', dueDate: DateTime.utc(2027, 1, 9)), late),
        true,
      );
      expect(
        isOverdue(item('i', dueDate: DateTime.utc(2027, 1, 10)), late),
        false,
      );
    });
  });
}
