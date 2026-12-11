import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/app/theme.dart';
import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/core/utils/clock.dart';
import 'package:tplanner/core/widgets/text_validation.dart';
import 'package:tplanner/features/checklist/data/checklist_providers.dart';
import 'package:tplanner/features/checklist/data/checklist_view.dart';
import 'package:tplanner/features/checklist/ui/category_name_dialog.dart';
import 'package:tplanner/l10n/app_localizations.dart';

/// Le azioni dei menu ⋮ della pagina.
enum _TopAction { newCategory, reorder }

enum _CategoryAction { addItem, rename, delete }

/// La scheda Checklist: una sezione per categoria (nell'ordine scelto),
/// ognuna con le sue voci da spuntare. In cima il totale "fatte/totali"
/// e il menu con Nuova categoria e Ordina categorie.
class ChecklistScreen extends ConsumerWidget {
  const ChecklistScreen({super.key, required this.tripId});

  final String tripId;

  String get _base => '/trips/$tripId/checklist';

  /// Esegue una scrittura sul database; se non riesce lo dice in basso.
  Future<void> _write(BuildContext context, Future<void> Function() action) =>
      action().catchError((Object e) {
        if (context.mounted) showSaveError(context, e);
      });

  /// Chiede il nome e crea una categoria in fondo. Restituisce il suo ID,
  /// o null se l'utente annulla o il salvataggio non riesce.
  Future<String?> _newCategory(BuildContext context, WidgetRef ref) async {
    // Il repository si legge prima dell'attesa: dopo, la pagina potrebbe
    // non esserci più.
    final repo = ref.read(checklistRepositoryProvider);
    final name = await showCategoryNameDialog(context);
    if (name == null) return null;
    try {
      return await repo.createCategory(tripId: tripId, name: name);
    } catch (e) {
      if (context.mounted) showSaveError(context, e);
      return null;
    }
  }

  /// Il pulsante +: senza categorie, prima se ne crea una e poi si apre
  /// il modulo della voce già su quella.
  Future<void> _newItem(
    BuildContext context,
    WidgetRef ref,
    ChecklistView? view,
  ) async {
    if (view != null && view.sections.isEmpty) {
      final id = await _newCategory(context, ref);
      if (id != null && context.mounted) {
        context.go('$_base/items/new?category=$id');
      }
      return;
    }
    context.go('$_base/items/new');
  }

  Future<void> _onTopAction(
    BuildContext context,
    WidgetRef ref,
    _TopAction action,
  ) async {
    switch (action) {
      case _TopAction.newCategory:
        await _newCategory(context, ref);
      case _TopAction.reorder:
        context.go('$_base/categories');
    }
  }

  Future<void> _onCategoryAction(
    BuildContext context,
    WidgetRef ref,
    ChecklistSection section,
    _CategoryAction action,
  ) async {
    final category = section.category;
    final repo = ref.read(checklistRepositoryProvider);
    switch (action) {
      case _CategoryAction.addItem:
        context.go('$_base/items/new?category=${category.id}');
      case _CategoryAction.rename:
        final name = await showCategoryNameDialog(
          context,
          initialName: category.name,
        );
        if (name == null || !context.mounted) return;
        await _write(context, () => repo.renameCategory(category.id, name));
      case _CategoryAction.delete:
        // Si chiede conferma solo se ci sono voci da perdere.
        if (section.totalCount > 0) {
          final confirmed = await _confirmDelete(context, section);
          if (confirmed != true || !context.mounted) return;
        }
        await _write(context, () => repo.deleteCategory(category.id));
    }
  }

  Future<bool?> _confirmDelete(BuildContext context, ChecklistSection section) {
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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final viewAsync = ref.watch(checklistViewProvider(tripId));
    // "Adesso" serve per le scadenze passate; la vista non lo conosce.
    final now = ref.watch(clockProvider)();
    final view = viewAsync.value;

    // Uno Scaffold interno solo per il pulsante +: la barra in alto con il
    // nome del viaggio è già nella cornice (TripShell).
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        // Finché la vista non è caricata non so se esistono categorie:
        // meglio non fare nulla che aprire il modulo sbagliato.
        onPressed: view == null ? null : () => _newItem(context, ref, view),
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
              onAction: (a) => _onTopAction(context, ref, a),
            ),
            Expanded(
              child: view.sections.isEmpty
                  ? _NoCategories(onNew: () => _newCategory(context, ref))
                  : ListView(
                      padding: const EdgeInsets.only(
                        bottom: AppSpacing.fabClearance,
                      ),
                      children: [
                        for (final section in view.sections) ...[
                          _SectionHeader(
                            section: section,
                            onAction: (a) =>
                                _onCategoryAction(context, ref, section, a),
                          ),
                          if (section.totalCount == 0)
                            const _EmptySection()
                          else
                            for (final item in [
                              ...section.active,
                              ...section.completed,
                            ])
                              _ItemRow(
                                item: item,
                                overdue: isOverdue(item, now),
                                onToggle: (done) => _write(
                                  context,
                                  () => ref
                                      .read(checklistRepositoryProvider)
                                      .setDone(item.id, done),
                                ),
                                onTap: () =>
                                    context.go('$_base/items/${item.id}'),
                              ),
                        ],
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

/// Intestazione di una categoria: nome, "fatte/totali" e menu ⋮.
class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.section, required this.onAction});

  final ChecklistSection section;
  final ValueChanged<_CategoryAction> onAction;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(left: AppSpacing.page, right: 4, top: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              section.category.name,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleSmall?.copyWith(
                color: colors.primary,
              ),
            ),
          ),
          Text(
            l10n.checklistProgress(section.doneCount, section.totalCount),
            style: theme.textTheme.labelMedium?.copyWith(
              color: colors.onSurfaceVariant,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          PopupMenuButton<_CategoryAction>(
            icon: const Icon(Icons.more_vert),
            onSelected: onAction,
            itemBuilder: (context) => [
              PopupMenuItem(
                value: _CategoryAction.addItem,
                child: Text(l10n.checklistAddItemHere),
              ),
              PopupMenuItem(
                value: _CategoryAction.rename,
                child: Text(l10n.checklistRenameCategory),
              ),
              PopupMenuItem(
                value: _CategoryAction.delete,
                child: Text(l10n.checklistDeleteCategory),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// "Nessuna voce" sotto una categoria vuota.
class _EmptySection extends StatelessWidget {
  const _EmptySection();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.page,
        4,
        AppSpacing.page,
        12,
      ),
      child: Text(
        AppLocalizations.of(context).checklistCategoryEmpty,
        style: theme.textTheme.bodyMedium?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

/// Una voce: casella da spuntare, titolo (grigio e barrato se fatta) e,
/// sotto, la scadenza; se è passata, in rosso con il triangolo d'avviso.
class _ItemRow extends StatelessWidget {
  const _ItemRow({
    required this.item,
    required this.overdue,
    required this.onToggle,
    required this.onTap,
  });

  final ChecklistItem item;
  final bool overdue;
  final ValueChanged<bool> onToggle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final locale = Localizations.localeOf(context).toString();
    final due = item.dueDate;
    // La scadenza è la mezzanotte UTC del giorno: DateFormat legge i campi
    // della data così come sono, quindi mostra il giorno giusto.
    final dueColor = overdue ? colors.error : colors.onSurfaceVariant;

    return ListTile(
      // ListTile non unisce le etichette dei figli: senza semanticLabel
      // VoiceOver direbbe solo "casella" senza dire quale voce.
      leading: Checkbox(
        value: item.done,
        semanticLabel: item.title,
        onChanged: (value) => onToggle(value ?? false),
      ),
      title: Text(
        item.title,
        style: theme.textTheme.bodyLarge?.copyWith(
          color: item.done ? colors.onSurfaceVariant : null,
          decoration: item.done ? TextDecoration.lineThrough : null,
        ),
      ),
      subtitle: due == null
          ? null
          : Row(
              spacing: 4,
              children: [
                if (overdue)
                  Icon(Icons.warning_amber, size: 16, color: colors.error),
                // Flexible: con testo grande va a capo invece di sforare.
                Flexible(
                  child: Text(
                    l10n.checklistDueDate(DateFormat.MMMd(locale).format(due)),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: dueColor,
                    ),
                  ),
                ),
              ],
            ),
      onTap: onTap,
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
