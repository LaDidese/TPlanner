import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/l10n/app_localizations.dart';

/// Durata dell'animazione del cerchio (vuoto → spuntato).
const _circleAnimation = Duration(milliseconds: 200);

/// Una voce della checklist: cerchio da spuntare, titolo (grigio e barrato
/// se fatta) e, sotto, la scadenza; se è passata, in rosso con il
/// triangolo d'avviso.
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
        leading: ChecklistCircle(
          done: item.done,
          label: item.title,
          onChanged: onToggle,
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

/// Il cerchio da spuntare: vuoto se la voce è da fare, pieno con la
/// spunta se è fatta. Al tocco una breve animazione e una vibrazione
/// leggera, poi [onChanged] con il nuovo stato.
///
/// Per VoiceOver è una casella con il titolo della voce come etichetta
/// (ListTile non unisce le etichette dei figli).
class ChecklistCircle extends StatefulWidget {
  const ChecklistCircle({
    super.key,
    required this.done,
    required this.label,
    required this.onChanged,
  });

  final bool done;
  final String label;
  final Future<void> Function(bool done) onChanged;

  @override
  State<ChecklistCircle> createState() => _ChecklistCircleState();
}

class _ChecklistCircleState extends State<ChecklistCircle> {
  /// Lo stato mostrato durante l'animazione, prima che il database
  /// confermi; null quando si segue [ChecklistCircle.done].
  bool? _pending;

  @override
  void didUpdateWidget(ChecklistCircle oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.done != widget.done) _pending = null;
  }

  Future<void> _toggle() async {
    if (_pending != null) return; // tocco doppio durante l'animazione
    final next = !widget.done;
    HapticFeedback.lightImpact();
    setState(() => _pending = next);
    // Lascio vedere la spunta prima che la voce cambi gruppo.
    await Future<void>.delayed(_circleAnimation);
    await widget.onChanged(next);
    // Salvato o no, il cerchio torna a seguire il database (se il
    // salvataggio non riesce, la voce resta com'era).
    if (mounted) setState(() => _pending = null);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final shown = _pending ?? widget.done;
    return Semantics(
      container: true,
      label: widget.label,
      checked: shown,
      onTap: _toggle,
      excludeSemantics: true,
      child: IconButton(
        onPressed: _toggle,
        icon: AnimatedSwitcher(
          duration: _circleAnimation,
          transitionBuilder: (child, animation) =>
              ScaleTransition(scale: animation, child: child),
          child: Icon(
            shown ? Icons.check_circle : Icons.radio_button_unchecked,
            key: ValueKey(shown),
            color: colors.primary,
          ),
        ),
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
