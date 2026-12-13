import 'dart:io';

import 'documents_table.dart';

/// Estensioni accettate, in minuscolo.
const documentExtensions = {'pdf', 'png', 'jpg', 'jpeg', 'heic', 'webp'};

/// Dimensione massima di un documento: 50 MB.
const maxDocumentBytes = 52428800;

/// Errore: il file non è un PDF né un'immagine accettata.
class UnsupportedDocumentException implements Exception {
  UnsupportedDocumentException(this.path);

  final String path;

  @override
  String toString() => 'Formato non accettato: $path';
}

/// Errore: il file supera [maxDocumentBytes].
class DocumentTooLargeException implements Exception {
  DocumentTooLargeException(this.bytes);

  /// Dimensione del file scelto.
  final int bytes;

  @override
  String toString() => 'File troppo grande: $bytes byte';
}

/// Estensione del file in minuscolo, senza punto ('' se non c'è).
String _extensionOf(String path) {
  final name = path.split(Platform.pathSeparator).last.split('/').last;
  final dot = name.lastIndexOf('.');
  return dot <= 0 ? '' : name.substring(dot + 1).toLowerCase();
}

/// Tipo del documento ricavato dall'estensione, o null se non è accettata.
DocumentKind? documentKindForPath(String path) {
  final ext = _extensionOf(path);
  if (!documentExtensions.contains(ext)) return null;
  return ext == 'pdf' ? DocumentKind.pdf : DocumentKind.image;
}

/// I file dei documenti sul disco, nella cartella `documents/` dell'app.
///
/// [baseDir] restituisce la cartella che contiene `documents/`: nell'app è
/// la cartella Documenti (`getApplicationDocumentsDirectory`), nei test una
/// cartella temporanea. Nel database va solo il nome restituito da
/// [import], mai il percorso assoluto.
class DocumentFileStore {
  DocumentFileStore(this._baseDir);

  final Future<Directory> Function() _baseDir;

  Future<Directory> _documentsDir() async =>
      Directory('${(await _baseDir()).path}/documents');

  /// Copia [sourcePath] in `documents/<id>.<ext>` (estensione in minuscolo)
  /// e restituisce il nome del file.
  ///
  /// Lancia [UnsupportedDocumentException] o [DocumentTooLargeException]
  /// prima di scrivere; se la sorgente non esiste lancia l'errore del
  /// sistema ([FileSystemException]). La copia passa da un file temporaneo
  /// rinominato alla fine: se qualcosa va storto il file parziale si
  /// cancella e un file già presente con lo stesso nome resta intatto.
  Future<String> import(String sourcePath, String id) async {
    if (documentKindForPath(sourcePath) == null) {
      throw UnsupportedDocumentException(sourcePath);
    }
    final source = File(sourcePath);
    final bytes = await source.length();
    if (bytes > maxDocumentBytes) throw DocumentTooLargeException(bytes);

    final dir = await _documentsDir();
    await dir.create(recursive: true);
    final fileName = '$id.${_extensionOf(sourcePath)}';
    final partial = File('${dir.path}/.$fileName.part');
    try {
      await source.copy(partial.path);
      await partial.rename('${dir.path}/$fileName');
    } catch (_) {
      if (await partial.exists()) await partial.delete();
      rethrow;
    }
    return fileName;
  }

  /// Il file di un documento (può non esistere più sul disco).
  Future<File> fileFor(String fileName) async =>
      File('${(await _documentsDir()).path}/$fileName');

  /// Cancella il file; se manca già non fa nulla.
  Future<void> delete(String fileName) async {
    final file = await fileFor(fileName);
    if (await file.exists()) await file.delete();
  }
}
