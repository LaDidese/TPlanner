import 'package:material_ui/material_ui.dart';

import 'package:tplanner/core/widgets/text_validation.dart';
import 'package:tplanner/l10n/app_localizations.dart';

/// Chiede il nome di una categoria della checklist.
///
/// Senza [initialName] è "Nuova categoria"; con [initialName] è
/// "Rinomina" e il campo parte da quel nome. Restituisce il nome scritto
/// (senza spazi ai bordi), oppure null se l'utente annulla.
Future<String?> showCategoryNameDialog(
  BuildContext context, {
  String? initialName,
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _CategoryNameDialog(initialName: initialName),
  );
}

class _CategoryNameDialog extends StatefulWidget {
  const _CategoryNameDialog({this.initialName});

  final String? initialName;

  @override
  State<_CategoryNameDialog> createState() => _CategoryNameDialogState();
}

class _CategoryNameDialogState extends State<_CategoryNameDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _controller = TextEditingController(text: widget.initialName);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(_controller.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(
        widget.initialName == null
            ? l10n.checklistNewCategory
            : l10n.checklistRenameCategory,
      ),
      content: Form(
        key: _formKey,
        child: TextFormField(
          controller: _controller,
          autofocus: true,
          decoration: InputDecoration(labelText: l10n.checklistCategoryName),
          textCapitalization: TextCapitalization.sentences,
          // Stesso limite della colonna nel database.
          maxLength: 100,
          validator: textValidator(context, max: 100),
          onFieldSubmitted: (_) => _save(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.formCancel),
        ),
        TextButton(onPressed: _save, child: Text(l10n.formSave)),
      ],
    );
  }
}
