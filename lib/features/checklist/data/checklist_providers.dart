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

/// Crea le due categorie fisse del viaggio se mancano (parametro: tripId).
///
/// La Checklist lo legge all'apertura: il provider non si scarta da solo,
/// quindi la scrittura avviene una volta per viaggio finché l'app resta
/// aperta, non a ogni ricostruzione della pagina.
final checklistFixedCategoriesProvider = FutureProvider.family<void, String>((
  ref,
  tripId,
) {
  return ref.read(checklistRepositoryProvider).ensureFixedCategories(tripId);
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

/// Cosa è chiuso e cosa è aperto nella checklist di un viaggio.
class ChecklistFolds {
  const ChecklistFolds({
    this.collapsed = const {},
    this.completedOpen = const {},
  });

  /// ID delle categorie chiuse.
  final Set<String> collapsed;

  /// ID delle categorie con il gruppo "Completate" aperto.
  final Set<String> completedOpen;
}

/// Tiene [ChecklistFolds] di un viaggio. Vive in memoria finché l'app
/// resta aperta (il provider non si scarta da solo): uscendo dal viaggio e
/// rientrando le categorie restano come le si era lasciate. Non va nel
/// database.
class ChecklistFoldsNotifier extends Notifier<ChecklistFolds> {
  ChecklistFoldsNotifier(this.tripId);

  /// Il viaggio a cui si riferisce (parametro della famiglia).
  final String tripId;

  @override
  ChecklistFolds build() => const ChecklistFolds();

  /// Chiude la categoria se è aperta, la apre se è chiusa.
  void toggleCollapsed(String categoryId) => state = ChecklistFolds(
    collapsed: _toggled(state.collapsed, categoryId),
    completedOpen: state.completedOpen,
  );

  /// Apre o chiude il gruppo "Completate" della categoria.
  void toggleCompleted(String categoryId) => state = ChecklistFolds(
    collapsed: state.collapsed,
    completedOpen: _toggled(state.completedOpen, categoryId),
  );

  static Set<String> _toggled(Set<String> set, String id) =>
      set.contains(id) ? ({...set}..remove(id)) : {...set, id};
}

/// Categorie chiuse e gruppi "Completate" aperti (parametro: tripId).
final checklistFoldsProvider =
    NotifierProvider.family<ChecklistFoldsNotifier, ChecklistFolds, String>(
      ChecklistFoldsNotifier.new,
    );
