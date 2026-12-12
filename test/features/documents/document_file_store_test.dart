import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:tplanner/features/documents/data/document_file_store.dart';
import 'package:tplanner/features/documents/data/documents_table.dart';

void main() {
  late Directory tmp;
  late Directory base;
  late DocumentFileStore store;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('tplanner_store_');
    base = Directory('${tmp.path}/app');
    await base.create();
    store = DocumentFileStore(() async => base);
  });

  tearDown(() => tmp.delete(recursive: true));

  /// Crea un file sorgente fuori dalla cartella dell'app.
  Future<File> source(String name, List<int> bytes) async {
    final file = File('${tmp.path}/$name');
    await file.writeAsBytes(bytes);
    return file;
  }

  /// I file presenti nella cartella documenti (vuota se non esiste).
  List<String> storedNames() {
    final dir = Directory('${base.path}/documents');
    if (!dir.existsSync()) return [];
    return dir.listSync().map((e) => e.uri.pathSegments.last).toList();
  }

  test('documentKindForPath', () {
    expect(documentKindForPath('/a/b/Biglietto.PDF'), DocumentKind.pdf);
    expect(documentKindForPath('qr.jpeg'), DocumentKind.image);
    expect(documentKindForPath('foto.HEIC'), DocumentKind.image);
    expect(documentKindForPath('foto.webp'), DocumentKind.image);
    expect(documentKindForPath('lettera.docx'), isNull);
    expect(documentKindForPath('senza_estensione'), isNull);
  });

  test('import di un pdf: <id>.pdf con gli stessi byte', () async {
    final src = await source('Biglietto.pdf', [1, 2, 3, 4, 5]);
    final name = await store.import(src.path, 'abc');
    expect(name, 'abc.pdf');
    final copied = await store.fileFor(name);
    expect(copied.path, '${base.path}/documents/abc.pdf');
    expect(await copied.readAsBytes(), [1, 2, 3, 4, 5]);
    // L'originale resta dov'era.
    expect(await src.exists(), isTrue);
  });

  test('estensione maiuscola: salvata in minuscolo', () async {
    final src = await source('QR.PNG', [9, 9]);
    expect(await store.import(src.path, 'abc'), 'abc.png');
    expect(storedNames(), ['abc.png']);
  });

  test('.docx: UnsupportedDocumentException e nessun file', () async {
    final src = await source('lettera.docx', [1]);
    await expectLater(
      store.import(src.path, 'abc'),
      throwsA(isA<UnsupportedDocumentException>()),
    );
    expect(storedNames(), isEmpty);
  });

  test('file oltre 50 MB: DocumentTooLargeException e nessun file', () async {
    // File sparso (truncate allunga il file senza scriverlo): occupa poco
    // sul disco ma ha la dimensione richiesta.
    final file = File('${tmp.path}/grande.pdf');
    final raf = await file.open(mode: FileMode.write);
    await raf.truncate(maxDocumentBytes + 1);
    await raf.close();
    await expectLater(
      store.import(file.path, 'abc'),
      throwsA(isA<DocumentTooLargeException>()),
    );
    expect(storedNames(), isEmpty);
  });

  test('esattamente 50 MB è accettato', () async {
    final file = File('${tmp.path}/limite.pdf');
    final raf = await file.open(mode: FileMode.write);
    await raf.truncate(maxDocumentBytes);
    await raf.close();
    expect(await store.import(file.path, 'abc'), 'abc.pdf');
  });

  test('sorgente inesistente: eccezione e nessun file', () async {
    await expectLater(
      store.import('${tmp.path}/sparito.pdf', 'abc'),
      throwsA(isA<FileSystemException>()),
    );
    expect(storedNames(), isEmpty);
  });

  test('delete toglie il file e non fallisce se manca', () async {
    final src = await source('a.pdf', [1]);
    final name = await store.import(src.path, 'abc');
    await store.delete(name);
    expect(storedNames(), isEmpty);
    await store.delete(name);
    await store.delete('mai-esistito.pdf');
  });
}
