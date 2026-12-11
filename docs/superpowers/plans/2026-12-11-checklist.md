# Checklist del viaggio — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** La scheda Checklist di ogni viaggio diventa un elenco di voci (oggetti da portare e attività prima di partire) raggruppate in categorie libere, con scadenza facoltativa e spunta.

**Architecture:** Stessa struttura dell'Itinerario: due tabelle Drift in `lib/features/checklist/data/`, un `ChecklistRepository` con stream, provider Riverpod, una funzione pura che costruisce la vista (ordine, conteggi, scadenze passate) e le schermate in `ui/`. Le categorie pronte nascono con il viaggio (`createTrip`) e, per i viaggi esistenti, con la migrazione 2 → 3.

**Tech Stack:** Flutter 3.50, Dart 3, Riverpod 3, Drift (+ `drift_dev make-migrations`), go_router, ARB l10n.

**Spec:** `docs/superpowers/specs/2026-12-11-checklist-design.md`

## Global Constraints

- Nessun pacchetto nuovo.
- ID UUID v4 (`newId`), date UTC (`nowUtc`), cancellazione morbida con `deletedAt`, `updatedAt` aggiornato a ogni modifica (mixin `SyncColumns`, `lib/core/database/sync_columns.dart`).
- `dueDate`: data di calendario a mezzanotte UTC (`calendarDateUtc`, `lib/core/utils/dates.dart`).
- Testi solo in `lib/l10n/app_it.arb`, poi `flutter gen-l10n`; commenti e messaggi di commit in italiano.
- Validazione testi con `textValidator(context, max: …)`; errori di salvataggio con `showSaveError` (`lib/core/widgets/text_validation.dart`).
- "Oggi" letto da `clockProvider` (`lib/core/utils/clock.dart`), mai `DateTime.now()` diretto nella UI.
- Prima di chiudere un task: `dart format .`, `flutter analyze` pulito, `flutter test` tutto verde.
- Commit che finiscono con `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.

## Review Focus

1. L'utente cancella tutte le categorie: la pagina mostra il messaggio con "Nuova categoria" e il **+** non apre un modulo senza categorie; le categorie non ricompaiono.
2. Una voce spostata in un'altra categoria dal modulo di modifica sparisce dalla vecchia e compare nella nuova, con i conteggi giusti in entrambe.
3. Scadenza oggi = non passata; ieri = passata; a mezzanotte del telefono con fuso diverso da UTC (es. telefono a UTC+9 alle 00:30) "oggi" è la data locale, non quella UTC.
4. Cancellare una categoria con voci senza confermare (tocco su "Annulla") non cancella nulla.
5. Titolo con emoji o lunghissimo: il validatore comune lo blocca prima del database, nessun `InvalidDataException`.

---

### Task 1: Tabelle, migrazione 2 → 3 e categorie pronte alla creazione del viaggio

**Files:**
- Create: `lib/features/checklist/data/checklist_tables.dart`
- Modify: `lib/core/database/app_database.dart` (tabelle, `schemaVersion` 3, migrazione)
- Modify: `lib/features/trips/data/trip_repository.dart` (`createTrip`)
- Modify: `lib/features/trips/ui/trip_form_screen.dart` (passa i nomi)
- Modify: `lib/l10n/app_it.arb` (+ generati)
- Create (generati): `drift_schemas/default/drift_schema_v3.json`, `test/drift/default/generated/schema_v3.dart` e aggiornamento di `schema.dart`
- Modify: `test/drift/default/migration_test.dart`, `test/features/trips/trip_repository_test.dart` e ogni altro chiamante di `createTrip` nei test
- Modify: `CLAUDE.md` (modello dei dati)

**Interfaces:**
- Produces:
  - Tabella `ChecklistCategories with SyncColumns`: `tripId` (text), `name` (text, lunghezza 1..100), `position` (int). Riga Drift: `ChecklistCategory`.
  - Tabella `ChecklistItems with SyncColumns`: `tripId`, `categoryId` (text), `title` (text, 1..200), `dueDate` (dateTime nullable), `assigneeId` (text nullable), `done` (bool, default false), `completedAt` (dateTime nullable). Riga Drift: `ChecklistItem`.
  - `TripRepository.createTrip({..., required List<String> defaultCategoryNames})` — in una `transaction`: inserisce il viaggio e una categoria per nome, `position` 0..n-1.
  - Chiavi ARB (testo esatto): `checklistDefaultBooking` "Da prenotare", `checklistDefaultDocuments` "Documenti", `checklistDefaultClothes` "Vestiti", `checklistDefaultToiletries` "Igiene", `checklistDefaultElectronics` "Elettronica", `checklistDefaultMisc` "Varie".
  - `List<String> defaultChecklistCategoryNames(AppLocalizations l10n)` in `lib/features/checklist/ui/default_categories.dart` — le sei stringhe in quest'ordine.

- [ ] **Step 1: Test che falliscono.**
  - `trip_repository_test.dart`: `createTrip(..., defaultCategoryNames: ['A', 'B', 'C'])` → tre categorie del viaggio con nomi A, B, C e position 0, 1, 2; con `[]` nessuna categoria. Se l'inserimento di una categoria fallisce (nome vuoto `''`, che viola la lunghezza minima) non resta nemmeno il viaggio (transazione).
  - `migration_test.dart`: un viaggio salvato in v2 e uno cancellato (`deletedAt` valorizzato); dopo la migrazione a v3 il primo ha sei categorie con i nomi italiani dell'elenco sopra, position 0..5, `id` non vuoti; il cancellato nessuna. I test "simple database migrations" coprono già lo schema.
- [ ] **Step 2:** aggiungi le tabelle, porta `schemaVersion` a 3, poi `dart run drift_dev make-migrations` (genera la fotografia v3 e gli helper dei test) e `dart run build_runner build --delete-conflicting-outputs`. Esegui i test → FAIL sulle asserzioni (non sulla compilazione).
- [ ] **Step 3: Migrazione** in `onUpgrade`, ramo `if (from < 3)`: `m.createTable` per le due tabelle, poi per ogni viaggio con `deletedAt` null inserisci le sei categorie. Qui i nomi sono letterali italiani con un commento che spiega perché (la migrazione non ha le traduzioni); `id` con `newId()`, date con `nowUtc()`.
- [ ] **Step 4:** `createTrip` con `defaultCategoryNames` obbligatorio e `transaction`; aggiorna tutti i chiamanti (nei test passa `const []` dove le categorie non servono). Aggiungi le chiavi ARB e `defaultChecklistCategoryNames`; `trip_form_screen.dart` passa `defaultChecklistCategoryNames(AppLocalizations.of(context))`.
- [ ] **Step 5:** in `CLAUDE.md`, sezione "Modello dei dati": `ChecklistItem: id, tripId, categoryId, title, dueDate?, assigneeId?, done, completedAt?` e nuova riga `ChecklistCategory: id, tripId, name, position`.
- [ ] **Step 6:** `flutter test` → PASS; `dart format .`; `flutter analyze` pulito.
- [ ] **Step 7: Commit** — "Checklist: tabelle, migrazione v3 e categorie pronte con il viaggio".

---

### Task 2: Repository, provider e vista della checklist

**Files:**
- Create: `lib/features/checklist/data/checklist_repository.dart`
- Create: `lib/features/checklist/data/checklist_providers.dart`
- Create: `lib/features/checklist/data/checklist_view.dart`
- Create: `test/features/checklist/checklist_repository_test.dart`, `test/features/checklist/checklist_view_test.dart`

**Interfaces:**
- Consumes: tabelle e righe del Task 1; `appDatabaseProvider` (`lib/features/trips/data/trip_providers.dart`); `calendarDateUtc`.
- Produces:
  - `ChecklistRepository(AppDatabase db)`:
    - `Stream<List<ChecklistCategory>> watchCategories(String tripId)` (non cancellate, per `position` poi `createdAt`)
    - `Stream<List<ChecklistItem>> watchItems(String tripId)` (non cancellate)
    - `Stream<ChecklistItem?> watchItem(String itemId)`
    - `Future<String> createCategory({required String tripId, required String name})` (position = massimo + 1, 0 se nessuna)
    - `Future<void> renameCategory(String id, String name)`
    - `Future<void> deleteCategory(String id)` (categoria e sue voci: stesso istante in `deletedAt` e `updatedAt`, in transazione)
    - `Future<void> reorderCategories(List<String> orderedIds)` (position = indice)
    - `Future<String> createItem({required String tripId, required String categoryId, required String title, DateTime? dueDate})`
    - `Future<void> updateItem(String id, {required String categoryId, required String title, required DateTime? dueDate})` (non tocca `done`/`completedAt`)
    - `Future<void> setDone(String id, bool done)` (`completedAt` = `nowUtc()` se true, null se false)
    - `Future<void> deleteItem(String id)`
    - nomi e titoli salvati con `trim()`; `dueDate` passata da `calendarDateUtc`.
  - Provider: `checklistRepositoryProvider`, `checklistCategoriesProvider` (family tripId), `checklistItemsProvider` (family tripId), `checklistItemProvider` (family itemId), `checklistViewProvider` (family tripId → `AsyncValue<ChecklistView>`, combina categorie, voci e `clockProvider`).
  - In `checklist_view.dart`:
    - `class ChecklistSection { final ChecklistCategory category; final List<ChecklistItem> items; int get doneCount; }`
    - `class ChecklistView { final List<ChecklistSection> sections; int get doneCount; int get totalCount; }`
    - `ChecklistView buildChecklistView({required List<ChecklistCategory> categories, required List<ChecklistItem> items})` — sezioni nell'ordine delle categorie; voci di categorie inesistenti ignorate; ordine delle voci: non fatte con scadenza (scadenza crescente, poi `createdAt`), non fatte senza scadenza (`createdAt`), fatte (`createdAt`).
    - `bool isOverdue(ChecklistItem item, DateTime nowLocal)` — `!item.done && dueDate != null && dueDate.isBefore(calendarDateUtc(nowLocal))`.

- [ ] **Step 1: Test che falliscono.**
  - Repository (database in memoria, come `itinerary_repository_test.dart`): `createCategory` dopo le categorie pronte prende position max+1; `renameCategory` cambia nome e `updatedAt`; `deleteCategory` fa sparire categoria e voci dagli stream e i loro `deletedAt` sono uguali; `reorderCategories(['c','a','b'])` dà quell'ordine; `setDone(true)` imposta `completedAt`, `setDone(false)` lo azzera; `updateItem` sposta la voce di categoria e non cambia `done`/`completedAt`; `dueDate` `DateTime(2027, 1, 10, 15, 30)` salvata come `DateTime.utc(2027, 1, 10)`.
  - Vista: ordine delle voci come sopra (caso misto con 2 scadenze, 2 senza, 2 fatte); conteggi per sezione e totali; categoria vuota presente con `items` vuota; voce con `categoryId` sconosciuto esclusa.
  - `isOverdue`: scadenza ieri → true; oggi → false; fatta e passata → false; senza scadenza → false; `nowLocal = DateTime(2027, 1, 10, 0, 30)` (ora locale) con scadenza `DateTime.utc(2027, 1, 9)` → true e con `DateTime.utc(2027, 1, 10)` → false.
- [ ] **Step 2:** esegui i test → FAIL.
- [ ] **Step 3:** implementa repository, vista e provider (modello: `itinerary_repository.dart`, `itinerary_view.dart`, `itinerary_providers.dart`).
- [ ] **Step 4:** `flutter test` → PASS; `dart format .`; `flutter analyze` pulito.
- [ ] **Step 5: Commit** — "Checklist: repository, provider e vista con ordine e scadenze".

---

### Task 3: Modulo voce (nuova e modifica) e rotte

**Files:**
- Create: `lib/features/checklist/ui/checklist_item_form_screen.dart`
- Modify: `lib/app/router.dart` (sottorotte della scheda checklist)
- Modify: `lib/l10n/app_it.arb` (+ generati)
- Create: `test/features/checklist/checklist_item_form_screen_test.dart`

**Interfaces:**
- Consumes: provider e repository del Task 2.
- Produces:
  - `ChecklistItemFormScreen({required String tripId, String? itemId, String? categoryId})` — `itemId` null = nuova voce; `categoryId` = categoria preselezionata (altrimenti la prima).
  - Rotte (con `parentNavigatorKey: rootNavigatorKey`, "new" prima di ":itemId", come quelle dell'Itinerario): `/trips/:tripId/checklist/items/new?category=<id>` e `/trips/:tripId/checklist/items/:itemId`.
  - Testi ARB (esatti): `checklistItemNew` "Nuova voce", `checklistItemEdit` "Modifica voce", `checklistItemTitle` "Cosa", `checklistItemCategory` "Categoria", `checklistItemDueDate` "Scadenza", `checklistItemNoDueDate` "Nessuna scadenza", `checklistItemDelete` "Elimina".

- [ ] **Step 1: Test che falliscono** (database in memoria + provider reali, come `stop_form_screen_test.dart`):
  - nuova voce con titolo "Passaporto", categoria Documenti scelta dal menu a tendina, nessuna scadenza → salvata, il modulo si chiude;
  - `categoryId` passato → la tendina mostra quella categoria;
  - scadenza scelta e poi tolta ("Nessuna scadenza") → `dueDate` null;
  - modifica: campi precompilati; cambio categoria → salvata nella nuova; "Elimina" → la voce sparisce;
  - titolo vuoto → errore del validatore, niente salvataggio; titolo di 201 caratteri → errore;
  - errore del repository al salvataggio (repository finto che lancia) → `showSaveError` visibile, il modulo resta aperto.
- [ ] **Step 2:** esegui → FAIL.
- [ ] **Step 3:** implementa il modulo (modello: `item_form_screen.dart` per scelta della data, salvataggio e try/catch) e le rotte.
- [ ] **Step 4:** `flutter test` → PASS; `dart format .`; `flutter analyze` pulito.
- [ ] **Step 5: Commit** — "Checklist: modulo per aggiungere e modificare le voci".

---

### Task 4: Pagina Checklist (elenco, spunta, categorie)

**Files:**
- Modify: `lib/features/checklist/ui/checklist_screen.dart` (sostituisce il segnaposto)
- Create: `lib/features/checklist/ui/category_name_dialog.dart`
- Create: `lib/features/checklist/ui/reorder_categories_screen.dart`
- Modify: `lib/app/router.dart` (rotta `checklist/categories`)
- Modify: `lib/l10n/app_it.arb` (+ generati)
- Create: `test/features/checklist/checklist_screen_test.dart`
- Modify: `docs/design/linee-guida.md` solo se elenca le schermate o i loro pulsanti

**Interfaces:**
- Consumes: `checklistViewProvider`, `isOverdue`, repository (Task 2); rotte del modulo (Task 3).
- Produces: `Future<String?> showCategoryNameDialog(BuildContext context, {String? initialName})` (null = annullato); `ReorderCategoriesScreen({required String tripId})` sulla rotta `/trips/:tripId/checklist/categories`.
- Testi ARB (esatti): `checklistProgress` "{done}/{total}" (placeholders int), `checklistNewCategory` "Nuova categoria", `checklistReorderCategories` "Ordina categorie", `checklistAddItemHere` "Aggiungi voce qui", `checklistRenameCategory` "Rinomina", `checklistDeleteCategory` "Cancella", `checklistCategoryName` "Nome della categoria", `checklistCategoryEmpty` "Nessuna voce", `checklistNoCategories` "Nessuna categoria. Creane una per iniziare.", `checklistDeleteCategoryConfirm` "{count, plural, =1{Cancellare «{name}» e la sua voce?} other{Cancellare «{name}» e le sue {count} voci?}}", `checklistDueDate` "entro {date}", `cancel`/`save` se non esistono già (riusa quelle esistenti).

Comportamento (dalla spec, sezione "La pagina Checklist"):
- AppBar: titolo, totale `checklistProgress`, menu ⋮ con Nuova categoria e Ordina categorie.
- Per ogni sezione: intestazione con nome, `checklistProgress` della sezione e menu ⋮ (Aggiungi voce qui → modulo con `category=<id>`; Rinomina → dialogo; Cancella → conferma solo se ha voci, poi `deleteCategory`). Sezione vuota: `checklistCategoryEmpty`.
- Voce: casella (tocco → `setDone`), titolo (barrato e grigio se fatta; tocco → modulo in modifica), sotto il titolo `checklistDueDate` con la data breve (`DateFormat.MMMd` in italiano, come altrove nell'app) se c'è; se `isOverdue` (con `clockProvider`) la data è in `colorScheme.error` con `Icons.warning_amber`.
- FAB **+**: modulo nuova voce; se non ci sono categorie apre prima il dialogo "Nuova categoria" e, se confermato, crea la categoria e poi apre il modulo con quella.
- Nessuna categoria: `checklistNoCategories` con pulsante "Nuova categoria".
- Errore o caricamento: stessi componenti delle altre schede.
- `ReorderCategoriesScreen`: `ReorderableListView` delle categorie; salva con `reorderCategories` a ogni spostamento.

- [ ] **Step 1: Test che falliscono** (database in memoria, `clockProvider` fisso):
  - con le categorie pronte e due voci: si vedono le intestazioni nell'ordine, i conteggi "0/1" e il totale "0/2"; "Nessuna voce" nelle categorie vuote;
  - tocco sulla casella → la voce risulta fatta (barrata) e il totale diventa "1/2";
  - voce con scadenza ieri → icona di avviso presente; con scadenza oggi → assente;
  - ⋮ → Rinomina → nuovo nome visibile;
  - ⋮ → Cancella su categoria con 2 voci → dialogo con "Cancellare «Documenti» e le sue 2 voci?"; "Annulla" non cancella nulla; conferma → la categoria sparisce;
  - Cancella su categoria vuota → sparisce senza dialogo;
  - tutte le categorie cancellate → `checklistNoCategories`; il **+** apre il dialogo del nome categoria;
  - ⋮ in alto → Nuova categoria → compare in fondo;
  - "Aggiungi voce qui" apre il modulo con quella categoria selezionata;
  - `ReorderCategoriesScreen`: trascinamento della prima categoria in fondo → ordine salvato (verifica tramite repository).
- [ ] **Step 2:** esegui → FAIL.
- [ ] **Step 3:** implementa pagina, dialogo, riordino e rotta.
- [ ] **Step 4:** `flutter test` → PASS; `dart format .`; `flutter analyze` pulito.
- [ ] **Step 5: Commit** — "Checklist: pagina con categorie, spunta e scadenze".

---

## Dopo i task (controller con Davide)

Sul simulatore (metodo in `CLAUDE.md`): viaggio esistente con le sei categorie arrivate dalla migrazione; viaggio nuovo; aggiungere, spuntare, spostare e cancellare voci; scadenza passata in rosso; cancellare e riordinare categorie; tema scuro. Poi merge in `main` e push solo dopo l'ok di Davide.
