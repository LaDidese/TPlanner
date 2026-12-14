import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/features/checklist/ui/checklist_checkbox.dart';
import 'package:tplanner/l10n/app_localizations.dart';

/// Una voce della checklist: la `Checkbox` di Material
/// ([ChecklistCheckbox]), titolo (grigio e barrato se fatta) e, sotto, la
/// scadenza; se è passata, in rosso con il triangolo d'avviso. Sta in un
/// elemento del blocco di lista (lo mette la sezione).
///
/// Si può far scorrere di lato: verso sinistra elimina ([onDelete]), verso
/// destra spunta o toglie la spunta ([onToggle]) e la riga torna al suo
/// posto (poi è la lista a spostarla, se cambia gruppo).
///
/// Se [onDocumentsTap] non è null (la voce ha documenti) a destra c'è la
/// graffetta: un pulsante a sé, così il suo tocco non apre la voce e lo
/// swipe o il trascinamento partiti da lì muovono comunque la riga.
class ChecklistItemRow extends StatelessWidget {
  const ChecklistItemRow({
    super.key,
    required this.item,
    required this.overdue,
    required this.onToggle,
    required this.onDelete,
    required this.onTap,
    this.showHandle = false,
    this.onDocumentsTap,
  });

  final ChecklistItem item;

  /// Mostra la maniglia ≡ a destra (voci di una categoria manuale).
  final bool showHandle;
  final bool overdue;

  /// Chiamata con il nuovo stato "fatta"; finisce quando è salvato.
  final Future<void> Function(bool done) onToggle;
  final VoidCallback onDelete;
  final VoidCallback onTap;

  /// Tocco sulla graffetta; null = nessun documento, niente graffetta.
  final VoidCallback? onDocumentsTap;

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

    return Dismissible(
      key: ValueKey(item.id),
      // Destra: spunta (sfondo primary). Sinistra: elimina (sfondo error).
      background: _SwipeBackground(
        color: colors.primary,
        iconColor: colors.onPrimary,
        icon: item.done ? Icons.undo : Icons.check,
        alignment: AlignmentDirectional.centerStart,
      ),
      secondaryBackground: _SwipeBackground(
        color: colors.error,
        iconColor: colors.onError,
        icon: Icons.delete_outline,
        alignment: AlignmentDirectional.centerEnd,
      ),
      confirmDismiss: (direction) async {
        if (direction == DismissDirection.startToEnd) {
          // La riga non sparisce: torna al suo posto e cambia solo lo stato.
          HapticFeedback.lightImpact();
          onToggle(!item.done);
          return false;
        }
        return true;
      },
      onDismissed: (_) => onDelete(),
      child: ListTile(
        // Come le righe di Oggi: la casella ha già la sua area da 48.
        contentPadding: const EdgeInsets.only(left: 4, right: 12),
        leading: ChecklistCheckbox(
          done: item.done,
          label: item.title,
          onChanged: onToggle,
        ),
        // Titolo come nelle altre righe dei blocchi (titleMedium del
        // ListTile); fatta: grigio e barrato.
        title: Text(
          item.title,
          style: item.done
              ? TextStyle(
                  color: colors.onSurfaceVariant,
                  decoration: TextDecoration.lineThrough,
                )
              : null,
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
                      l10n.checklistDueDate(
                        DateFormat.MMMd(locale).format(due),
                      ),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: dueColor,
                      ),
                    ),
                  ),
                ],
              ),
        trailing: !showHandle && onDocumentsTap == null
            ? null
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (onDocumentsTap != null)
                    // Il suggerimento non si apre con la pressione lunga:
                    // quella serve a trascinare la riga anche partendo da
                    // qui. L'etichetta resta per VoiceOver.
                    TooltipTheme(
                      data: TooltipTheme.of(context)
                          .copyWith(triggerMode: TooltipTriggerMode.manual),
                      // Pulsante "tonale" rotondo come il biglietto
                      // dell'itinerario: si nota senza gridare.
                      child: IconButton.filledTonal(
                        icon: const Icon(Icons.attach_file, size: 20),
                        tooltip: l10n.checklistOpenDocuments,
                        onPressed: onDocumentsTap,
                      ),
                    ),
                  // Solo un segno: si trascina tenendo premuta la riga.
                  if (showHandle)
                    ExcludeSemantics(
                      child: Icon(
                        Icons.drag_handle,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
        onTap: onTap,
      ),
    );
  }
}

/// Lo sfondo colorato che compare facendo scorrere una voce.
class _SwipeBackground extends StatelessWidget {
  const _SwipeBackground({
    required this.color,
    required this.iconColor,
    required this.icon,
    required this.alignment,
  });

  final Color color;
  final Color iconColor;
  final IconData icon;
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: color,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Align(
          alignment: alignment,
          child: Icon(icon, color: iconColor),
        ),
      ),
    );
  }
}
