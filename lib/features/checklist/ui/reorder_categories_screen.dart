import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/core/widgets/text_validation.dart';
import 'package:tplanner/features/checklist/data/checklist_providers.dart';
import 'package:tplanner/l10n/app_localizations.dart';

/// Pagina per riordinare le categorie della checklist trascinandole per
/// la maniglia. L'ordine si salva a ogni spostamento.
class ReorderCategoriesScreen extends ConsumerStatefulWidget {
  const ReorderCategoriesScreen({super.key, required this.tripId});

  final String tripId;

  @override
  ConsumerState<ReorderCategoriesScreen> createState() =>
      _ReorderCategoriesScreenState();
}

class _ReorderCategoriesScreenState
    extends ConsumerState<ReorderCategoriesScreen> {
  /// L'ultimo ordine scelto qui (ID delle categorie). Serve a mostrarlo
  /// subito, senza aspettare che il database lo rimandi indietro.
  List<String>? _order;

  /// Le categorie nell'ordine scelto qui, se lo conosce per tutte;
  /// altrimenti (es. una categoria aggiunta altrove) quello del database.
  List<ChecklistCategory> _shown(List<ChecklistCategory> fromDb) {
    final order = _order;
    if (order == null ||
        order.length != fromDb.length ||
        !fromDb.every((c) => order.contains(c.id))) {
      return fromDb;
    }
    return [...fromDb]
      ..sort((a, b) => order.indexOf(a.id).compareTo(order.indexOf(b.id)));
  }

  Future<void> _move(
    List<ChecklistCategory> shown,
    int oldIndex,
    int newIndex,
  ) async {
    // [newIndex] è già la posizione finale (onReorderItem la corregge).
    final ids = [for (final c in shown) c.id];
    ids.insert(newIndex, ids.removeAt(oldIndex));
    setState(() => _order = ids);
    try {
      await ref.read(checklistRepositoryProvider).reorderCategories(ids);
    } catch (e) {
      if (!mounted) return;
      // Torno all'ordine del database e lo dico.
      setState(() => _order = null);
      showSaveError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final categories = ref.watch(checklistCategoriesProvider(widget.tripId));

    return Scaffold(
      appBar: AppBar(title: Text(l10n.checklistReorderCategories)),
      body: categories.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(child: Text(error.toString())),
        data: (fromDb) {
          if (fromDb.isEmpty) {
            return Center(child: Text(l10n.checklistNoCategories));
          }
          final shown = _shown(fromDb);
          return ReorderableListView(
            // Si trascina solo dalla maniglia a destra, così lo
            // scorrimento dell'elenco resta normale.
            buildDefaultDragHandles: false,
            padding: const EdgeInsets.symmetric(vertical: 8),
            onReorderItem: (oldIndex, newIndex) =>
                _move(shown, oldIndex, newIndex),
            children: [
              for (final (i, category) in shown.indexed)
                ListTile(
                  key: ValueKey(category.id),
                  minTileHeight: 56,
                  title: Text(category.name),
                  trailing: ReorderableDragStartListener(
                    index: i,
                    child: const Padding(
                      // Area di tocco di almeno 48 px.
                      padding: EdgeInsets.all(12),
                      child: Icon(Icons.drag_handle),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
