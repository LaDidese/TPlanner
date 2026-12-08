# Pagina Itinerario — piano di implementazione

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** La scheda Itinerario mostra tutti i giorni del viaggio raggruppati per tappa, con voci (orario facoltativo) e tappe da creare, modificare e cancellare, tutto offline.

**Architecture:** Due tabelle Drift nuove (`Stops`, `ItineraryItems`) con migrazione 1 → 2. Una funzione pura costruisce la vista (sezioni → giorni → voci) da viaggio + tappe + voci; un provider Riverpod la espone alla UI. Le schermate seguono lo schema di `features/trips` (repository + provider + `ConsumerWidget`).

**Tech Stack:** Flutter, Dart 3, drift + drift_dev (make-migrations), flutter_riverpod 3, go_router 18, ARB italiano.

**Spec:** `docs/superpowers/specs/2026-12-08-itinerario-design.md`

## Global Constraints
- ID UUID v4 dal mixin `SyncColumns`; ogni tabella ha `createdAt`, `updatedAt`, `deletedAt` (UTC); cancellazione **sempre morbida**.
- Giorni del calendario salvati come mezzanotte UTC con `calendarDateUtc`.
- `startMinutes` = minuti dalla mezzanotte nell'ora locale del viaggio, `0..1439`, null = "da fare in giornata".
- Nessun pacchetto nuovo in `dependencies` o `dev_dependencies`.
- Ogni scritta visibile va in `lib/l10n/app_it.arb` (poi `flutter gen-l10n`, che parte da solo con `flutter run/test`).
- Commenti nel codice in italiano, come nel resto del progetto.
- Un passo è finito solo con `dart format .` e `flutter analyze` puliti e `flutter test` verde.
- Dopo `dart run build_runner build` si committa anche `app_database.g.dart`.

## Review Focus
1. Una voce alle **00:00** (`startMinutes == 0`) è con orario, non "da fare in giornata" → test in Task 2.
2. **Togliere l'orario** in modifica deve riportare `startMinutes` a null nel database → test in Task 3.
3. **Viaggio di un solo giorno** (inizio = fine) → un giorno, "Giorno 1" → test in Task 2.
4. **Tappa cancellata**: i suoi giorni passano a "Senza tappa", le voci restano → test in Task 2 (la funzione riceve solo tappe non cancellate) e Task 3 (lo stream le esclude).
5. **Titolo di soli spazi** non si salva (errore "Campo obbligatorio") → test in Task 5.

---

### Task 1: Tabelle e migrazione 1 → 2

**Files:**
- Modify: `build.yaml`
- Create: `drift_schemas/default/drift_schema_v1.json`, `drift_schema_v2.json` (generati)
- Create: `lib/features/itinerary/data/stops_table.dart`, `lib/features/itinerary/data/itinerary_items_table.dart`
- Modify: `lib/core/database/app_database.dart`, `lib/core/database/app_database.g.dart` (generato)
- Create (generati): `test/drift/default/migration_test.dart` e `test/drift/default/generated/*`
- Delete: `lib/features/itinerary/data/.gitkeep`

**Interfaces:**
- Produces: classi riga `Stop` e `ItineraryItem`; companion `StopsCompanion`, `ItineraryItemsCompanion`; `enum ItemKind { activity, transport, stay }` in `itinerary_items_table.dart`; getter `db.stops`, `db.itineraryItems`.

- [ ] **Step 1: Configura make-migrations e salva lo schema v1 PRIMA di toccare le tabelle**

In `build.yaml`, dentro `drift_dev: options:` aggiungi:
```yaml
          databases:
            default: lib/core/database/app_database.dart
          schema_dir: drift_schemas/
          test_dir: test/drift/
```
Run: `dart run drift_dev make-migrations`
Expected: crea `drift_schemas/default/drift_schema_v1.json`.

- [ ] **Step 2: Scrivi le tabelle**

`Stops` (`@DataClassName('Stop')`, `with SyncColumns`, `primaryKey => {id}`):
`tripId` text · `name` text `withLength(min: 1, max: 100)` · `arrivalDate`, `departureDate` dateTime · `notes` text `withDefault(const Constant(''))` · `lat`, `lng` real nullable.

`ItineraryItems` (`@DataClassName('ItineraryItem')`, `with SyncColumns`, `primaryKey => {id}`):
`tripId` text · `date` dateTime · `startMinutes` integer nullable · `kind` `textEnum<ItemKind>()` · `title` text `withLength(min: 1, max: 200)` · `place` text default `''` · `notes` text default `''`.

Niente `references()` (le chiavi esterne di SQLite non sono attive e la cancellazione è morbida).

- [ ] **Step 3: Registra le tabelle e la migrazione in `AppDatabase`**

`@DriftDatabase(tables: [Trips, Stops, ItineraryItems])`, `schemaVersion => 2`, e:
```dart
@override
MigrationStrategy get migration => MigrationStrategy(
  onCreate: (m) => m.createAll(),
  onUpgrade: (m, from, to) async {
    if (from < 2) {
      await m.createTable(stops);
      await m.createTable(itineraryItems);
    }
  },
);
```
Run: `dart run build_runner build --delete-conflicting-outputs`
Expected: termina senza errori.

- [ ] **Step 4: Genera schema v2 e test di migrazione**

Run: `dart run drift_dev make-migrations`
Expected: crea `drift_schema_v2.json` e `test/drift/default/migration_test.dart`.

- [ ] **Step 5: Completa il test dei dati della migrazione**

Nel test generato, nel caso `1 → 2` con dati: inserisci un viaggio nello schema v1 e verifica che dopo la migrazione esista ancora con lo stesso `id` e `title`, e che `stops` e `itinerary_items` siano vuote.

- [ ] **Step 6: Esegui i test**

Run: `flutter test`
Expected: tutti verdi, compreso `test/drift/default/migration_test.dart`.

- [ ] **Step 7: Commit**
```bash
git add build.yaml drift_schemas lib/core/database lib/features/itinerary/data test/drift
git commit -m "Itinerario: tabelle Stops e ItineraryItems, migrazione dello schema a v2"
```

---

### Task 2: Funzioni pure — orari e costruzione della vista

**Files:**
- Modify: `lib/core/utils/dates.dart`, `test/core/dates_test.dart`
- Create: `lib/features/itinerary/data/itinerary_view.dart`
- Test: `test/features/itinerary/itinerary_view_test.dart`

**Interfaces:**
- Consumes: `Trip`, `Stop`, `ItineraryItem` (Task 1).
- Produces:
```dart
// dates.dart
String formatMinutes(int minutes);            // 492 -> '08:12', 0 -> '00:00'
int minutesOf(int hour, int minute);          // (8, 12) -> 492
List<DateTime> tripDays(DateTime start, DateTime end); // mezzanotti UTC, inclusi entrambi

// itinerary_view.dart
class ItineraryDay {
  final DateTime date;        // mezzanotte UTC
  final int dayNumber;        // da 1
  final List<ItineraryItem> timed;    // ordinati per startMinutes, poi createdAt
  final List<ItineraryItem> untimed;  // ordinati per createdAt
}
class ItinerarySection {
  final Stop? stop;           // null = "Senza tappa"
  final List<ItineraryDay> days;
}
class ItineraryView {
  final List<ItinerarySection> sections;
  final List<ItineraryItem> outOfRange; // per date, poi startMinutes (null in fondo), poi createdAt
}
ItineraryView buildItineraryView({
  required Trip trip,
  required List<Stop> stops,          // già senza cancellate
  required List<ItineraryItem> items, // già senza cancellate
});
```

- [ ] **Step 1: Scrivi i test che falliscono**

In `dates_test.dart`: `formatMinutes(492) == '08:12'`, `formatMinutes(0) == '00:00'`, `formatMinutes(1439) == '23:59'`, `minutesOf(8, 12) == 492`; `tripDays(utc(2027,5,13), utc(2027,5,15))` ha 3 elementi, primo `utc(2027,5,13)`, ultimo `utc(2027,5,15)`; `tripDays` con inizio = fine ha 1 elemento.

In `itinerary_view_test.dart` (righe costruite a mano con i costruttori generati di `Trip`, `Stop`, `ItineraryItem`; viaggio 13–17 maggio 2027):
- `'senza tappe: una sezione Senza tappa con tutti i giorni'` → 1 sezione, `stop == null`, 5 giorni, `dayNumber` 1..5.
- `'viaggio di un giorno'` → 1 giorno, `dayNumber == 1`.
- `'giorno di trasferimento va alla tappa di arrivo'` → Firenze 13–15, Siena 15–16: il 15 sta nella sezione Siena; sezioni `[Firenze(13,14), Siena(15,16), null(17)]`.
- `'a parità di arrivo vince la tappa creata prima'`.
- `'ritorno nella stessa città: due sezioni separate'` → tappe A "Roma" 13–14, B "Napoli" 15, C "Roma" 16–17 (righe distinte): sezioni in ordine `[A, B, C]`.
- `'giorni consecutivi della stessa tappa in una sola sezione'`.
- `'voce alle 00:00 è con orario'` → `startMinutes: 0` finisce in `timed`.
- `'ordine: con orario per minuti poi createdAt, senza orario per createdAt'`.
- `'voci fuori dalle date vanno in outOfRange'` → voce il 20 maggio non compare nei giorni, compare in `outOfRange`.
- `'tappa assente (cancellata): i suoi giorni vanno in Senza tappa'` → lista tappe vuota, voci intatte.

- [ ] **Step 2: Esegui e verifica che falliscano**

Run: `flutter test test/core/dates_test.dart test/features/itinerary/itinerary_view_test.dart`
Expected: FAIL (funzioni non definite).

- [ ] **Step 3: Implementa**

Regola della tappa di un giorno D: tra le tappe con `arrivalDate <= D <= departureDate`, quella con `arrivalDate` più recente; a parità, `createdAt` minore. Una nuova sezione inizia quando la tappa (per `id`, o null) cambia rispetto al giorno prima. Confronta solo mezzanotti UTC (usa `calendarDateUtc` sugli ingressi).

- [ ] **Step 4: Esegui e verifica che passino**

Run: stesso comando dello Step 2. Expected: PASS.

- [ ] **Step 5: Commit**
```bash
git add lib/core/utils/dates.dart test/core/dates_test.dart lib/features/itinerary/data/itinerary_view.dart test/features/itinerary
git commit -m "Itinerario: raggruppamento dei giorni per tappa e utilità per gli orari"
```

---

### Task 3: Repository e provider

**Files:**
- Create: `lib/features/itinerary/data/itinerary_repository.dart`, `lib/features/itinerary/data/itinerary_providers.dart`
- Test: `test/features/itinerary/itinerary_repository_test.dart`

**Interfaces:**
- Consumes: Task 1 (tabelle), Task 2 (`buildItineraryView`), `tripProvider`, `appDatabaseProvider` da `trip_providers.dart`.
- Produces:
```dart
class ItineraryRepository {
  ItineraryRepository(AppDatabase db);
  Stream<List<Stop>> watchStops(String tripId);          // non cancellate, per arrivalDate poi createdAt
  Stream<Stop?> watchStop(String id);
  Stream<List<ItineraryItem>> watchItems(String tripId); // non cancellate
  Stream<ItineraryItem?> watchItem(String id);
  Future<String> createStop({required String tripId, required String name,
      required DateTime arrivalDate, required DateTime departureDate, String notes = ''});
  Future<void> updateStop(String id, {required String name,
      required DateTime arrivalDate, required DateTime departureDate, required String notes});
  Future<void> deleteStop(String id);
  Future<String> createItem({required String tripId, required DateTime date,
      int? startMinutes, required ItemKind kind, required String title,
      String place = '', String notes = ''});
  Future<void> updateItem(String id, {required DateTime date, required int? startMinutes,
      required ItemKind kind, required String title, required String place, required String notes});
  Future<void> deleteItem(String id);
}

final itineraryRepositoryProvider = Provider<ItineraryRepository>(...);
final stopsProvider = StreamProvider.family<List<Stop>, String>(...);        // per tripId
final stopProvider = StreamProvider.family<Stop?, String>(...);              // per stopId
final itineraryItemProvider = StreamProvider.family<ItineraryItem?, String>(...); // per itemId
final itineraryViewProvider = Provider.family<AsyncValue<ItineraryView?>, String>(...);
// per tripId: loading/error se uno dei tre stream lo è; data(null) se il viaggio non esiste
```
Regole: testi con `trim()`; date con `calendarDateUtc`; `ArgumentError` se `departureDate < arrivalDate` o `startMinutes` fuori da `0..1439`; `update*` e `delete*` scrivono `updatedAt = nowUtc()`; `update*` scrive `startMinutes` sempre (anche null, con `Value(startMinutes)`).

- [ ] **Step 1: Scrivi i test che falliscono** (stesso schema di `trip_repository_test.dart`, database in memoria)
- `'crea una tappa e la ritrova, date normalizzate e nome senza spazi'`.
- `'tappa con partenza prima dell\'arrivo: ArgumentError'`.
- `'le tappe sono ordinate per arrivo e filtrate per viaggio'` (due viaggi).
- `'deleteStop la toglie dallo stream ma la riga resta con deletedAt'`.
- `'crea una voce senza orario'` → `startMinutes` null, `kind` corretto.
- `'startMinutes 1440 o -1: ArgumentError'`.
- `'updateItem con startMinutes null toglie l\'orario'` (crea con 492, aggiorna con null, rilegge: null; `updatedAt` > `createdAt` o uguale).
- `'deleteItem la toglie dallo stream'`.

- [ ] **Step 2: Esegui e verifica che falliscano**

Run: `flutter test test/features/itinerary/itinerary_repository_test.dart`  Expected: FAIL.

- [ ] **Step 3: Implementa repository e provider** (come `TripRepository` e `trip_providers.dart`).

- [ ] **Step 4: Esegui e verifica che passino** — stesso comando. Expected: PASS.

- [ ] **Step 5: Commit**
```bash
git add lib/features/itinerary/data test/features/itinerary
git commit -m "Itinerario: repository e provider di tappe e voci"
```

---

### Task 4: Riga della voce con lo spazio per il biglietto

**Files:**
- Create: `lib/features/itinerary/ui/itinerary_item_tile.dart`
- Modify: `lib/l10n/app_it.arb`
- Test: `test/features/itinerary/itinerary_item_tile_test.dart`
- Delete: `lib/features/itinerary/ui/.gitkeep` se presente

**Interfaces:**
- Consumes: `ItineraryItem`, `ItemKind`, `formatMinutes`.
- Produces:
```dart
class ItineraryItemTile extends StatelessWidget {
  const ItineraryItemTile({super.key, required this.item, this.onTap, this.onTicketTap});
  final ItineraryItem item;
  final VoidCallback? onTap;
  final VoidCallback? onTicketTap; // null = nessuna iconcina (oggi sempre null)
}
IconData itemKindIcon(ItemKind kind); // activity: Icons.local_activity_outlined,
                                      // transport: Icons.directions_transit_outlined,
                                      // stay: Icons.hotel_outlined
```
Aspetto: a sinistra l'orario (`formatMinutes`) o un cerchietto vuoto se senza orario; icona del tipo; titolo; `place` come sottotitolo se non vuoto; a destra `IconButton(Icons.confirmation_number_outlined, tooltip: itineraryOpenTicket)` solo se `onTicketTap != null`.

ARB: `"itineraryOpenTicket": "Apri il biglietto"`.

- [ ] **Step 1: Test che falliscono**
- `'mostra orario, titolo e luogo'` → `'08:12'`, titolo, luogo visibili.
- `'senza onTicketTap non c\'è l\'iconcina'` → `find.byIcon(Icons.confirmation_number_outlined)` findsNothing.
- `'con onTicketTap mostra l\'iconcina e la chiama al tocco, senza chiamare onTap'`.

- [ ] **Step 2: Verifica che falliscano** — `flutter test test/features/itinerary/itinerary_item_tile_test.dart`. Expected: FAIL.
- [ ] **Step 3: Implementa il widget e la stringa ARB.**
- [ ] **Step 4: Verifica che passino.** Expected: PASS.
- [ ] **Step 5: Commit**
```bash
git add lib/features/itinerary/ui lib/l10n test/features/itinerary
git commit -m "Itinerario: riga della voce con lo spazio per l'iconcina del biglietto"
```

---

### Task 5: Modulo della voce e rotte

**Files:**
- Create: `lib/features/itinerary/ui/item_form_screen.dart`
- Modify: `lib/app/router.dart`, `test/app/router_test.dart`, `lib/l10n/app_it.arb`
- Test: `test/features/itinerary/item_form_screen_test.dart`

**Interfaces:**
- Consumes: `itineraryRepositoryProvider`, `itineraryItemProvider`, `tripProvider`, `itemKindIcon`.
- Produces:
```dart
class ItemFormScreen extends ConsumerStatefulWidget {
  const ItemFormScreen({super.key, required this.tripId, this.itemId, this.initialDate});
  final String tripId;
  final String? itemId;        // null = nuova voce
  final DateTime? initialDate; // giorno preselezionato (nuova voce)
}
```
Rotte (dentro il ramo `itinerary`; `_tab` riceve un parametro facoltativo `routes` per le sottorotte):
- `itinerary/items/new?date=YYYY-MM-DD` → `ItemFormScreen(tripId, initialDate: date)` (data assente o non valida → primo giorno del viaggio)
- `itinerary/items/:itemId` → `ItemFormScreen(tripId, itemId: ...)`
- `itinerary/stops`, `itinerary/stops/new`, `itinerary/stops/:stopId` → registrate qui con le schermate del Task 6 (in questo task: segnaposto `PlaceholderView`, sostituiti nel Task 6).
- Le rotte `new` vanno elencate prima di quelle con `:id`. I moduli si aprono sopra la barra in basso (`parentNavigatorKey` del navigatore radice).

Campi: titolo (obbligatorio, `trim` non vuoto → `tripFormRequired`), tipo (`SegmentedButton<ItemKind>`, default `activity`), giorno (`showDatePicker` tra `trip.startDate` e `trip.endDate`), orario facoltativo (`showTimePicker` + pulsante per toglierlo), luogo, note. In modifica: pulsante Elimina con dialogo di conferma → `deleteItem` → `pop`. Salva → `createItem`/`updateItem` → `pop`. Per il giorno iniziale di una nuova voce senza `initialDate`: oggi (data del telefono) se dentro il viaggio, altrimenti `trip.startDate`.

ARB:
```
"itemFormNewTitle": "Nuova voce",
"itemFormEditTitle": "Modifica voce",
"itemFormTitle": "Titolo",
"itemFormKind": "Tipo",
"itemKindActivity": "Attività",
"itemKindTransport": "Trasporto",
"itemKindStay": "Pernottamento",
"itemFormDate": "Giorno",
"itemFormTime": "Orario",
"itemFormNoTime": "Nessun orario (da fare in giornata)",
"itemFormRemoveTime": "Togli l'orario",
"itemFormPlace": "Luogo o indirizzo",
"itemFormNotes": "Note",
"formSave": "Salva",
"formDelete": "Elimina",
"formCancel": "Annulla",
"itemDeleteConfirm": "Eliminare questa voce?"
```

- [ ] **Step 1: Test che falliscono**
- In `router_test.dart`: `/trips/abc/itinerary/items/new`, `/trips/abc/itinerary/items/x1`, `/trips/abc/itinerary/stops`, `/trips/abc/itinerary/stops/new`, `/trips/abc/itinerary/stops/s1` hanno match senza errore con `tripId == 'abc'`; `items/new` **non** ha `pathParameters['itemId']`.
- In `item_form_screen_test.dart` (ProviderScope con database in memoria, come `trip_navigation_test.dart`, schermata montata direttamente in un `MaterialApp` con le localizzazioni):
  - `'titolo di soli spazi: errore e nessun salvataggio'` → compare `'Campo obbligatorio'`, `watchItems` vuoto.
  - `'salva una voce nuova sul giorno preselezionato, senza orario'`.
  - `'in modifica carica i campi e salva le modifiche'`.

- [ ] **Step 2: Verifica che falliscano.** Expected: FAIL.
- [ ] **Step 3: Implementa modulo, rotte e stringhe.**
- [ ] **Step 4: Verifica che passino** — `flutter test`. Expected: PASS.
- [ ] **Step 5: Commit**
```bash
git add lib test
git commit -m "Itinerario: modulo per creare, modificare ed eliminare una voce"
```

---

### Task 6: Elenco e modulo delle tappe

**Files:**
- Create: `lib/features/itinerary/ui/stops_screen.dart`, `lib/features/itinerary/ui/stop_form_screen.dart`
- Modify: `lib/app/router.dart` (sostituisce i segnaposto del Task 5), `lib/l10n/app_it.arb`
- Test: `test/features/itinerary/stop_form_screen_test.dart`

**Interfaces:**
- Consumes: `stopsProvider`, `stopProvider`, `itineraryRepositoryProvider`, `tripProvider`, `TripDatesText` (da `trips/ui/trip_dates_text.dart`) per mostrare le date.
- Produces:
```dart
class StopsScreen extends ConsumerWidget { const StopsScreen({super.key, required this.tripId}); }
class StopFormScreen extends ConsumerStatefulWidget {
  const StopFormScreen({super.key, required this.tripId, this.stopId});
}
```
`StopsScreen`: elenco in ordine di arrivo (nome + date), tocco → `stops/:stopId`, pulsante flottante "Nuova tappa" → `stops/new`, stato vuoto con testo `stopsEmpty`.
`StopFormScreen`: nome (obbligatorio), date con `showDateRangePicker` tra `trip.startDate` e `trip.endDate` (arrivo = inizio, partenza = fine dell'intervallo), note; Elimina con conferma in modifica.

ARB:
```
"stopsTitle": "Tappe",
"stopsEmpty": "Nessuna tappa.\nAggiungi le città o le zone del viaggio.",
"stopsNew": "Nuova tappa",
"stopFormNewTitle": "Nuova tappa",
"stopFormEditTitle": "Modifica tappa",
"stopFormName": "Nome della tappa",
"stopFormNameHint": "es. Firenze",
"stopFormDates": "Arrivo e partenza",
"stopFormDatesRequired": "Scegli le date della tappa",
"stopFormNotes": "Note",
"stopDeleteConfirm": "Eliminare questa tappa? Le voci dell'itinerario restano."
```

- [ ] **Step 1: Test che falliscono**
- `'nome vuoto: errore e nessun salvataggio'`.
- `'senza date: messaggio Scegli le date della tappa'`.
- `'in modifica, Elimina e conferma: la tappa sparisce dallo stream'`.

- [ ] **Step 2: Verifica che falliscano.** Expected: FAIL.
- [ ] **Step 3: Implementa le due schermate, le rotte e le stringhe.**
- [ ] **Step 4: Verifica che passino** — `flutter test`. Expected: PASS.
- [ ] **Step 5: Commit**
```bash
git add lib test
git commit -m "Itinerario: elenco e modulo delle tappe"
```

---

### Task 7: Schermata Itinerario

**Files:**
- Modify: `lib/features/itinerary/ui/itinerary_screen.dart`, `lib/l10n/app_it.arb`
- Test: `test/app/itinerary_flow_test.dart`

**Interfaces:**
- Consumes: `itineraryViewProvider`, `ItineraryItemTile`, rotte dei Task 5 e 6.
- Produces: `ItineraryScreen({required String tripId})` (firma invariata).

Struttura: `Scaffold` con `AppBar` (azioni: `Icons.calendar_month_outlined` "Vai al giorno", `Icons.place_outlined` "Tappe" → `stops`), pulsante flottante "Nuova voce" → `items/new`.
Corpo: `SingleChildScrollView` + `Column` (i giorni di un viaggio sono pochi: si costruiscono tutti, così "vai al giorno" usa una `GlobalKey` per giorno e `Scrollable.ensureVisible`). Per ogni sezione: intestazione con nome della tappa e date (tocco → `stops/:stopId`) o "Senza tappa"; per ogni giorno: intestazione `itineraryDayHeader` con `[+]` → `items/new?date=YYYY-MM-DD`; voci con orario; se ci sono voci senza orario, l'etichetta `itineraryUntimed` e le voci; se il giorno è vuoto, `itineraryDayEmpty`. In fondo, se `outOfRange` non è vuoto, la sezione `itineraryOutOfRange`. Tocco su una voce → `items/:itemId`. `onTicketTap` sempre null.
All'apertura (una sola volta, dopo il primo disegno con dati): se la data del telefono cade nel viaggio, `ensureVisible` su quel giorno.
"Vai al giorno": `showDatePicker` limitato al viaggio → `ensureVisible`.
Data del giorno formattata con `DateFormat('EEE d MMM', 'it')` di `intl`.

ARB:
```
"itineraryGoToDay": "Vai al giorno",
"itineraryStops": "Tappe",
"itineraryNewItem": "Nuova voce",
"itineraryNoStop": "Senza tappa",
"itineraryDayHeader": "{date} · Giorno {number}"  (placeholders: date String, number int),
"itineraryAddToDay": "Aggiungi a questo giorno",
"itineraryUntimed": "Da fare in giornata",
"itineraryDayEmpty": "Nessun programma",
"itineraryOutOfRange": "Fuori dalle date del viaggio"
```

- [ ] **Step 1: Test che falliscono** (stesso schema e helper `_settle` di `trip_navigation_test.dart`, viaggio 13–15 maggio 2027 creato con `runAsync`)
- `'mostra tutti i giorni, Senza tappa e Nessun programma'` → `'Giorno 1'`, `'Giorno 3'`, `'Senza tappa'` visibili, `'Nessun programma'` findsNWidgets(3).
- `'crea una voce dal + del giorno e la vede nel giorno giusto'` → tocca il `[+]` del Giorno 2, scrive il titolo, Salva; torna sull'itinerario e trova il titolo.
- `'una tappa raggruppa i suoi giorni'` → tappa creata via repository 13–14: il nome compare come intestazione, `'Senza tappa'` compare una volta (per il 15).

- [ ] **Step 2: Verifica che falliscano.** Expected: FAIL.
- [ ] **Step 3: Implementa la schermata e le stringhe.**
- [ ] **Step 4: Verifica completa**

Run: `dart format . && flutter analyze && flutter test`
Expected: nessuna modifica di formato rimasta, "No issues found!", tutti i test verdi.

- [ ] **Step 5: Prova sul simulatore** (iPhone 18 Pro in DeviceHub, `flutter run`): crea un viaggio, due tappe, voci con e senza orario, una alle 00:00; vai al giorno; cancella una tappa e controlla che i giorni passino a "Senza tappa"; riavvia l'app e controlla che tutto sia rimasto.

- [ ] **Step 6: Commit**
```bash
git add lib test
git commit -m "Itinerario: schermata con giorni raggruppati per tappa"
```
