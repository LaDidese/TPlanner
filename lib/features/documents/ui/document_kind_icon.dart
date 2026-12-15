import 'package:material_ui/material_ui.dart';

import 'package:tplanner/app/theme.dart';
import 'package:tplanner/features/documents/data/documents_table.dart';

/// Icona del tipo di documento (PDF o immagine), usata in tutti gli elenchi.
IconData documentKindIcon(DocumentKind kind) => switch (kind) {
  DocumentKind.pdf => Icons.picture_as_pdf_outlined,
  DocumentKind.image => Icons.image_outlined,
};

/// Icona del tipo di documento in un quadrato di 48 px `tertiaryContainer`
/// (stesso schema dell'icona del viaggio nell'elenco dei viaggi): è il
/// `leading` delle righe dei documenti, negli elenchi e nei fogli.
class DocumentIconSquare extends StatelessWidget {
  const DocumentIconSquare({super.key, required this.kind});

  final DocumentKind kind;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      key: const ValueKey('document-icon-square'),
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: colors.tertiaryContainer,
        borderRadius: BorderRadius.circular(AppShapes.medium),
      ),
      child: Icon(documentKindIcon(kind), color: colors.onTertiaryContainer),
    );
  }
}
