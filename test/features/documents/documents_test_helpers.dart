import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:tplanner/features/documents/data/document_source_picker.dart';

/// Selettore finto: restituisce i percorsi scelti dal test (null =
/// l'utente ha annullato) e conta le chiamate.
class FakeDocumentSourcePicker implements DocumentSourcePicker {
  String? file;
  String? photo;
  int fileCalls = 0;
  int photoCalls = 0;

  @override
  Future<String?> pickFile() async {
    fileCalls++;
    return file;
  }

  @override
  Future<String?> pickPhoto() async {
    photoCalls++;
    return photo;
  }
}

/// Fa girare davvero il disco e il database (I/O vero, fuori dal tempo
/// finto del test) e ridisegna, più volte: copiare un file richiede più
/// di un giro.
Future<void> settleIo(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
  await tester.pump(const Duration(milliseconds: 500));
}

/// Crea il file [name] con [bytes] in [dir] e ne restituisce il percorso.
String writeSource(Directory dir, String name, [List<int> bytes = const [1]]) {
  final file = File('${dir.path}/$name')..writeAsBytesSync(bytes);
  return file.path;
}

/// Crea il file [name] di [length] byte senza scriverli davvero (file
/// "sparso"): serve a provare il limite dei 50 MB in un attimo.
String writeBigSource(Directory dir, String name, int length) {
  final file = File('${dir.path}/$name');
  final raf = file.openSync(mode: FileMode.write)..truncateSync(length);
  raf.closeSync();
  return file.path;
}
