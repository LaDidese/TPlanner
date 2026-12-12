import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/app/theme.dart';
import 'package:tplanner/core/widgets/text_validation.dart';
import 'package:tplanner/features/checklist/data/checklist_providers.dart';
import 'package:tplanner/l10n/app_localizations.dart';

/// La riga "+ Aggiungi voce" in fondo alle voci da fare di una categoria.
///
/// Un tocco la trasforma in un campo di testo con il focus. Con Invio la
/// voce si salva (in fondo alla categoria), il campo si svuota e resta
/// aperto con la tastiera, pronto per la voce dopo. Invio a vuoto chiude
/// il campo. Se il focus si perde, il testo valido viene salvato e il
/// campo si chiude; se il testo non è valido o il salvataggio fallisce, il
/// campo resta aperto con il testo e il messaggio d'errore.
class QuickAddRow extends ConsumerStatefulWidget {
  const QuickAddRow({
    super.key,
    required this.tripId,
    required this.categoryId,
  });

  final String tripId;
  final String categoryId;

  @override
  ConsumerState<QuickAddRow> createState() => _QuickAddRowState();
}

class _QuickAddRowState extends ConsumerState<QuickAddRow> {
  static const _maxTitle = 200;

  final _controller = TextEditingController();
  final _focus = FocusNode();
  bool _editing = false;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocusChange);
  }

  @override
  void dispose() {
    _focus.removeListener(_onFocusChange);
    _focus.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _open() {
    setState(() => _editing = true);
    // Il campo esiste solo dopo il rebuild: il focus si chiede dopo.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  void _close() {
    if (!mounted) return;
    setState(() {
      _editing = false;
      _error = null;
      _controller.clear();
    });
  }

  /// Perso il focus: se c'è testo valido lo salva, poi chiude il campo.
  void _onFocusChange() {
    if (_focus.hasFocus || !_editing || _saving) return;
    switch (checkText(_controller.text, max: _maxTitle)) {
      case TextProblem.missing:
        _close();
      case TextProblem.tooLong:
        setState(() => _error = AppLocalizations.of(context).formTextTooLong);
      case null:
        _save(keepOpen: false);
    }
  }

  /// Invio sulla tastiera.
  void _submit() {
    final problem = checkText(_controller.text, max: _maxTitle);
    switch (problem) {
      case TextProblem.missing:
        _close();
        _focus.unfocus();
      case TextProblem.tooLong:
        setState(() => _error = AppLocalizations.of(context).formTextTooLong);
      case null:
        _save(keepOpen: true);
    }
  }

  Future<void> _save({required bool keepOpen}) async {
    if (_saving) return;
    _saving = true;
    final text = _controller.text.trim();
    try {
      await ref
          .read(checklistRepositoryProvider)
          .createItem(
            tripId: widget.tripId,
            categoryId: widget.categoryId,
            title: text,
          );
      if (!mounted) return;
      if (keepOpen) {
        // Il testo si toglie solo a salvataggio riuscito; il focus resta.
        setState(() {
          // Non cancella quanto scritto mentre il salvataggio era in corso.
          if (_controller.text.trim() == text) _controller.clear();
          _error = null;
        });
        _focus.requestFocus();
      } else {
        _close();
      }
    } catch (e) {
      if (!mounted) return;
      // Il testo resta nel campo, così non si perde.
      showSaveError(context, e);
    } finally {
      _saving = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    if (!_editing) {
      return InkWell(
        onTap: _open,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
            child: Row(
              spacing: 12,
              children: [
                Icon(Icons.add, size: 20, color: colors.primary),
                Text(
                  l10n.checklistQuickAdd,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.primary,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.page,
        vertical: 4,
      ),
      child: TextField(
        controller: _controller,
        focusNode: _focus,
        textInputAction: TextInputAction.done,
        textCapitalization: TextCapitalization.sentences,
        // Senza questo Invio toglierebbe il focus: qui deve restare.
        onEditingComplete: _submit,
        onChanged: (_) {
          if (_error != null) setState(() => _error = null);
        },
        decoration: InputDecoration(
          hintText: l10n.checklistQuickAddHint,
          errorText: _error,
        ),
      ),
    );
  }
}
