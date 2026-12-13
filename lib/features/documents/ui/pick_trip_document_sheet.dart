import 'package:material_ui/material_ui.dart';

import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/features/documents/data/documents_table.dart';
import 'package:tplanner/features/documents/ui/document_kind_icon.dart';
import 'package:tplanner/l10n/app_localizations.dart';

/// Foglio in basso con un elenco di documenti (titolo + tipo): restituisce
/// quello toccato, o null se l'utente chiude il foglio.
///
/// Serve sia per scegliere tra i biglietti di una voce sia per "Già nel
/// viaggio". [emptyText] compare quando [documents] è vuoto. [places] dice,
/// per ID, dove un documento è già collegato: compare al posto del tipo.
Future<Document?> showDocumentChoiceSheet(
  BuildContext context, {
  required String title,
  required List<Document> documents,
  String? emptyText,
  Map<String, String> places = const {},
}) {
  return showModalBottomSheet<Document>(
    context: context,
    showDragHandle: true,
    // Con molti documenti il foglio può salire oltre metà schermo.
    isScrollControlled: true,
    builder: (context) {
      final l10n = AppLocalizations.of(context);
      final theme = Theme.of(context);
      return SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.8,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
                child: Text(title, style: theme.textTheme.titleMedium),
              ),
              if (documents.isEmpty && emptyText != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                  child: Text(
                    emptyText,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                )
              else
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final doc in documents)
                        ListTile(
                          leading: Icon(documentKindIcon(doc.kind), size: 20),
                          title: Text(doc.title),
                          subtitle: Text(
                            places[doc.id] ??
                                switch (doc.kind) {
                                  DocumentKind.pdf => l10n.documentKindPdf,
                                  DocumentKind.image => l10n.documentKindImage,
                                },
                            overflow: TextOverflow.ellipsis,
                            maxLines: 2,
                          ),
                          onTap: () => Navigator.of(context).pop(doc),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      );
    },
  );
}
