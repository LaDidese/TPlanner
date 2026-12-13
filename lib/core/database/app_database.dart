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
  /// 5. tabella `documents` (documenti offline).
  @override
  int get schemaVersion => 6;

  /// Come passare da una versione all'altra senza perdere i dati.
  ///
  /// È come aggiornare il layout dei dati in flash con una routine di
  /// conversione: ogni `if` porta il database avanti di una versione.
  @override
  MigrationStrategy get migration => MigrationStrategy(
    // App appena installata: crea tutte le tabelle della versione attuale.
    onCreate: (m) => m.createAll(),
    // App aggiornata: parte dalla versione salvata sul telefono (`from`).
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await m.createTable(stops);
        await m.createTable(itineraryItems);
      }
      if (from < 3) {
        await m.createTable(checklistCategories);
        await m.createTable(checklistItems);
        // I viaggi già esistenti ricevono le categorie pronte. I nomi sono
        // letterali italiani perché la migrazione non ha le traduzioni
        // (AppLocalizations richiede un contesto).
        const names = [
          'Da prenotare',
          'Documenti',
          'Vestiti',
          'Igiene',
          'Elettronica',
          'Varie',
        ];
        // Leggo solo gli ID con SQL diretto: la tabella `trips` attuale
        // potrebbe avere colonne che nella versione 2 non esistevano.
        final tripRows = await customSelect(
          'SELECT id FROM trips WHERE deleted_at IS NULL',
        ).get();
        for (final row in tripRows) {
          final tripId = row.read<String>('id');
          for (final (i, name) in names.indexed) {
            await into(checklistCategories).insert(
              ChecklistCategoriesCompanion.insert(
                tripId: tripId,
                name: name,
                position: i,
              ),
            );
          }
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
    },
  );

  static QueryExecutor _openConnection() {
    // Crea o apre "tplanner.sqlite" nella cartella dei dati dell'app.
    return driftDatabase(name: 'tplanner');
  }
}
