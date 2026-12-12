import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/core/utils/clock.dart';
import 'package:tplanner/core/utils/dates.dart';
import 'package:tplanner/features/documents/data/document_expiry.dart';
import 'package:tplanner/features/documents/data/document_providers.dart';
import 'package:tplanner/features/documents/ui/add_document_sheet.dart';
import 'package:tplanner/features/documents/ui/document_kind_icon.dart';
import 'package:tplanner/features/itinerary/data/itinerary_providers.dart';
import 'package:tplanner/features/itinerary/data/itinerary_view.dart';
import 'package:tplanner/features/trips/data/trip_providers.dart';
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
String? documentPlaceLabel(BuildContext context, DocumentEntry entry) {
  final item = entry.item;
  if (item == null) return null;
  final l10n = AppLocalizations.of(context);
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
    final trip = ref.watch(tripProvider(tripId)).value;
    final today = ref.watch(clockProvider)();

    final Widget body;
    if (documents.hasError || view.hasError) {
      final error = documents.hasError ? documents.error : view.error;
      body = Center(child: Text(error.toString()));
    } else if (!documents.hasValue || !view.hasValue) {
      body = const Center(child: CircularProgressIndicator());
    } else if (documents.requireValue.isEmpty) {
      body = _EmptyDocuments(onAdd: () => _add(context));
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
        padding: const EdgeInsets.only(bottom: 96),
        children: [
          for (final entry in entries)
            _DocumentTile(
              entry: entry,
              expiry: trip == null
                  ? null
                  : documentExpiry(
                      expiresAt: entry.document.expiresAt,
                      tripEnd: trip.endDate,
                      today: today,
                    ),
              onTap: () => context.push('$_base/${entry.document.id}'),
            ),
        ],
      );
    }

    final hasDocuments = documents.value?.isNotEmpty ?? false;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.moreDocuments)),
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

class _EmptyDocuments extends StatelessWidget {
  const _EmptyDocuments({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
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
    required this.expiry,
    required this.onTap,
  });

  final DocumentEntry entry;
  final DocumentExpiry? expiry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final subtitle = documentPlaceLabel(context, entry);

    return ListTile(
      leading: Icon(documentKindIcon(entry.document.kind), size: 20),
      title: Text(entry.document.title),
      subtitle: subtitle == null
          ? null
          : Text(subtitle, overflow: TextOverflow.ellipsis, maxLines: 2),
      trailing: expiry == null ? null : _ExpiryWarning(expiry: expiry!),
      onTap: onTap,
    );
  }
}

/// Avviso di scadenza: sempre colore di errore **e** icona, mai solo il
/// colore (linee guida).
class _ExpiryWarning extends StatelessWidget {
  const _ExpiryWarning({required this.expiry});

  final DocumentExpiry expiry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final color = theme.colorScheme.error;
    final text = switch (expiry) {
      DocumentExpiry.expired => l10n.documentExpired,
      DocumentExpiry.beforeTripEnd => l10n.documentExpiresBeforeTripEnd,
    };
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 120),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 4,
        children: [
          Icon(Icons.warning_amber, size: 16, color: color),
          Flexible(
            child: Text(
              text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }
}
