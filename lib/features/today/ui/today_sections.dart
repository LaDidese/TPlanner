import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/app/theme.dart';
import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/core/utils/dates.dart';
import 'package:tplanner/features/checklist/data/checklist_view.dart';
import 'package:tplanner/features/checklist/ui/checklist_checkbox.dart';
import 'package:tplanner/core/widgets/list_block.dart';
import 'package:tplanner/core/widgets/page_title.dart';
import 'package:tplanner/features/documents/ui/item_documents_section.dart';
import 'package:tplanner/features/itinerary/ui/itinerary_item_tile.dart';
import 'package:tplanner/l10n/app_localizations.dart';

/// Sezione "Dopo": intestazione e un blocco di lista con le voci con
/// orario dopo Adesso, poi "In giornata" con quelle senza orario in un
/// secondo blocco. Ogni riga ha il pulsante "Biglietto" se la voce ha
/// documenti; il tocco sulla riga apre la voce.
class TodayLaterBox extends StatelessWidget {
  const TodayLaterBox({
    super.key,
    required this.tripId,
    required this.timed,
    required this.untimed,
    required this.documents,
    required this.onItemTap,
  });

  final String tripId;
  final List<ItineraryItem> timed;
  final List<ItineraryItem> untimed;

  /// Documenti per voce dell'itinerario.
  final Map<String, List<Document>> documents;
  final void Function(ItineraryItem item) onItemTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    Widget block(List<ItineraryItem> items) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.block),
      child: ListBlock(
        children: [
          for (final item in items)
            _LaterRow(
              item: item,
              onTap: () => onItemTap(item),
              onTicketTap: documentsTap(
                context,
                todayDocumentsPath(tripId),
                documents[item.id],
              ),
            ),
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(l10n.todayLater),
        if (timed.isNotEmpty) block(timed),
        if (untimed.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
            child: Text(
              l10n.todayInTheDay,
              style: theme.textTheme.labelLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          block(untimed),
        ],
      ],
    );
  }
}

/// Una riga di "Dopo": orario in un riquadro `secondaryContainer` (o
/// niente), titolo e luogo, biglietto.
class _LaterRow extends StatelessWidget {
  const _LaterRow({
    required this.item,
    required this.onTap,
    required this.onTicketTap,
  });

  final ItineraryItem item;
  final VoidCallback onTap;
  final VoidCallback? onTicketTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final minutes = item.startMinutes;
    // Il riquadro è largo quanto "00:00" più 8 per lato.
    final boxWidth = timeColumnWidth(context) + 16;
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12),
      leading: SizedBox(
        width: boxWidth,
        child: minutes == null
            ? null
            : DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.secondaryContainer,
                  borderRadius: BorderRadius.circular(AppShapes.medium),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Text(
                    formatMinutes(minutes),
                    textAlign: TextAlign.center,
                    style: timeTextStyle(context)?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: colors.onSecondaryContainer,
                    ),
                  ),
                ),
              ),
      ),
      title: Text(item.title),
      subtitle: item.place.isEmpty ? null : Text(item.place),
      // Il pulsante ha un suo tocco: non apre la voce.
      trailing: onTicketTap == null
          ? null
          : IconButton.filledTonal(
              icon: const Icon(Icons.confirmation_number_outlined, size: 20),
              tooltip: l10n.todayTicket,
              onPressed: onTicketTap,
            ),
    );
  }
}

/// Durante il viaggio, oggi senza voci: una riga con "Aggiungi una voce".
class TodayNothingPlanned extends StatelessWidget {
  const TodayNothingPlanned({super.key, required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        children: [
          Text(
            l10n.todayNothingPlanned,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          TextButton(onPressed: onAdd, child: Text(l10n.todayAddItem)),
        ],
      ),
    );
  }
}

/// Sezione di voci della checklist: "Da fare oggi" (in scadenza oggi o in
/// ritardo) e "Preparazione viaggio" (prima della partenza). Le voci in
/// ritardo hanno l'avviso e il colore `error`; ogni riga ha la casella da
/// spuntare (`Checkbox`) e la graffetta se ha documenti, tutte in un
/// blocco di lista. Il tocco apre la voce.
class TodayTodosSection extends StatelessWidget {
  const TodayTodosSection({
    super.key,
    required this.title,
    required this.tripId,
    required this.todos,
    required this.now,
    required this.documents,
    required this.onToggle,
    required this.onTap,
  });

  /// Titolo della sezione.
  final String title;
  final String tripId;
  final List<ChecklistItem> todos;

  /// "Adesso", per sapere quali voci sono in ritardo.
  final DateTime now;

  /// Documenti per voce della checklist.
  final Map<String, List<Document>> documents;
  final Future<void> Function(ChecklistItem item, bool done) onToggle;
  final void Function(ChecklistItem item) onTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(title),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.block),
          child: ListBlock(
            children: [
              for (final item in todos)
                _TodoRow(
                  key: ValueKey(item.id),
                  item: item,
                  overdue: isOverdue(item, now),
                  onToggle: (done) => onToggle(item, done),
                  onTap: () => onTap(item),
                  onDocumentsTap: documentsTap(
                    context,
                    todayDocumentsPath(tripId),
                    documents[item.id],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Una voce di [TodayTodosSection], come la riga della Checklist ma senza
/// swipe né trascinamento.
class _TodoRow extends StatelessWidget {
  const _TodoRow({
    super.key,
    required this.item,
    required this.overdue,
    required this.onToggle,
    required this.onTap,
    required this.onDocumentsTap,
  });

  final ChecklistItem item;
  final bool overdue;
  final Future<void> Function(bool done) onToggle;
  final VoidCallback onTap;
  final VoidCallback? onDocumentsTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final locale = Localizations.localeOf(context).toString();
    final due = item.dueDate;
    final dueColor = overdue ? colors.error : colors.onSurfaceVariant;

    return ListTile(
      contentPadding: const EdgeInsets.only(left: 4, right: 12),
      leading: ChecklistCheckbox(
        done: item.done,
        label: item.title,
        onChanged: onToggle,
      ),
      title: Text(item.title),
      subtitle: due == null
          ? null
          : Row(
              spacing: 4,
              children: [
                if (overdue)
                  Icon(Icons.warning_amber, size: 16, color: colors.error),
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
      trailing: onDocumentsTap == null
          ? null
          : IconButton.filledTonal(
              icon: const Icon(Icons.attach_file, size: 20),
              tooltip: l10n.checklistOpenDocuments,
              onPressed: onDocumentsTap,
            ),
      onTap: onTap,
    );
  }
}
