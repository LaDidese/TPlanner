import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import '../../features/checklist/data/checklist_tables.dart';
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
  tables: [Trips, Stops, ItineraryItems, ChecklistCategories, ChecklistItems],
)
class AppDatabase extends _$AppDatabase {
  /// [executor] serve solo nei test, per usare un database in memoria.
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _openConnection());

  /// Storia delle versioni:
  /// 1. tabella `trips`;
  /// 2. tabelle `stops` e `itinerary_items` (pagina Itinerario);
  /// 3. tabelle `checklist_categories` e `checklist_items` (pagina Checklist).
  @override
  int get schemaVersion => 3;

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
        final trips = await (select(
          this.trips,
        )..where((t) => t.deletedAt.isNull())).get();
        for (final trip in trips) {
          for (final (i, name) in names.indexed) {
            await into(checklistCategories).insert(
              ChecklistCategoriesCompanion.insert(
                tripId: trip.id,
                name: name,
                position: i,
              ),
            );
          }
        }
      }
    },
  );

  static QueryExecutor _openConnection() {
    // Crea o apre "tplanner.sqlite" nella cartella dei dati dell'app.
    return driftDatabase(name: 'tplanner');
  }
}
