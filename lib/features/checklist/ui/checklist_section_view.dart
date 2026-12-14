import 'package:material_ui/material_ui.dart';

import 'package:tplanner/app/theme.dart';
import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/core/widgets/list_block.dart';
import 'package:tplanner/core/widgets/page_title.dart';
import 'package:tplanner/features/checklist/data/checklist_tables.dart';
import 'package:tplanner/features/checklist/data/checklist_view.dart';
import 'package:tplanner/features/checklist/ui/checklist_category_label.dart';
import 'package:tplanner/l10n/app_localizations.dart';

/// Le azioni del menu ⋮ di una categoria.
enum ChecklistCategoryAction { addItem, sortByDue, sortManual }

/// Una categoria della checklist: intestazione richiudibile, voci da fare
/// in un blocco di lista con "Aggiungi voce" come ultima riga e, sotto, il
/// chip tonale "Completate (N)" che apre un secondo blocco con le fatte.
///
/// Lo stato aperto/chiuso arriva da fuori (tenuto in memoria);
/// le righe delle voci le costruisce [itemBuilder]. Ogni riga sta in un
/// [ListBlockItem] (non in un [ListBlock]): così le righe restano figlie
/// dirette della colonna, con la loro chiave, e il piede può restare
/// montato anche a categoria chiusa.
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

  /// Ultima riga del blocco delle voci da fare (l'aggiunta veloce). Con
  /// la categoria chiusa resta montato ma nascosto, per non perderne lo
  /// stato.
  final Widget? activeFooter;

  /// Un elemento del blocco, con i margini laterali dei blocchi. La
  /// chiave sta fuori, così la colonna riconosce la riga anche quando
  /// cambiano quelle intorno.
  static Widget _blockItem(Key key, int index, int count, Widget child) =>
      Padding(
        key: key,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.block),
        child: ListBlockItem(index: index, count: count, child: child),
      );

  @override
  Widget build(BuildContext context) {
    final active = section.active;
    final completed = section.completed;
    final footer = activeFooter;
    // Righe del primo blocco: le voci da fare più l'aggiunta veloce.
    final activeCount = active.length + (footer == null ? 0 : 1);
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
          for (var i = 0; i < active.length; i++)
            _blockItem(
              ValueKey('active-${active[i].id}'),
              i,
              activeCount,
              itemBuilder(active[i]),
            ),
        ],
        // Il piede resta montato (nascosto) anche a categoria chiusa: così
        // quanto scritto nell'aggiunta veloce non si perde.
        if (footer != null)
          Visibility(
            key: const ValueKey('activeFooter'),
            visible: !collapsed,
            maintainState: true,
            child: _blockItem(
              const ValueKey('activeFooterItem'),
              activeCount - 1,
              activeCount,
              footer,
            ),
          ),
        if (!collapsed && completed.isNotEmpty) ...[
          _CompletedChip(
            count: completed.length,
            open: completedOpen,
            onTap: onToggleCompleted,
          ),
          if (completedOpen)
            for (var i = 0; i < completed.length; i++)
              _blockItem(
                ValueKey('done-${completed[i].id}'),
                i,
                completed.length,
                itemBuilder(completed[i]),
              ),
        ],
        const SizedBox(height: 8),
      ],
    );
  }
}

/// Intestazione di una categoria: nome 18/700 ([SectionHeader]) con il
/// contatore "fatte/totali" in un chip `secondaryContainer` e la freccia
/// (▾ aperta, ▸ chiusa); sotto, in piccolo, il modo di ordinare ("per
/// scadenza" / "manuale"). Un tocco sull'intestazione
/// chiude o apre la categoria. A destra il menu ⋮ (Aggiungi voce qui e le
/// due voci del modo, spuntata l'attuale). Il nome viene da
/// [checklistCategoryLabel].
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
    final name = checklistCategoryLabel(l10n, section.category);
    return Padding(
      padding: const EdgeInsets.only(left: 4, right: 4, top: 8),
      child: Row(
        children: [
          Expanded(
            // Per VoiceOver: un'intestazione con il nome della categoria
            // e, come suggerimento, cosa fa il tocco (chiudere o aprire).
            child: Semantics(
              container: true,
              header: true,
              button: true,
              expanded: !collapsed,
              label: name,
              value: l10n.checklistProgress(
                section.doneCount,
                section.totalCount,
              ),
              hint: collapsed ? l10n.checklistExpand : l10n.checklistCollapse,
              onTap: onToggle,
              excludeSemantics: true,
              child: InkWell(
                onTap: onToggle,
                customBorder: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.all(
                    Radius.circular(AppShapes.listOuter),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SectionHeader(
                      name,
                      padding: const EdgeInsetsDirectional.only(
                        start: 16,
                        end: 4,
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        spacing: 4,
                        children: [
                          _CounterChip(
                            l10n.checklistProgress(
                              section.doneCount,
                              section.totalCount,
                            ),
                          ),
                          Icon(
                            collapsed ? Icons.chevron_right : Icons.expand_more,
                            size: 20,
                            color: colors.onSurfaceVariant,
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsetsDirectional.only(
                        start: 16,
                        end: 4,
                        bottom: 8,
                      ),
                      child: Text(
                        manual
                            ? l10n.checklistSortModeManual
                            : l10n.checklistSortModeDue,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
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

/// Il contatore "3/8" in un chip a pillola `secondaryContainer`, con le
/// cifre tabulari.
class _CounterChip extends StatelessWidget {
  const _CounterChip(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: colors.secondaryContainer,
        shape: const StadiumBorder(),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: Text(
          text,
          maxLines: 1,
          style: theme.textTheme.labelLarge?.copyWith(
            color: colors.onSecondaryContainer,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}

/// "Completate (N)" sotto il blocco delle voci da fare: un pulsante
/// tonale a pillola (dal tema) con la freccia ▸/▾; apre e chiude il
/// blocco delle voci fatte.
class _CompletedChip extends StatelessWidget {
  const _CompletedChip({
    required this.count,
    required this.open,
    required this.onTap,
  });

  final int count;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.block,
        8,
        AppSpacing.block,
        4,
      ),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: Semantics(
          expanded: open,
          child: FilledButton.tonalIcon(
            onPressed: onTap,
            // Area di tocco da 48 anche se il pulsante è più basso.
            style: FilledButton.styleFrom(
              tapTargetSize: MaterialTapTargetSize.padded,
              padding: const EdgeInsetsDirectional.only(start: 12, end: 16),
            ),
            icon: Icon(
              open ? Icons.expand_more : Icons.chevron_right,
              size: 20,
            ),
            label: Text(
              AppLocalizations.of(context).checklistCompletedGroup(count),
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
