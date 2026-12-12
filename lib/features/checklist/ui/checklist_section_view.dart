import 'package:material_ui/material_ui.dart';

import 'package:tplanner/app/theme.dart';
import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/features/checklist/data/checklist_tables.dart';
import 'package:tplanner/features/checklist/data/checklist_view.dart';
import 'package:tplanner/l10n/app_localizations.dart';

/// Le azioni del menu ⋮ di una categoria.
enum ChecklistCategoryAction { addItem, rename, delete, sortByDue, sortManual }

/// Una categoria della checklist: intestazione richiudibile, voci da fare
/// e, in fondo, il gruppo "Completate (N)" che si apre con un tocco.
///
/// Lo stato aperto/chiuso arriva da fuori (tenuto in memoria);
/// le righe delle voci le costruisce [itemBuilder].
class ChecklistSectionView extends StatelessWidget {
  const ChecklistSectionView({
    super.key,
    required this.section,
    required this.collapsed,
    required this.completedOpen,
    required this.onToggleCollapsed,
    required this.onToggleCompleted,
    required this.onAction,
    required this.itemBuilder,
    this.activeFooter,
  });

  final ChecklistSection section;

  /// Categoria chiusa: si vede solo l'intestazione, con i conteggi.
  final bool collapsed;

  /// Gruppo "Completate" aperto.
  final bool completedOpen;
  final VoidCallback onToggleCollapsed;
  final VoidCallback onToggleCompleted;
  final ValueChanged<ChecklistCategoryAction> onAction;
  final Widget Function(ChecklistItem item) itemBuilder;

  /// Posto in fondo alle voci da fare (per l'aggiunta veloce). Con la
  /// categoria chiusa resta montato ma nascosto, per non perderne lo stato.
  final Widget? activeFooter;

  @override
  Widget build(BuildContext context) {
    final completed = section.completed;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ChecklistSectionHeader(
          section: section,
          collapsed: collapsed,
          onToggle: onToggleCollapsed,
          onAction: onAction,
        ),
        if (!collapsed) ...[
          if (section.totalCount == 0) const _EmptySection(),
          for (final item in section.active) itemBuilder(item),
        ],
        // Il piede resta montato (nascosto) anche a categoria chiusa: così
        // quanto scritto nell'aggiunta veloce non si perde.
        if (activeFooter != null)
          Visibility(
            key: const ValueKey('activeFooter'),
            visible: !collapsed,
            maintainState: true,
            child: activeFooter!,
          ),
        if (!collapsed) ...[
          if (completed.isNotEmpty) ...[
            _CompletedHeader(
              count: completed.length,
              open: completedOpen,
              onTap: onToggleCompleted,
            ),
            if (completedOpen)
              for (final item in completed) itemBuilder(item),
          ],
        ],
      ],
    );
  }
}

/// Intestazione di una categoria: freccia e nome (un tocco la chiude o la
/// apre), in piccolo il modo di ordinare ("· per scadenza" / "· manuale"),
/// "fatte/totali" e menu ⋮ (con le due voci del modo, spuntata l'attuale).
class ChecklistSectionHeader extends StatelessWidget {
  const ChecklistSectionHeader({
    super.key,
    required this.section,
    required this.collapsed,
    required this.onToggle,
    required this.onAction,
  });

  final ChecklistSection section;
  final bool collapsed;
  final VoidCallback onToggle;
  final ValueChanged<ChecklistCategoryAction> onAction;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final manual = section.category.sortModeValue == ChecklistSortMode.manual;
    return Padding(
      padding: const EdgeInsets.only(left: 4, right: 4, top: 8),
      child: Row(
        children: [
          Expanded(
            // Per VoiceOver: il nome della categoria e, come suggerimento,
            // cosa fa il tocco (chiudere o aprire).
            child: Semantics(
              container: true,
              button: true,
              expanded: !collapsed,
              label: section.category.name,
              hint: collapsed ? l10n.checklistExpand : l10n.checklistCollapse,
              onTap: onToggle,
              excludeSemantics: true,
              child: InkWell(
                onTap: onToggle,
                borderRadius: BorderRadius.circular(AppShapes.small),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Row(
                    spacing: 4,
                    children: [
                      Icon(
                        collapsed ? Icons.chevron_right : Icons.expand_more,
                        size: 20,
                        color: colors.primary,
                      ),
                      Flexible(
                        child: Text(
                          section.category.name,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: colors.primary,
                          ),
                        ),
                      ),
                      Text(
                        '· ${manual ? l10n.checklistSortModeManual : l10n.checklistSortModeDue}',
                        maxLines: 1,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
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
          PopupMenuButton<ChecklistCategoryAction>(
            icon: const Icon(Icons.more_vert),
            onSelected: onAction,
            itemBuilder: (context) => [
              PopupMenuItem(
                value: ChecklistCategoryAction.addItem,
                child: Text(l10n.checklistAddItemHere),
              ),
              PopupMenuItem(
                value: ChecklistCategoryAction.rename,
                child: Text(l10n.checklistRenameCategory),
              ),
              PopupMenuItem(
                value: ChecklistCategoryAction.delete,
                child: Text(l10n.checklistDeleteCategory),
              ),
              const PopupMenuDivider(),
              CheckedPopupMenuItem(
                value: ChecklistCategoryAction.sortByDue,
                checked: !manual,
                child: Text(l10n.checklistSortByDue),
              ),
              CheckedPopupMenuItem(
                value: ChecklistCategoryAction.sortManual,
                checked: manual,
                child: Text(l10n.checklistSortManual),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// "Completate (N)" in fondo alla categoria, con la freccia ▸/▾.
class _CompletedHeader extends StatelessWidget {
  const _CompletedHeader({
    required this.count,
    required this.open,
    required this.onTap,
  });

  final int count;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Semantics(
      button: true,
      expanded: open,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
            child: Row(
              spacing: 4,
              children: [
                Icon(
                  open ? Icons.expand_more : Icons.chevron_right,
                  size: 20,
                  color: colors.onSurfaceVariant,
                ),
                Flexible(
                  child: Text(
                    AppLocalizations.of(context).checklistCompletedGroup(count),
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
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
