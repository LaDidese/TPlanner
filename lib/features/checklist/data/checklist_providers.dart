import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../trips/data/trip_providers.dart';
import 'checklist_repository.dart';
import 'checklist_view.dart';

/// Il repository della checklist, sopra lo stesso database dei viaggi.
final checklistRepositoryProvider = Provider<ChecklistRepository>((ref) {
  return ChecklistRepository(ref.watch(appDatabaseProvider));
});

/// Categorie di un viaggio (parametro: tripId).
final checklistCategoriesProvider =
    StreamProvider.family<List<ChecklistCategory>, String>((ref, tripId) {
      return ref.watch(checklistRepositoryProvider).watchCategories(tripId);
    });

/// Voci di un viaggio (parametro: tripId).
final checklistItemsProvider =
    StreamProvider.family<List<ChecklistItem>, String>((ref, tripId) {
      return ref.watch(checklistRepositoryProvider).watchItems(tripId);
    });

/// Una voce (parametro: itemId).
final checklistItemProvider = StreamProvider.family<ChecklistItem?, String>((
  ref,
  itemId,
) {
  return ref.watch(checklistRepositoryProvider).watchItem(itemId);
});

/// La vista completa della checklist di un viaggio (parametro: tripId).
///
/// "In ritardo" dipende dall'ora: la UI lo calcola con `isOverdue` e
/// `clockProvider`, così la vista resta pura e non si ricostruisce da sola.
final checklistViewProvider =
    Provider.family<AsyncValue<ChecklistView>, String>((ref, tripId) {
      final categories = ref.watch(checklistCategoriesProvider(tripId));
      final items = ref.watch(checklistItemsProvider(tripId));

      for (final source in [categories, items]) {
        if (source.hasError) {
          return AsyncValue.error(source.error!, source.stackTrace!);
        }
      }
      if (!categories.hasValue || !items.hasValue) {
        return const AsyncValue.loading();
      }
      return AsyncValue.data(
        buildChecklistView(
          categories: categories.requireValue,
          items: items.requireValue,
        ),
      );
    });
