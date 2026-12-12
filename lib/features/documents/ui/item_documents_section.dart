import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/core/widgets/text_validation.dart';
import 'package:tplanner/features/documents/data/document_providers.dart';
import 'package:tplanner/features/documents/ui/add_document_sheet.dart';
import 'package:tplanner/features/documents/ui/document_kind_icon.dart';
import 'package:tplanner/features/documents/ui/documents_screen.dart';
import 'package:tplanner/features/documents/ui/pick_trip_document_sheet.dart';
import 'package:tplanner/features/itinerary/data/itinerary_providers.dart';
import 'package:tplanner/l10n/app_localizations.dart';

/// Indirizzo dei documenti aperti dall'Itinerario: le pagine si aprono
/// sopra la scheda Itinerario, e indietro si torna lì (non ad Altro).
String itineraryDocumentsPath(String tripId) =>
    '/trips/$tripId/itinerary/documents';

/// Il tocco del pulsante biglietto di una voce con questi [documents]:
/// null se non ce n'è nessuno (niente pulsante); con uno apre subito il
/// visualizzatore; con più apre un foglio per scegliere.
VoidCallback? itemTicketTap(
  BuildContext context,
  String tripId,
  List<Document>? documents,
) {
  if (documents == null || documents.isEmpty) return null;
  final base = itineraryDocumentsPath(tripId);
  if (documents.length == 1) {
    return () => context.push('$base/${documents.single.id}');
  }
  return () async {
    final chosen = await showDocumentChoiceSheet(
      context,
      title: AppLocalizations.of(context).itemDocumentsChoose,
      documents: documents,
    );
    if (chosen != null && context.mounted) {
      await context.push('$base/${chosen.id}');
    }
  };
}

/// Sezione "Documenti" nel modulo di una voce già salvata: i documenti
/// collegati (tocco → visualizzatore, "Scollega") e "Allega documento".
///
/// Collegare e scollegare valgono subito, senza "Salva": il documento è
/// un oggetto a sé, come in Altro → Documenti.
class ItemDocumentsSection extends ConsumerWidget {
  const ItemDocumentsSection({
    super.key,
    required this.tripId,
    required this.itemId,
  });

  final String tripId;
  final String itemId;

  String get _base => itineraryDocumentsPath(tripId);

  Future<void> _link(
    BuildContext context,
    WidgetRef ref,
    String? to,
    Document doc,
  ) async {
    try {
      await ref.read(documentRepositoryProvider).linkToItem(doc.id, to);
    } catch (e) {
      if (context.mounted) showSaveError(context, e);
    }
  }

  Future<void> _attach(BuildContext context, WidgetRef ref) async {
    final picked = await showAddDocumentSheet(
      context,
      onFromTrip: () => _pickFromTrip(context, ref),
    );
    if (picked == null || !context.mounted) return;
    // Il percorso passa come `extra`, mai nell'indirizzo; la voce sì,
    // così il modulo la propone già scelta.
    await context.push('$_base/new?item=$itemId', extra: picked);
  }

  /// "Già nel viaggio": i documenti del viaggio non ancora collegati a
  /// questa voce (anche quelli collegati a un'altra: si spostano qui).
  Future<void> _pickFromTrip(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final all = ref.read(documentsProvider(tripId)).value ?? [];
    final view = ref.read(itineraryViewProvider(tripId)).value;
    // Dove sono già collegati: lo spostamento qui si vede nel foglio.
    final places = <String, String>{};
    if (view != null) {
      for (final entry in sortDocuments(all, view)) {
        final label = documentPlaceLabel(context, entry);
        if (label != null) places[entry.document.id] = label;
      }
    }
    final chosen = await showDocumentChoiceSheet(
      context,
      title: l10n.itemDocumentsPickFromTrip,
      documents: [
        for (final d in all)
          if (d.itemId != itemId) d,
      ],
      emptyText: l10n.itemDocumentsNoneInTrip,
      places: places,
    );
    if (chosen != null && context.mounted) {
      await _link(context, ref, itemId, chosen);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    // Tenuto in ascolto anche se qui non si mostra: così "Già nel
    // viaggio" trova l'elenco già caricato.
    ref.watch(documentsProvider(tripId));
    ref.watch(itineraryViewProvider(tripId));
    final linked = ref.watch(itemDocumentsProvider(itemId)).value ?? [];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.itemDocuments, style: theme.textTheme.labelLarge),
        const SizedBox(height: 4),
        for (final doc in linked)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(documentKindIcon(doc.kind), size: 20),
            title: Text(doc.title),
            onTap: () => context.push('$_base/${doc.id}'),
            trailing: IconButton(
              icon: const Icon(Icons.link_off),
              tooltip: l10n.itemDocumentsUnlink,
              onPressed: () => _link(context, ref, null, doc),
            ),
          ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            onPressed: () => _attach(context, ref),
            icon: const Icon(Icons.attach_file),
            label: Text(l10n.itemDocumentsAttach),
          ),
        ),
      ],
    );
  }
}
