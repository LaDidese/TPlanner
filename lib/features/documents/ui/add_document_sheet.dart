import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/features/documents/data/document_source_picker.dart';
import 'package:tplanner/l10n/app_localizations.dart';

/// Un file appena scelto per un documento.
class PickedDocument {
  const PickedDocument(this.path, {required this.isPhoto});

  /// Percorso del file scelto (fuori dall'app: va ancora copiato).
  final String path;

  /// Viene dalle Foto: il titolo proposto è "Immagine" invece del nome
  /// del file (che per le foto non dice niente).
  final bool isPhoto;
}

enum _Source { file, photo, trip }

/// Foglio in basso "Da File" / "Da Foto": apre il selettore scelto e
/// restituisce il file, o null se l'utente chiude il foglio o annulla.
///
/// Con [onFromTrip] c'è anche una terza riga, "Già nel viaggio": il foglio
/// si chiude, si chiama [onFromTrip] e il risultato è null.
Future<PickedDocument?> showAddDocumentSheet(
  BuildContext context, {
  VoidCallback? onFromTrip,
}) async {
  final l10n = AppLocalizations.of(context);
  // Il selettore si legge prima di aprire il foglio: dopo, questo
  // context potrebbe non essere più valido.
  final picker = ProviderScope.containerOf(
    context,
    listen: false,
  ).read(documentSourcePickerProvider);

  final source = await showModalBottomSheet<_Source>(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.folder_outlined),
            title: Text(l10n.documentSourceFile),
            onTap: () => Navigator.of(context).pop(_Source.file),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: Text(l10n.documentSourcePhoto),
            onTap: () => Navigator.of(context).pop(_Source.photo),
          ),
          if (onFromTrip != null)
            ListTile(
              leading: const Icon(Icons.description_outlined),
              title: Text(l10n.documentSourceTrip),
              onTap: () => Navigator.of(context).pop(_Source.trip),
            ),
        ],
      ),
    ),
  );

  switch (source) {
    case null:
      return null;
    case _Source.file:
      final path = await picker.pickFile();
      return path == null ? null : PickedDocument(path, isPhoto: false);
    case _Source.photo:
      final path = await picker.pickPhoto();
      return path == null ? null : PickedDocument(path, isPhoto: true);
    case _Source.trip:
      onFromTrip!();
      return null;
  }
}
