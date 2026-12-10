import 'package:material_ui/material_ui.dart';

import 'package:tplanner/l10n/app_localizations.dart';

/// Cosa non va in un testo scritto in un modulo.
enum TextProblem { missing, tooLong }

/// Controlla un testo prima di salvarlo.
///
/// La lunghezza si conta come la conta il database (Drift): in unità
/// UTF-16, cioè `String.length`. Il contatore del campo invece conta i
/// caratteri che si vedono, e una emoji può occupare fino a 8 unità.
/// Senza questo controllo un testo accettato dal modulo verrebbe
/// rifiutato dal database. Gli spazi ai bordi non contano, perché il
/// repository li toglie prima di salvare.
TextProblem? checkText(
  String? value, {
  required int max,
  bool required = true,
}) {
  final text = (value ?? '').trim();
  if (required && text.isEmpty) return TextProblem.missing;
  if (text.length > max) return TextProblem.tooLong;
  return null;
}

/// Il validatore da passare a un `TextFormField`, con i messaggi in
/// italiano.
FormFieldValidator<String> textValidator(
  BuildContext context, {
  required int max,
  bool required = true,
}) {
  final l10n = AppLocalizations.of(context);
  return (value) => switch (checkText(value, max: max, required: required)) {
    TextProblem.missing => l10n.tripFormRequired,
    TextProblem.tooLong => l10n.formTextTooLong,
    null => null,
  };
}

/// Mostra in basso il messaggio "Salvataggio non riuscito".
void showSaveError(BuildContext context, Object error) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(
        AppLocalizations.of(context).tripFormSaveError(error.toString()),
      ),
    ),
  );
}
