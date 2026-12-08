import 'package:material_ui/material_ui.dart';

import 'package:tplanner/l10n/app_localizations.dart';

/// Formatta l'intervallo di date di un viaggio, es. "1 apr 2027 – 15 apr 2027",
/// nella lingua dell'app.
String formatTripDates(BuildContext context, DateTime start, DateTime end) {
  final material = MaterialLocalizations.of(context);
  return AppLocalizations.of(
    context,
  ).tripDates(material.formatMediumDate(start), material.formatMediumDate(end));
}
