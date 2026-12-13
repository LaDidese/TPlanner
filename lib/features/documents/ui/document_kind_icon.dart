import 'package:material_ui/material_ui.dart';

import 'package:tplanner/features/documents/data/documents_table.dart';

/// Icona del tipo di documento (PDF o immagine), usata in tutti gli elenchi.
IconData documentKindIcon(DocumentKind kind) => switch (kind) {
  DocumentKind.pdf => Icons.picture_as_pdf_outlined,
  DocumentKind.image => Icons.image_outlined,
};
