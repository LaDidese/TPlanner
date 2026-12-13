import 'dart:io';

import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/features/checklist/data/checklist_repository.dart';
import 'package:tplanner/features/documents/data/document_file_store.dart';
import 'package:tplanner/features/documents/data/document_repository.dart';
import 'package:tplanner/features/documents/data/documents_table.dart';

import '../../helpers/fixed_categories.dart';

void main() {
  late AppDatabase db;
  late Directory tmp;
  late Directory base;
  late DocumentRepository repo;

  setUp(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    db = AppDatabase(NativeDatabase.memory());
    tmp = await Directory.systemTemp.createTemp('tplanner_docs_');
    base = Directory('${tmp.path}/app');
    await base.create();
    repo = DocumentRepository(db, DocumentFileStore(() async => base));
  });

  tearDown(() async {
    await db.close();
    await tmp.delete(recursive: true);
  });

  Future<String> source(String name, List<int> bytes) async {
    final file = File('${tmp.path}/$name');
    await file.writeAsBytes(bytes);
    return file.path;
  }

  File stored(String name) => File('${base.path}/documents/$name');

  test('createDocument copia il file e crea la riga', () async {
    final path = await source('Biglietto.pdf', [1, 2, 3]);
    final id = await repo.createDocument(
      tripId: 't',
      sourcePath: path,
      title: '  Biglietto ',
      itemId: 'item-1',
    );

    final doc = (await repo.watchDocuments('t').first).single;
    expect(doc.id, id);
    expect(doc.title, 'Biglietto');
    expect(doc.kind, DocumentKind.pdf);
    expect(doc.fileName, '$id.pdf');
    expect(doc.itemId, 'item-1');
    expect(doc.expiresAt, isNull);
    expect(await stored('$id.pdf').readAsBytes(), [1, 2, 3]);

    expect((await repo.watchDocument(id).first)?.id, id);
    expect((await repo.watchItemDocuments('item-1').first).map((d) => d.id), [
      id,
    ]);
    expect(await repo.watchDocuments('altro').first, isEmpty);
  });

  test('immagine: kind image', () async {
    final path = await source('qr.JPG', [7]);
    final id = await repo.createDocument(
      tripId: 't',
      sourcePath: path,
      title: 'QR',
    );
    final doc = (await repo.watchDocument(id).first)!;
    expect(doc.kind, DocumentKind.image);
    expect(doc.fileName, '$id.jpg');
  });

  test('sorgente inesistente: eccezione, nessun file, nessuna riga', () async {
    await expectLater(
      repo.createDocument(
        tripId: 't',
        sourcePath: '${tmp.path}/sparito.pdf',
        title: 'X',
      ),
      throwsA(isA<FileSystemException>()),
    );
    expect(await db.select(db.documents).get(), isEmpty);
    final dir = Directory('${base.path}/documents');
    expect(dir.existsSync() ? dir.listSync() : [], isEmpty);
  });

  test('formato non accettato: nessuna riga', () async {
    final path = await source('lettera.docx', [1]);
    await expectLater(
      repo.createDocument(tripId: 't', sourcePath: path, title: 'X'),
      throwsA(isA<UnsupportedDocumentException>()),
    );
    expect(await db.select(db.documents).get(), isEmpty);
  });

  test(
    'updateDocument scrive titolo e voce (anche null), lascia expiresAt',
    () async {
      final path = await source('a.pdf', [1]);
      final id = await repo.createDocument(
        tripId: 't',
        sourcePath: path,
        title: 'A',
        itemId: 'item-1',
      );
      // La scadenza non si imposta più dall'app: la scrivo direttamente.
      await (db.update(db.documents)..where((d) => d.id.equals(id))).write(
        DocumentsCompanion(expiresAt: Value(DateTime.utc(2027, 4, 10))),
      );
      final before = (await repo.watchDocument(id).first)!;
      await Future<void>.delayed(const Duration(milliseconds: 5));

      await repo.updateDocument(id, title: ' B ', itemId: null);
      final after = (await repo.watchDocument(id).first)!;
      expect(after.title, 'B');
      expect(after.itemId, isNull);
      expect(after.expiresAt, DateTime.utc(2027, 4, 10));
      expect(after.updatedAt.isAfter(before.updatedAt), isTrue);

      await repo.updateDocument(id, title: 'B', itemId: 'item-2');
      final again = (await repo.watchDocument(id).first)!;
      expect(again.itemId, 'item-2');
    },
  );

  test('replaceFile pdf → png: kind, fileName e vecchio file tolto', () async {
    final id = await repo.createDocument(
      tripId: 't',
      sourcePath: await source('a.pdf', [1]),
      title: 'A',
    );
    final before = (await repo.watchDocument(id).first)!;
    await Future<void>.delayed(const Duration(milliseconds: 5));

    await repo.replaceFile(id, await source('nuovo.png', [4, 2]));

    final doc = (await repo.watchDocument(id).first)!;
    expect(doc.kind, DocumentKind.image);
    expect(doc.fileName, '$id.png');
    expect(doc.updatedAt.isAfter(before.updatedAt), isTrue);
    expect(await stored('$id.png').readAsBytes(), [4, 2]);
    expect(stored('$id.pdf').existsSync(), isFalse);
  });

  test('replaceFile con la stessa estensione sovrascrive il file', () async {
    final id = await repo.createDocument(
      tripId: 't',
      sourcePath: await source('a.pdf', [1]),
      title: 'A',
    );
    await repo.replaceFile(id, await source('b.pdf', [2, 2]));
    final doc = (await repo.watchDocument(id).first)!;
    expect(doc.fileName, '$id.pdf');
    expect(await stored('$id.pdf').readAsBytes(), [2, 2]);
  });

  test('replaceFile fallito: riga e vecchio file intatti', () async {
    final id = await repo.createDocument(
      tripId: 't',
      sourcePath: await source('a.pdf', [1]),
      title: 'A',
    );
    await expectLater(
      repo.replaceFile(id, await source('b.docx', [2])),
      throwsA(isA<UnsupportedDocumentException>()),
    );
    final doc = (await repo.watchDocument(id).first)!;
    expect(doc.fileName, '$id.pdf');
    expect(await stored('$id.pdf').readAsBytes(), [1]);
  });

  test('linkToItem collega e scollega', () async {
    final id = await repo.createDocument(
      tripId: 't',
      sourcePath: await source('a.pdf', [1]),
      title: 'A',
    );
    await repo.linkToItem(id, 'item-1');
    expect((await repo.watchItemDocuments('item-1').first).single.id, id);
    await repo.linkToItem(id, null);
    expect(await repo.watchItemDocuments('item-1').first, isEmpty);
    expect((await repo.watchDocument(id).first)!.itemId, isNull);
  });

  test('createDocument salva checklistItemId', () async {
    final id = await repo.createDocument(
      tripId: 't',
      sourcePath: await source('a.pdf', [1]),
      title: 'A',
      checklistItemId: 'check-1',
    );
    final doc = (await repo.watchDocument(id).first)!;
    expect(doc.checklistItemId, 'check-1');
    expect(doc.itemId, isNull);
  });

  test('linkToChecklistItem collega, scollega e aggiorna updatedAt', () async {
    final id = await repo.createDocument(
      tripId: 't',
      sourcePath: await source('a.pdf', [1]),
      title: 'A',
    );
    final before = (await repo.watchDocument(id).first)!.updatedAt;
    await Future<void>.delayed(const Duration(milliseconds: 5));
    await repo.linkToChecklistItem(id, 'check-1');
    final linked = (await repo.watchDocument(id).first)!;
    expect(linked.checklistItemId, 'check-1');
    expect(linked.updatedAt.isAfter(before), isTrue);
    expect(
      (await repo.watchChecklistItemDocuments('check-1').first).single.id,
      id,
    );
    await repo.linkToChecklistItem(id, null);
    expect(await repo.watchChecklistItemDocuments('check-1').first, isEmpty);
    expect((await repo.watchDocument(id).first)!.checklistItemId, isNull);
  });

  test('watchChecklistItemDocuments esclude i documenti cancellati', () async {
    final id = await repo.createDocument(
      tripId: 't',
      sourcePath: await source('a.pdf', [1]),
      title: 'A',
      checklistItemId: 'check-1',
    );
    await repo.deleteDocument(id);
    expect(await repo.watchChecklistItemDocuments('check-1').first, isEmpty);
  });

  test('updateDocument lascia invariato checklistItemId', () async {
    final id = await repo.createDocument(
      tripId: 't',
      sourcePath: await source('a.pdf', [1]),
      title: 'A',
      checklistItemId: 'check-1',
    );
    await repo.updateDocument(id, title: 'B', itemId: 'item-1');
    final doc = (await repo.watchDocument(id).first)!;
    expect(doc.checklistItemId, 'check-1');
    expect(doc.itemId, 'item-1');
  });

  test(
    'deleteItem e restoreItem della checklist non toccano il link',
    () async {
      final checklist = ChecklistRepository(db);
      final catId = await fixedCategoryId(db, 't');
      final checkId = await checklist.createItem(
        tripId: 't',
        categoryId: catId,
        title: 'Passaporto',
      );
      final id = await repo.createDocument(
        tripId: 't',
        sourcePath: await source('a.pdf', [1]),
        title: 'A',
        checklistItemId: checkId,
      );
      await checklist.deleteItem(checkId);
      expect((await repo.watchDocument(id).first)!.checklistItemId, checkId);
      await checklist.restoreItem(checkId);
      final doc = (await repo.watchDocument(id).first)!;
      expect(doc.checklistItemId, checkId);
      expect(
        (await repo.watchChecklistItemDocuments(checkId).first).single.id,
        id,
      );
    },
  );

  test('deleteDocument: deletedAt e file tolto', () async {
    final id = await repo.createDocument(
      tripId: 't',
      sourcePath: await source('a.pdf', [1]),
      title: 'A',
      itemId: 'item-1',
    );
    await repo.deleteDocument(id);

    expect(await repo.watchDocuments('t').first, isEmpty);
    expect(await repo.watchDocument(id).first, isNull);
    expect(await repo.watchItemDocuments('item-1').first, isEmpty);
    final row = await (db.select(
      db.documents,
    )..where((d) => d.id.equals(id))).getSingle();
    expect(row.deletedAt, isNotNull);
    expect(row.updatedAt, row.deletedAt);
    expect(stored('$id.pdf').existsSync(), isFalse);
  });

  test('deleteDocument con il file già sparito va a buon fine', () async {
    final id = await repo.createDocument(
      tripId: 't',
      sourcePath: await source('a.pdf', [1]),
      title: 'A',
    );
    await stored('$id.pdf').delete();
    await repo.deleteDocument(id);
    expect(await repo.watchDocument(id).first, isNull);
  });

  test('watchDocuments: ordine per titolo', () async {
    for (final title in ['b', 'C', 'a']) {
      await repo.createDocument(
        tripId: 't',
        sourcePath: await source('$title.pdf', [1]),
        title: title,
      );
    }
    expect((await repo.watchDocuments('t').first).map((d) => d.title), [
      'a',
      'b',
      'C',
    ]);
  });

  test('replaceFile con estensione diversa: se la riga fallisce il nuovo '
      'file si cancella e il vecchio resta', () async {
    final pdf = await source('a.pdf', [1]);
    final id = await repo.createDocument(
      tripId: 't',
      sourcePath: pdf,
      title: 'A',
    );
    // Fa fallire ogni modifica della riga.
    await db.customStatement(
      'CREATE TRIGGER blocca BEFORE UPDATE ON documents '
      "BEGIN SELECT RAISE(ABORT, 'no'); END",
    );
    final png = await source('b.png', [2]);

    await expectLater(repo.replaceFile(id, png), throwsA(anything));

    expect(stored('$id.png').existsSync(), isFalse);
    expect(stored('$id.pdf').existsSync(), isTrue);
  });
}
