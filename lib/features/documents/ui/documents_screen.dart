import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/app/theme.dart';
import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/core/utils/dates.dart';
import 'package:tplanner/core/widgets/list_block.dart';
import 'package:tplanner/core/widgets/page_title.dart';
import 'package:tplanner/core/widgets/round_back_button.dart';
import 'package:tplanner/features/checklist/data/checklist_providers.dart';
import 'package:tplanner/features/documents/data/document_providers.dart';
import 'package:tplanner/features/documents/ui/add_document_sheet.dart';
import 'package:tplanner/features/documents/ui/document_kind_icon.dart';
import 'package:tplanner/features/itinerary/data/itinerary_providers.dart';
import 'package:tplanner/features/itinerary/data/itinerary_view.dart';
import 'package:tplanner/l10n/app_localizations.dart';

/// Dove sta una voce dell'itinerario: numero del giorno (null se la data
/// è fuori dal viaggio) e posizione nell'ordine dell'itinerario.
typedef _ItemPlace = ({ItineraryItem item, int? dayNumber, int order});

/// Un documento con la sua voce collegata, se c'è.
typedef DocumentEntry = ({Document document, ItineraryItem? item, int? day});

/// Ordina i documenti per l'elenco: prima quelli collegati, nell'ordine
/// dell'itinerario (data, poi ora; senza ora in fondo al giorno), poi gli
/// altri per titolo (già ordinati così dal repository).
///
/// Funzione pura, come `buildItineraryView`.
List<DocumentEntry> sortDocuments(
  List<Document> documents,
  ItineraryView view,
) {
  final places = <String, _ItemPlace>{};
  var order = 0;
  for (final day in view.days) {
    for (final item in day.items) {
      places[item.id] = (item: item, dayNumber: day.dayNumber, order: order++);
    }
  }
  // Le voci fuori dal viaggio: prima o dopo i giorni, secondo la data.
  final firstDay = view.days.isEmpty ? null : view.days.first.date;
  for (final item in view.outOfRange) {
    final before =
        firstDay != null && calendarDateUtc(item.date).isBefore(firstDay);
    places[item.id] = (
      item: item,
      dayNumber: null,
      order: before ? -1000000 + order++ : order++,
    );
  }

  final linked = <(DocumentEntry, int)>[];
  final others = <DocumentEntry>[];
  for (final doc in documents) {
    final place = doc.itemId == null ? null : places[doc.itemId];
    if (place == null) {
      others.add((document: doc, item: null, day: null));
    } else {
      linked.add((
        (document: doc, item: place.item, day: place.dayNumber),
        place.order,
      ));
    }
  }
  // sort è stabile: a parità di voce resta l'ordine per titolo.
  linked.sort((a, b) => a.$2.compareTo(b.$2));
  return [for (final (entry, _) in linked) entry, ...others];
}

/// Dove è collegato un documento ("Giorno 2 · Treno"), o null se non lo è.
/// Stesso formato dell'elenco in Altro e del foglio "Già nel viaggio".
///
/// Se il documento non è collegato all'itinerario ma a una voce della
/// checklist ancora viva, [checklistTitle] ne è il titolo ("Checklist ·
/// Biglietti aerei"). La voce dell'itinerario ha sempre la precedenza.
String? documentPlaceLabel(
  BuildContext context,
  DocumentEntry entry, {
  String? checklistTitle,
}) {
  final l10n = AppLocalizations.of(context);
  final item = entry.item;
  if (item == null) {
    return checklistTitle == null
        ? null
        : l10n.documentChecklistPlace(checklistTitle);
  }
  final day = entry.day;
  return day != null
      ? l10n.documentItemDay(day, item.title)
      : l10n.documentItemOtherDay(
          DateFormat.MMMd(Localizations.localeOf(context).toString())
              .format(calendarDateUtc(item.date)),
          item.title,
        );
}

/// Altro → Documenti: i documenti del viaggio, salvati nel telefono.
class DocumentsScreen extends ConsumerWidget {
  const DocumentsScreen({super.key, required this.tripId});

  final String tripId;

  String get _base => '/trips/$tripId/more/documents';

  Future<void> _add(BuildContext context) async {
    final picked = await showAddDocumentSheet(context);
    if (picked == null || !context.mounted) return;
    // Il percorso passa come `extra`, mai nell'indirizzo: è un dato
    // personale.
    await context.push('$_base/new', extra: picked);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final documents = ref.watch(documentsProvider(tripId));
    final view = ref.watch(itineraryViewProvider(tripId));
    // Le voci cancellate non ci sono: il documento vale come non collegato.
    final checklistTitles = {
      for (final i in ref.watch(checklistItemsProvider(tripId)).value ?? [])
        i.id: i.title,
    };

    final Widget body;
    if (documents.hasError || view.hasError) {
      final error = documents.hasError ? documents.error : view.error;
      body = _UnderTitle(
        title: l10n.moreDocuments,
        child: Center(child: Text(error.toString())),
      );
    } else if (!documents.hasValue || !view.hasValue) {
      body = _UnderTitle(
        title: l10n.moreDocuments,
        child: const Center(child: CircularProgressIndicator()),
      );
    } else if (documents.requireValue.isEmpty) {
      body = _UnderTitle(
        title: l10n.moreDocuments,
        child: _EmptyDocuments(onAdd: () => _add(context)),
      );
    } else {
      final itineraryView = view.requireValue;
      final entries = itineraryView == null
          ? [
              for (final d in documents.requireValue)
                (document: d, item: null, day: null) as DocumentEntry,
            ]
          : sortDocuments(documents.requireValue, itineraryView);
      body = ListView(
        // Spazio in fondo: il FAB non copre l'ultima riga.
        padding: const EdgeInsets.only(bottom: AppSpacing.fabClearance),
        children: [
          // Titolo grande della pagina (la barra ha solo l'indietro).
          PageTitle(l10n.moreDocuments),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.block),
            child: ListBlock(
              children: [
                for (final entry in entries)
                  _DocumentTile(
                    entry: entry,
                    checklistTitle:
                        checklistTitles[entry.document.checklistItemId],
                    onTap: () => context.push('$_base/${entry.document.id}'),
                  ),
              ],
            ),
          ),
        ],
      );
    }

    final hasDocuments = documents.value?.isNotEmpty ?? false;
    return Scaffold(
      appBar: AppBar(leading: const RoundBackButton()),
      body: body,
      floatingActionButton: hasDocuments
          ? FloatingActionButton.extended(
              onPressed: () => _add(context),
              icon: const Icon(Icons.add),
              label: Text(l10n.documentsAdd),
            )
          : null,
    );
  }
}

/// Titolo grande con sotto lo stato della pagina (vuota, in caricamento,
/// errore), che occupa il resto dello schermo.
class _UnderTitle extends StatelessWidget {
  const _UnderTitle({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageTitle(title),
        Expanded(child: child),
      ],
    );
  }
}

class _EmptyDocuments extends StatelessWidget {
  const _EmptyDocuments({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.page * 2),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.description_outlined,
              size: 48,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 16),
            Text(
              l10n.documentsEmpty,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: onAdd,
              icon: const Icon(Icons.add),
              label: Text(l10n.documentsAdd),
            ),
          ],
        ),
      ),
    );
  }
}

class _DocumentTile extends StatelessWidget {
  const _DocumentTile({
    required this.entry,
    required this.checklistTitle,
    required this.onTap,
  });

  final DocumentEntry entry;
  final String? checklistTitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final subtitle = documentPlaceLabel(
      context,
      entry,
      checklistTitle: checklistTitle,
    );

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      leading: DocumentIconSquare(kind: entry.document.kind),
      title: Text(entry.document.title),
      subtitle: subtitle == null
          ? null
          : Text(subtitle, overflow: TextOverflow.ellipsis, maxLines: 2),
      onTap: onTap,
    );
  }
}
