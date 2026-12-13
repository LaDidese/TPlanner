import 'package:material_ui/material_ui.dart';

import 'package:tplanner/core/widgets/text_validation.dart';
import 'package:tplanner/l10n/app_localizations.dart';

/// Durata della barra in basso con Annulla.
const checklistUndoDuration = Duration(seconds: 4);

/// Mostra in basso [message] con Annulla, al posto della barra di prima.
/// La usano la Checklist e la scheda Oggi.
///
/// Con [onAttach] c'è anche "Allega" (dopo una spunta). Le due azioni
/// sono pulsanti dentro la barra (SnackBarAction ne ammette una sola);
/// ognuna chiude la sua barra e non quella che nel frattempo l'ha
/// sostituita. Se [undo] non riesce, l'errore si vede in basso (solo se
/// la pagina di [context] c'è ancora).
void showChecklistDoneBar(
  BuildContext context, {
  required String message,
  required Future<void> Function() undo,
  VoidCallback? onAttach,
}) {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context)..hideCurrentSnackBar();
  // Colore delle azioni come quello di SnackBarAction: la barra ha lo
  // sfondo scuro (inverso), i pulsanti il primario inverso.
  final actionStyle = TextButton.styleFrom(
    foregroundColor: Theme.of(context).colorScheme.inversePrimary,
  );
  late final ScaffoldFeatureController<SnackBar, SnackBarClosedReason> bar;

  void run(VoidCallback action) {
    bar.close();
    action();
  }

  Future<void> runUndo() => undo().catchError((Object e) {
    if (context.mounted) showSaveError(context, e);
  });

  bar = messenger.showSnackBar(
    SnackBar(
      content: Row(
        children: [
          Expanded(child: Text(message)),
          if (onAttach != null)
            TextButton(
              style: actionStyle,
              onPressed: () => run(onAttach),
              child: Text(l10n.checklistAttach),
            ),
          TextButton(
            style: actionStyle,
            onPressed: () => run(runUndo),
            child: Text(l10n.formCancel),
          ),
        ],
      ),
      duration: checklistUndoDuration,
      // Con un'azione la barra resterebbe finché non la si tocca.
      persist: false,
    ),
  );
}
