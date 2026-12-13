import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/ids.dart';
import 'document_file_store.dart';

/// Unico punto di accesso ai documenti: righe nel database e file sul disco.
///
/// L'ordine è sempre lo stesso: prima il file, poi la riga. Così il database
/// non punta mai a un file che non è stato copiato.
class DocumentRepository {
  DocumentRepository(this._db, this._files);

  final AppDatabase _db;
  final DocumentFileStore _files;

  /// Documenti non cancellati di un viaggio, per titolo (senza distinguere
  /// maiuscole e minuscole).
  Stream<List<Document>> watchDocuments(String tripId) {
    final query = _db.select(_db.documents)
      ..where((d) => d.tripId.equals(tripId) & d.deletedAt.isNull())
      ..orderBy([
        (d) => OrderingTerm.asc(d.title.collate(Collate.noCase)),
        (d) => OrderingTerm.asc(d.createdAt),
      ]);
    return query.watch();
  }

  /// Un documento (o null se non esiste o è cancellato).
  Stream<Document?> watchDocument(String id) {
    final query = _db.select(_db.documents)
      ..where((d) => d.id.equals(id) & d.deletedAt.isNull());
    return query.watchSingleOrNull();
  }

  /// Documenti non cancellati collegati a una voce dell'itinerario.
  Stream<List<Document>> watchItemDocuments(String itemId) {
    final query = _db.select(_db.documents)
      ..where((d) => d.itemId.equals(itemId) & d.deletedAt.isNull())
      ..orderBy([
        (d) => OrderingTerm.asc(d.title.collate(Collate.noCase)),
        (d) => OrderingTerm.asc(d.createdAt),
      ]);
    return query.watch();
  }

  /// Documenti non cancellati collegati a una voce della checklist.
  Stream<List<Document>> watchChecklistItemDocuments(String checklistItemId) {
    final query = _db.select(_db.documents)
      ..where(
        (d) => d.checklistItemId.equals(checklistItemId) & d.deletedAt.isNull(),
      )
      ..orderBy([
        (d) => OrderingTerm.asc(d.title.collate(Collate.noCase)),
        (d) => OrderingTerm.asc(d.createdAt),
      ]);
    return query.watch();
  }

  /// Copia il file nell'app, poi crea la riga; restituisce l'ID.
  ///
  /// Se la copia fallisce non si crea niente; se fallisce la riga, il file
  /// appena copiato si cancella.
  Future<String> createDocument({
    required String tripId,
    required String sourcePath,
    required String title,
    String? itemId,
    String? checklistItemId,
  }) async {
    final id = newId();
    final fileName = await _files.import(sourcePath, id);
    try {
      await _db
          .into(_db.documents)
          .insert(
            DocumentsCompanion.insert(
              id: Value(id),
              tripId: tripId,
              title: title.trim(),
              kind: documentKindForPath(fileName)!,
              fileName: fileName,
              itemId: Value(itemId),
              checklistItemId: Value(checklistItemId),
            ),
          );
    } catch (_) {
      await _files.delete(fileName);
      rethrow;
    }
    return id;
  }

  /// Modifica titolo e voce collegata. [itemId] si scrive sempre, anche
  /// quando è null. Il collegamento alla checklist (`checklistItemId`) non
  /// si tocca: si cambia solo con [linkToChecklistItem]. La scadenza
  /// (`expiresAt`) non si tocca: l'app non la usa più, ma il valore già
  /// salvato resta com'è.
  Future<void> updateDocument(
    String id, {
    required String title,
    required String? itemId,
  }) async {
    await (_db.update(_db.documents)..where((d) => d.id.equals(id))).write(
      DocumentsCompanion(
        title: Value(title.trim()),
        itemId: Value(itemId),
        updatedAt: Value(nowUtc()),
      ),
    );
  }

  /// Sostituisce il file di un documento: scrive il nuovo file, aggiorna
  /// insieme `kind` e `fileName`, poi cancella il vecchio file se il nome è
  /// cambiato (es. pdf → png). Se la copia fallisce riga e vecchio file
  /// restano come prima.
  Future<void> replaceFile(String id, String sourcePath) async {
    final current = await (_db.select(
      _db.documents,
    )..where((d) => d.id.equals(id))).getSingle();
    final fileName = await _files.import(sourcePath, id);
    try {
      await (_db.update(_db.documents)..where((d) => d.id.equals(id))).write(
        DocumentsCompanion(
          kind: Value(documentKindForPath(fileName)!),
          fileName: Value(fileName),
          updatedAt: Value(nowUtc()),
        ),
      );
    } catch (_) {
      // La riga non è cambiata: il nuovo file (se ha un nome diverso dal
      // vecchio) resterebbe orfano. Con lo stesso nome ha già preso il
      // posto del vecchio e non si tocca.
      if (fileName != current.fileName) await _files.delete(fileName);
      rethrow;
    }
    if (current.fileName != fileName) await _files.delete(current.fileName);
  }

  /// Collega il documento a una voce, o lo scollega con null.
  Future<void> linkToItem(String id, String? itemId) async {
    await (_db.update(_db.documents)..where((d) => d.id.equals(id))).write(
      DocumentsCompanion(itemId: Value(itemId), updatedAt: Value(nowUtc())),
    );
  }

  /// Collega il documento a una voce della checklist, o lo scollega con null.
  Future<void> linkToChecklistItem(String id, String? checklistItemId) async {
    await (_db.update(_db.documents)..where((d) => d.id.equals(id))).write(
      DocumentsCompanion(
        checklistItemId: Value(checklistItemId),
        updatedAt: Value(nowUtc()),
      ),
    );
  }

  /// Cancellazione morbida della riga e file tolto subito dal disco (anche
  /// se il file non c'è più la cancellazione va avanti).
  Future<void> deleteDocument(String id) async {
    final doc = await (_db.select(
      _db.documents,
    )..where((d) => d.id.equals(id))).getSingleOrNull();
    if (doc == null) return;
    final now = nowUtc();
    await (_db.update(_db.documents)..where((d) => d.id.equals(id))).write(
      DocumentsCompanion(deletedAt: Value(now), updatedAt: Value(now)),
    );
    await _files.delete(doc.fileName);
  }
}
