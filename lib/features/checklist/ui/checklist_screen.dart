import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/app/theme.dart';
import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/core/utils/clock.dart';
import 'package:tplanner/core/widgets/text_validation.dart';
import 'package:tplanner/features/checklist/data/checklist_providers.dart';
import 'package:tplanner/features/checklist/data/checklist_view.dart';
import 'package:tplanner/features/checklist/ui/category_name_dialog.dart';
import 'package:tplanner/features/checklist/ui/checklist_item_row.dart';
import 'package:tplanner/features/checklist/ui/checklist_section_view.dart';
import 'package:tplanner/features/checklist/ui/quick_add_row.dart';
import 'package:tplanner/l10n/app_localizations.dart';

/// Le azioni del menu ⋮ in cima alla pagina.
enum _TopAction { newCategory, reorder }

/// La scheda Checklist: una sezione per categoria (nell'ordine scelto),
/// ognuna con le sue voci da spuntare. In cima il totale "fatte/totali"
/// e il menu con Nuova categoria e Ordina categorie.
///
/// Quali categorie sono chiuse e quali gruppi "Completate" sono aperti
/// vale finché la pagina resta aperta: non si salva nel database.
class ChecklistScreen extends ConsumerStatefulWidget {
  const ChecklistScreen({super.key, required this.tripId});

  final String tripId;

  @override
  ConsumerState<ChecklistScreen> createState() => _ChecklistScreenState();
}

class _ChecklistScreenState extends ConsumerState<ChecklistScreen> {
  /// Durata della barra in basso con Annulla.
  static const _undoDuration = Duration(seconds: 4);

  /// ID delle categorie chiuse.
  final _collapsed = <String>{};

  /// ID delle categorie con il gruppo "Completate" aperto.
  final _completedOpen = <String>{};

  /// Voci appena eliminate con lo swipe: le nascondo subito, perché la
  /// riga (Dismissible) deve sparire prima che il database risponda.
  final _hidden = <String>{};

  String get _tripId => widget.tripId;

  String get _base => '/trips/$_tripId/checklist';

  /// Esegue una scrittura sul database; se non riesce lo dice in basso.
  Future<void> _write(Future<void> Function() action) =>
      action().catchError((Object e) {
        if (mounted) showSaveError(context, e);
      });

  /// Mostra in basso [message] con Annulla, al posto della barra di prima.
  void _showUndo(String message, Future<void> Function() undo) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          duration: _undoDuration,
          // Con un'azione la barra resterebbe finché non la si tocca.
          persist: false,
          action: SnackBarAction(
            label: AppLocalizations.of(context).formCancel,
            onPressed: () => _write(undo),
          ),
        ),
      );
  }

  /// Spunta o toglie la spunta; dopo una spunta, la barra con Annulla.
  Future<void> _setDone(ChecklistItem item, bool done) async {
    final repo = ref.read(checklistRepositoryProvider);
    final l10n = AppLocalizations.of(context);
    try {
      await repo.setDone(item.id, done);
    } catch (e) {
      if (mounted) showSaveError(context, e);
      return;
    }
    if (!done || !mounted) return;
    _showUndo(
      l10n.checklistItemCompletedSnack(item.title),
      () => repo.setDone(item.id, false),
    );
  }

  /// Elimina subito (niente conferma) e offre Annulla.
  Future<void> _delete(ChecklistItem item) async {
    final repo = ref.read(checklistRepositoryProvider);
    final l10n = AppLocalizations.of(context);
    setState(() => _hidden.add(item.id));
    try {
      await repo.deleteItem(item.id);
    } catch (e) {
      if (mounted) {
        setState(() => _hidden.remove(item.id));
        showSaveError(context, e);
      }
      return;
    }
    if (!mounted) return;
    _showUndo(l10n.checklistItemDeletedSnack(item.title), () async {
      await repo.restoreItem(item.id);
      if (mounted) setState(() => _hidden.remove(item.id));
    });
  }

  /// Chiede il nome e crea una categoria in fondo. Restituisce il suo ID,
  /// o null se l'utente annulla o il salvataggio non riesce.
  Future<String?> _newCategory() async {
    // Il repository si legge prima dell'attesa: dopo, la pagina potrebbe
    // non esserci più.
    final repo = ref.read(checklistRepositoryProvider);
    final name = await showCategoryNameDialog(context);
    if (name == null) return null;
    try {
      return await repo.createCategory(tripId: _tripId, name: name);
    } catch (e) {
      if (mounted) showSaveError(context, e);
      return null;
    }
  }

  /// Il pulsante +: senza categorie, prima se ne crea una e poi si apre
  /// il modulo della voce già su quella.
  Future<void> _newItem(ChecklistView? view) async {
    if (view != null && view.sections.isEmpty) {
      final id = await _newCategory();
      if (id != null && mounted) {
        context.go('$_base/items/new?category=$id');
      }
      return;
    }
    context.go('$_base/items/new');
  }

  Future<void> _onTopAction(_TopAction action) async {
    switch (action) {
      case _TopAction.newCategory:
        await _newCategory();
      case _TopAction.reorder:
        context.go('$_base/categories');
    }
  }

  Future<void> _onCategoryAction(
    ChecklistSection section,
    ChecklistCategoryAction action,
  ) async {
    final category = section.category;
    final repo = ref.read(checklistRepositoryProvider);
    switch (action) {
      case ChecklistCategoryAction.addItem:
        context.go('$_base/items/new?category=${category.id}');
      case ChecklistCategoryAction.rename:
        final name = await showCategoryNameDialog(
          context,
          initialName: category.name,
        );
        if (name == null || !mounted) return;
        await _write(() => repo.renameCategory(category.id, name));
      case ChecklistCategoryAction.delete:
        // Si chiede conferma solo se ci sono voci da perdere.
        if (section.totalCount > 0) {
          final confirmed = await _confirmDelete(section);
          if (confirmed != true || !mounted) return;
        }
        await _write(() => repo.deleteCategory(category.id));
    }
  }

  Future<bool?> _confirmDelete(ChecklistSection section) {
    final l10n = AppLocalizations.of(context);
    return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(
          l10n.checklistDeleteCategoryConfirm(
            section.totalCount,
            section.category.name,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.formCancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            child: Text(l10n.checklistDeleteCategory),
          ),
        ],
      ),
    );
  }

  /// La sezione senza le voci appena eliminate con lo swipe.
  ChecklistSection _visible(ChecklistSection section) {
    if (_hidden.isEmpty) return section;
    bool shown(ChecklistItem i) => !_hidden.contains(i.id);
    return ChecklistSection(
      category: section.category,
      active: section.active.where(shown).toList(),
      completed: section.completed.where(shown).toList(),
    );
  }

  void _toggle(Set<String> set, String id) => setState(() {
    if (!set.remove(id)) set.add(id);
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final viewAsync = ref.watch(checklistViewProvider(_tripId));
    // "Adesso" serve per le scadenze passate; la vista non lo conosce.
    final now = ref.watch(clockProvider)();
    final view = viewAsync.value;

    // Uno Scaffold interno solo per il pulsante +: la barra in alto con il
    // nome del viaggio è già nella cornice (TripShell).
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        // Finché la vista non è caricata non so se esistono categorie:
        // meglio non fare nulla che aprire il modulo sbagliato.
        onPressed: view == null ? null : () => _newItem(view),
        icon: const Icon(Icons.add),
        label: Text(l10n.checklistItemNew),
      ),
      body: viewAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(child: Text(error.toString())),
        data: (view) => Column(
          children: [
            _Toolbar(
              done: view.doneCount,
              total: view.totalCount,
              onAction: _onTopAction,
            ),
            Expanded(
              child: view.sections.isEmpty
                  ? _NoCategories(onNew: _newCategory)
                  : ListView(
                      padding: const EdgeInsets.only(
                        bottom: AppSpacing.fabClearance,
                      ),
                      children: [
                        for (final section in view.sections)
                          ChecklistSectionView(
                            key: ValueKey(section.category.id),
                            section: _visible(section),
                            collapsed: _collapsed.contains(section.category.id),
                            completedOpen: _completedOpen.contains(
                              section.category.id,
                            ),
                            onToggleCollapsed: () =>
                                _toggle(_collapsed, section.category.id),
                            onToggleCompleted: () =>
                                _toggle(_completedOpen, section.category.id),
                            onAction: (a) => _onCategoryAction(section, a),
                            activeFooter: QuickAddRow(
                              tripId: widget.tripId,
                              categoryId: section.category.id,
                            ),
                            itemBuilder: (item) => ChecklistItemRow(
                              item: item,
                              overdue: isOverdue(item, now),
                              onToggle: (done) => _setDone(item, done),
                              onDelete: () => _delete(item),
                              onTap: () =>
                                  context.go('$_base/items/${item.id}'),
                            ),
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Riga in cima: titolo della scheda, totale "fatte/totali" e menu ⋮.
class _Toolbar extends StatelessWidget {
  const _Toolbar({
    required this.done,
    required this.total,
    required this.onAction,
  });

  final int done;
  final int total;
  final ValueChanged<_TopAction> onAction;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(left: AppSpacing.page, right: 4, top: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              l10n.tabChecklist,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium,
            ),
          ),
          Text(
            l10n.checklistProgress(done, total),
            style: theme.textTheme.labelLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          PopupMenuButton<_TopAction>(
            icon: const Icon(Icons.more_vert),
            onSelected: onAction,
            itemBuilder: (context) => [
              PopupMenuItem(
                value: _TopAction.newCategory,
                child: Text(l10n.checklistNewCategory),
              ),
              PopupMenuItem(
                value: _TopAction.reorder,
                child: Text(l10n.checklistReorderCategories),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Stato vuoto quando l'utente ha cancellato tutte le categorie.
class _NoCategories extends StatelessWidget {
  const _NoCategories({required this.onNew});

  final VoidCallback onNew;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.checklist_outlined,
              size: 64,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(height: 16),
            Text(
              l10n.checklistNoCategories,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge,
            ),
            const SizedBox(height: 16),
            FilledButton.tonalIcon(
              onPressed: onNew,
              icon: const Icon(Icons.create_new_folder_outlined),
              label: Text(l10n.checklistNewCategory),
            ),
          ],
        ),
      ),
    );
  }
}
