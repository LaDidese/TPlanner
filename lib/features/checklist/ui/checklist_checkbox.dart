import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Quanto si lascia vedere la spunta prima di salvare (la voce poi
/// sparisce o cambia gruppo).
const checklistCheckboxDelay = Duration(milliseconds: 200);

/// Casella da spuntare di una voce della checklist: la `Checkbox` quadrata
/// di Material (forma dal tema), area di tocco 48.
///
/// Al tocco mostra subito la spunta, aspetta [checklistCheckboxDelay] e
/// poi chiama [onChanged]; finché il database non conferma segue lo stato
/// mostrato, poi torna a [done]. Per VoiceOver è una casella con il titolo
/// della voce ([label]) e lo stato "selezionata".
class ChecklistCheckbox extends StatefulWidget {
  const ChecklistCheckbox({
    super.key,
    required this.done,
    required this.label,
    required this.onChanged,
  });

  final bool done;
  final String label;
  final Future<void> Function(bool done) onChanged;

  @override
  State<ChecklistCheckbox> createState() => _ChecklistCheckboxState();
}

class _ChecklistCheckboxState extends State<ChecklistCheckbox> {
  /// Lo stato mostrato prima che il database confermi; null quando si
  /// segue [ChecklistCheckbox.done].
  bool? _pending;

  @override
  void didUpdateWidget(ChecklistCheckbox oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.done != widget.done) _pending = null;
  }

  Future<void> _toggle() async {
    if (_pending != null) return; // tocco doppio durante l'attesa
    final next = !widget.done;
    HapticFeedback.lightImpact();
    setState(() => _pending = next);
    await Future<void>.delayed(checklistCheckboxDelay);
    await widget.onChanged(next);
    // Salvato o no, la casella torna a seguire il database (se il
    // salvataggio non riesce, la voce resta com'era).
    if (mounted) setState(() => _pending = null);
  }

  @override
  Widget build(BuildContext context) {
    return Checkbox(
      value: _pending ?? widget.done,
      semanticLabel: widget.label,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      onChanged: (_) => _toggle(),
    );
  }
}
