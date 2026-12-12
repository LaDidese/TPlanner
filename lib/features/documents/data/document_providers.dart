import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../../../core/database/app_database.dart';
import '../../trips/data/trip_providers.dart';
import 'document_file_store.dart';
import 'document_repository.dart';

/// I file dei documenti, nella cartella Documenti dell'app (inclusa nel
/// backup del telefono). Nei test la si sostituisce con una cartella
/// temporanea.
final documentFileStoreProvider = Provider<DocumentFileStore>((ref) {
  return DocumentFileStore(getApplicationDocumentsDirectory);
});

/// Il repository dei documenti, sopra lo stesso database dei viaggi.
final documentRepositoryProvider = Provider<DocumentRepository>((ref) {
  return DocumentRepository(
    ref.watch(appDatabaseProvider),
    ref.watch(documentFileStoreProvider),
  );
});

/// Documenti di un viaggio (parametro: tripId).
final documentsProvider = StreamProvider.family<List<Document>, String>((
  ref,
  tripId,
) {
  return ref.watch(documentRepositoryProvider).watchDocuments(tripId);
});

/// Un documento (parametro: id).
final documentProvider = StreamProvider.family<Document?, String>((ref, id) {
  return ref.watch(documentRepositoryProvider).watchDocument(id);
});

/// Documenti collegati a una voce dell'itinerario (parametro: itemId).
final itemDocumentsProvider = StreamProvider.family<List<Document>, String>((
  ref,
  itemId,
) {
  return ref.watch(documentRepositoryProvider).watchItemDocuments(itemId);
});
