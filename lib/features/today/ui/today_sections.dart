import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/app/theme.dart';
import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/core/utils/dates.dart';
import 'package:tplanner/features/checklist/data/checklist_view.dart';
import 'package:tplanner/features/checklist/ui/checklist_item_row.dart';
import 'package:tplanner/features/documents/ui/item_documents_section.dart';
import 'package:tplanner/features/itinerary/ui/itinerary_item_tile.dart';
import 'package:tplanner/l10n/app_localizations.dart';

/// Riquadro "Dopo": le voci con orario dopo Adesso, poi "In giornata"
/// con quelle senza orario. Ogni riga ha il pulsante "Biglietto" se la
/// voce ha documenti; il tocco sulla riga apre la voce.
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

    Widget row(ItineraryItem item) => _LaterRow(
      item: item,
      onTap: () => onItemTap(item),
      onTicketTap: documentsTap(
        context,
        todayDocumentsPath(tripId),
        documents[item.id],
      ),
    );

    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      color: theme.colorScheme.surfaceContainerLow,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppShapes.large),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _BoxTitle(l10n.todayLater),
            for (final item in timed) row(item),
            if (untimed.isNotEmpty) ...[
              _BoxTitle(l10n.todayInTheDay, small: true),
              for (final item in untimed) row(item),
            ],
          ],
        ),
      ),
    );
  }
}

/// Titolo di un riquadro ("Dopo") o di un suo gruppo ("In giornata").
class _BoxTitle extends StatelessWidget {
  const _BoxTitle(this.text, {this.small = false});

  final String text;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Text(
        text,
        style: small
            ? theme.textTheme.labelLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              )
            : theme.textTheme.titleMedium,
      ),
    );
  }
}

/// Una riga di "Dopo": orario (o niente), titolo e luogo, biglietto.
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
    final minutes = item.startMinutes;
    return ListTile(
      onTap: onTap,
      leading: SizedBox(
        width: timeColumnWidth(context),
        child: minutes == null
            ? null
            : Center(
                child: Text(
                  formatMinutes(minutes),
                  style: timeTextStyle(context),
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
    return Wrap(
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
    );
  }
}

/// Sezione di voci della checklist: "Da fare oggi" (in scadenza oggi o in
/// ritardo) e "Preparazione viaggio" (prima della partenza). Le voci in
/// ritardo hanno l'avviso e il colore `error`; ogni riga ha il cerchio da
/// spuntare e la graffetta se ha documenti. Il tocco apre la voce.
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
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Text(title, style: theme.textTheme.titleMedium),
        ),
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
      contentPadding: EdgeInsets.zero,
      leading: ChecklistCircle(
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
