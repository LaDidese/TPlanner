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

/// Documenti di un viaggio raggruppati per voce collegata (parametro:
/// tripId): itemId → documenti, nello stesso ordine di [documentsProvider].
///
/// Serve alle righe dell'itinerario: una sola query per tutto il viaggio
/// invece di una per ogni riga. Mentre i documenti si caricano la mappa
/// è vuota (nessun pulsante biglietto).
final tripItemDocumentsProvider =
    Provider.family<Map<String, List<Document>>, String>((ref, tripId) {
      final documents = ref.watch(documentsProvider(tripId)).value ?? [];
      final byItem = <String, List<Document>>{};
      for (final doc in documents) {
        final itemId = doc.itemId;
        if (itemId != null) (byItem[itemId] ??= []).add(doc);
      }
      return byItem;
    });

/// Documenti collegati a una voce della checklist (parametro:
/// checklistItemId).
final checklistItemDocumentsProvider =
    StreamProvider.family<List<Document>, String>((ref, checklistItemId) {
      return ref
          .watch(documentRepositoryProvider)
          .watchChecklistItemDocuments(checklistItemId);
    });

/// Documenti di un viaggio raggruppati per voce di checklist collegata
/// (parametro: tripId): checklistItemId → documenti, nello stesso ordine di
/// [documentsProvider]. Mentre i documenti si caricano la mappa è vuota.
final tripChecklistDocumentsProvider =
    Provider.family<Map<String, List<Document>>, String>((ref, tripId) {
      final documents = ref.watch(documentsProvider(tripId)).value ?? [];
      final byItem = <String, List<Document>>{};
      for (final doc in documents) {
        final checklistItemId = doc.checklistItemId;
        if (checklistItemId != null) {
          (byItem[checklistItemId] ??= []).add(doc);
        }
      }
      return byItem;
    });
