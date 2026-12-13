import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import '../../features/checklist/data/checklist_tables.dart';
import '../../features/documents/data/documents_table.dart';
import '../../features/itinerary/data/itinerary_items_table.dart';
import '../../features/itinerary/data/stops_table.dart';
import '../../features/trips/data/trips_table.dart';
// Servono al codice generato, che usa newId() e nowUtc() come valori di default.
import '../utils/dates.dart';
import '../utils/ids.dart';

// Questo file viene generato da `dart run build_runner build`.
// Non va modificato a mano.
part 'app_database.g.dart';

/// Il database locale dell'app (un file SQLite sul telefono).
///
/// Qui si elencano tutte le tabelle. Quando aggiungeremo una tabella
/// o una colonna, aumenteremo [schemaVersion] e scriveremo una migrazione.
@DriftDatabase(
  tables: [
    Trips,
    Stops,
    ItineraryItems,
    ChecklistCategories,
    ChecklistItems,
    Documents,
  ],
)
class AppDatabase extends _$AppDatabase {
  /// [executor] serve solo nei test, per usare un database in memoria.
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _openConnection());

  /// Storia delle versioni:
  /// 1. tabella `trips`;
  /// 2. tabelle `stops` e `itinerary_items` (pagina Itinerario);
  /// 3. tabelle `checklist_categories` e `checklist_items` (pagina Checklist);
  /// 4. `sort_mode` sulle categorie e `position` sulle voci della checklist;
  /// 5. tabella `documents` (documenti offline);
  /// 6. `checklist_item_id` sui documenti (documento collegato a una voce);
  /// 7. `kind` sulle categorie: ogni viaggio ha le due categorie fisse.
  @override
  int get schemaVersion => 7;

  /// Come passare da una versione all'altra senza perdere i dati.
  ///
  /// È come aggiornare il layout dei dati in flash con una routine di
  /// conversione: ogni `if` porta il database avanti di una versione.
  @override
  MigrationStrategy get migration => MigrationStrategy(
    // App appena installata: crea tutte le tabelle della versione attuale.
    onCreate: (m) => m.createAll(),
    // App aggiornata: parte dalla versione salvata sul telefono (`from`).
    // Tutto dentro una transazione: drift non la apre da solo e salva la
    // versione solo alla fine. Se qualcosa fallisce a metà (errore, app
    // chiusa da iOS), SQLite annulla tutto, anche gli ALTER TABLE, e al
    // riavvio la migrazione riparte da capo.
    onUpgrade: (m, from, to) async {
      await transaction(() async {
        if (from < 2) {
          await m.createTable(stops);
          await m.createTable(itineraryItems);
        }
        if (from < 3) {
          await m.createTable(checklistCategories);
          await m.createTable(checklistItems);
          // I viaggi già esistenti (non cancellati) ricevono subito le due
          // categorie fisse.
          for (final tripId in await _liveTripIds()) {
            await _insertFixedCategories(tripId);
          }
        }
        // Chi arriva da prima della 3 ha già le colonne nuove: le tabelle
        // appena create seguono lo schema attuale.
        if (from >= 3 && from < 4) {
          await m.addColumn(checklistCategories, checklistCategories.sortMode);
          await m.addColumn(checklistItems, checklistItems.position);
          // Le voci esistenti ricevono 0, 1, 2... per categoria, nell'ordine
          // di creazione (a parità, per ID). SQL diretto, come sopra.
          final rows = await customSelect(
            'SELECT id, category_id FROM checklist_items '
            'ORDER BY category_id, created_at, id',
          ).get();
          final next = <String, int>{};
          for (final row in rows) {
            final categoryId = row.read<String>('category_id');
            final position = next[categoryId] ?? 0;
            next[categoryId] = position + 1;
            await customStatement(
              'UPDATE checklist_items SET position = ? WHERE id = ?',
              [position, row.read<String>('id')],
            );
          }
        }
        if (from < 5) {
          await m.createTable(documents);
        }
        // Il collegamento alla checklist: solo per chi aveva già la tabella
        // (da v5); da prima la tabella nasce già con la colonna.
        if (from >= 5 && from < 6) {
          await m.addColumn(documents, documents.checklistItemId);
        }
        // Le categorie libere diventano le due fisse: solo per chi aveva già
        // le categorie (da v3); da prima nascono già fisse (vedi sopra).
        if (from >= 3 && from < 7) {
          await m.addColumn(checklistCategories, checklistCategories.kind);
          for (final tripId in await _liveTripIds()) {
            await _convertToFixedCategories(tripId);
          }
        }
      });
    },
  );

  /// ID dei viaggi non cancellati, letti con SQL diretto (serve nelle
  /// migrazioni, quando le tabelle possono essere di una versione vecchia).
  Future<List<String>> _liveTripIds() async {
    final rows = await customSelect(
      'SELECT id FROM trips WHERE deleted_at IS NULL',
    ).get();
    return [for (final row in rows) row.read<String>('id')];
  }

  /// Crea le due categorie fisse di un viaggio (`position` 0 e 1, ordine
  /// per scadenza, ID nuovi come sempre con `newId()`) e restituisce l'ID
  /// di "Preparazione viaggio". Il nome è quello di `kind`.
  /// [preparationSortMode] è l'ordine di "Preparazione viaggio".
  Future<String> _insertFixedCategories(
    String tripId, {
    ChecklistSortMode preparationSortMode = ChecklistSortMode.due,
  }) async {
    String? preparationId;
    for (final kind in ChecklistCategoryKind.values) {
      final id = newId();
      await into(checklistCategories).insert(
        ChecklistCategoriesCompanion.insert(
          id: Value(id),
          tripId: tripId,
          name: kind.name,
          kind: Value(kind),
          position: kind.index,
          sortMode: Value(
            kind == ChecklistCategoryKind.preparation
                ? preparationSortMode.name
                : ChecklistSortMode.due.name,
          ),
        ),
      );
      if (kind == ChecklistCategoryKind.preparation) preparationId = id;
    }
    return preparationId!;
  }

  /// Migrazione alla v7 di un viaggio: crea le due categorie fisse, sposta
  /// in "Preparazione viaggio" tutte le voci non cancellate delle vecchie
  /// categorie (in ordine di categoria, poi di voce; posizioni da 0) e
  /// cancella le vecchie categorie (morbido). Se almeno una vecchia
  /// categoria era in ordine manuale, anche "Preparazione viaggio" lo è:
  /// le voci hanno già in `position` l'ordine di prima. Le voci cancellate
  /// restano
  /// dove sono; gli ID delle voci non cambiano, quindi i documenti
  /// collegati restano collegati.
  Future<void> _convertToFixedCategories(String tripId) async {
    final now = nowUtc();
    // Lette prima di creare quelle nuove: sono tutte e sole le vecchie.
    final oldCategories = await customSelect(
      'SELECT id, sort_mode FROM checklist_categories '
      'WHERE trip_id = ? AND deleted_at IS NULL '
      'ORDER BY position, created_at, id',
      variables: [Variable.withString(tripId)],
    ).get();
    final anyManual = oldCategories.any(
      (c) => c.read<String>('sort_mode') == ChecklistSortMode.manual.name,
    );
    final preparationId = await _insertFixedCategories(
      tripId,
      preparationSortMode: anyManual
          ? ChecklistSortMode.manual
          : ChecklistSortMode.due,
    );

    var position = 0;
    for (final category in oldCategories) {
      final categoryId = category.read<String>('id');
      final items = await customSelect(
        'SELECT id FROM checklist_items '
        'WHERE category_id = ? AND deleted_at IS NULL '
        'ORDER BY position, created_at, id',
        variables: [Variable.withString(categoryId)],
      ).get();
      for (final item in items) {
        await (update(
          checklistItems,
        )..where((i) => i.id.equals(item.read<String>('id')))).write(
          ChecklistItemsCompanion(
            categoryId: Value(preparationId),
            position: Value(position++),
            updatedAt: Value(now),
          ),
        );
      }
      await (update(
        checklistCategories,
      )..where((c) => c.id.equals(categoryId))).write(
        ChecklistCategoriesCompanion(
          deletedAt: Value(now),
          updatedAt: Value(now),
        ),
      );
    }
  }

  static QueryExecutor _openConnection() {
    // Crea o apre "tplanner.sqlite" nella cartella dei dati dell'app.
    return driftDatabase(name: 'tplanner');
  }
}
