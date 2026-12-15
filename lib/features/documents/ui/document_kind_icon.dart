import 'package:material_ui/material_ui.dart';

import 'package:tplanner/core/widgets/icon_square.dart';
import 'package:tplanner/features/documents/data/documents_table.dart';

/// Icona del tipo di documento (PDF o immagine), usata in tutti gli elenchi.
IconData documentKindIcon(DocumentKind kind) => switch (kind) {
  DocumentKind.pdf => Icons.picture_as_pdf_outlined,
  DocumentKind.image => Icons.image_outlined,
};

/// Icona del tipo di documento in un quadrato di 48 px `tertiaryContainer`
/// ([IconSquare], stesso schema dell'icona del viaggio nell'elenco dei
/// viaggi): è il `leading` delle righe dei documenti, negli elenchi e nei
/// fogli.
class DocumentIconSquare extends StatelessWidget {
  const DocumentIconSquare({super.key, required this.kind});

  final DocumentKind kind;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return IconSquare(
      documentKindIcon(kind),
      key: const ValueKey('document-icon-square'),
      background: colors.tertiaryContainer,
      foreground: colors.onTertiaryContainer,
    );
  }
}
