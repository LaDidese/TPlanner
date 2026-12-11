# Checklist — meccaniche delle app ToDo — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Portare nella Checklist (già costruita sul ramo `checklist`) le meccaniche delle app ToDo: aggiunta veloce in linea, cerchio con animazione e Annulla, completate raccolte, swipe, categorie richiudibili, date rapide, ordine per scadenza o manuale con trascinamento.

**Architecture:** Si estende quello che c'è: due colonne nuove (migrazione 3 → 4), metodi nuovi nel `ChecklistRepository`, la vista pura `buildChecklistView` divide ogni sezione in voci attive e completate e ordina le attive secondo il modo della categoria. La pagina `checklist_screen.dart` (443 righe) viene divisa in widget più piccoli in file propri man mano che cresce.

**Tech Stack:** Flutter 3.50, Dart 3, Riverpod 3, Drift (`drift_dev make-migrations`), go_router, ARB l10n. `HapticFeedback` da `flutter/services.dart` (nessun pacchetto).

**Spec:** `docs/superpowers/specs/2026-12-11-checklist-design.md`, sezione finale "Aggiornamento dell'11 dicembre 2026 — meccaniche delle app ToDo" (prevale sulle regole precedenti dove sono in contrasto).

## Global Constraints

- Nessun pacchetto nuovo.
- ID UUID v4, date UTC, cancellazione morbida con `deletedAt`, `updatedAt` aggiornato a ogni modifica.
- Testi solo in `lib/l10n/app_it.arb`, poi `flutter gen-l10n`; commenti e messaggi di commit in italiano.
- Validazione titoli con `textValidator(context, max: 200)` (o lo stesso controllo `checkText` per il campo in linea); errori di salvataggio con `showSaveError`.
- Colori solo dal tema (`colorScheme`), niente colori scritti a mano; il rosso dello swipe è `colorScheme.error`.
- Nessuna migrazione modifica la versione 3 esistente: si aggiunge la 4 (il simulatore di Davide è già alla 3). Le migrazioni leggono i dati con `customSelect`/`customStatement`, non con le classi dello schema corrente (stessa scelta della 2 → 3).
- Dopo `make-migrations` cancella `lib/core/database/app_database.steps.dart` se viene generato (il progetto non lo usa).
- Prima di chiudere un task: `dart format .`, `flutter analyze` pulito, `flutter test` tutto verde.
- Commit che finiscono con `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.

## Review Focus

1. Annulla dopo uno swipe di eliminazione rimette la voce nella stessa categoria e nella stessa posizione (in modalità manuale).
2. Aggiunta veloce: Invio con testo che supera il limite (o solo spazi) non salva e mostra l'errore senza chiudere il campo; la tastiera resta aperta dopo un salvataggio riuscito.
3. Passare una categoria da "Per scadenza" a "Manuale" non cambia l'ordine visibile; tornare a "Per scadenza" riordina per scadenza.
4. Trascinare una voce in una categoria chiusa o vuota: non si perde (finisce in quella categoria, in fondo se manuale).
5. Spuntare l'ultima voce attiva di una categoria: la categoria mostra solo "+ Aggiungi voce" e "Completate (N)", i conteggi sono giusti.

---

### Task 1: Dati — modo di ordinare, posizione, spostamento, ripristino

**Files:**
- Modify: `lib/features/checklist/data/checklist_tables.dart`, `lib/core/database/app_database.dart` (schemaVersion 4, migrazione)
- Modify: `lib/features/checklist/data/checklist_repository.dart`, `checklist_view.dart`, `checklist_providers.dart` se serve
- Generati: `drift_schemas/default/drift_schema_v4.json`, `test/drift/default/generated/schema_v4.dart`, `schema.dart`
- Test: `test/drift/default/migration_test.dart`, `test/features/checklist/checklist_repository_test.dart`, `checklist_view_test.dart`

**Interfaces:**
- Produces:
  - `enum ChecklistSortMode { due, manual }` (in `checklist_tables.dart`), salvato come testo `'due'`/`'manual'` nella colonna `ChecklistCategories.sortMode` (default `'due'`), con un getter `ChecklistSortMode get sortModeValue` o un `TypeConverter` (a scelta, una sola via).
  - `ChecklistItems.position` (int, default 0).
  - Repository:
    - `createItem(...)` assegna `position` = massimo della categoria + 1.
    - `Future<void> setSortMode(String categoryId, ChecklistSortMode mode)` — passando a `manual` riscrive le `position` delle voci **attive** nell'ordine che `buildChecklistView` mostrava (per scadenza), così l'ordine visibile non cambia; tutto in transazione.
    - `Future<void> moveItem(String itemId, {required String toCategoryId, required int toIndex})` — `toIndex` è l'indice tra le voci **attive** della categoria di destinazione come si vedono; se la destinazione è manuale riscrive le posizioni di quella categoria inserendo la voce a `toIndex`; se è per scadenza aggiorna solo `categoryId` e mette `position` in fondo. Aggiorna `updatedAt` delle righe toccate; in transazione.
    - `Future<void> restoreItem(String id)` — `deletedAt` = null, `updatedAt` = adesso.
    - `updateItem` con un cambio di categoria mette la voce in fondo alla nuova (`position` = max + 1).
  - Vista: `ChecklistSection` ottiene `List<ChecklistItem> active` e `List<ChecklistItem> completed` (al posto di/oltre a `items`; conteggi invariati: `doneCount` = completed, totale = active + completed). Ordine di `active`: `due` → regola di prima (scadenza crescente, poi senza scadenza, a parità `createdAt`, poi `id`); `manual` → `position`, a parità `createdAt`, poi `id`. `completed`: per `completedAt` decrescente (l'ultima spuntata in alto), a parità `createdAt`.

- [ ] **Step 1: Test che falliscono.**
  - Migrazione 3 → 4 (`testWithDataIntegrity`): una categoria con tre voci create in ordine B, A, C (createdAt crescente) → dopo la migrazione `sort_mode = 'due'` e `position` 0, 1, 2 nell'ordine di creazione; i dati di prima intatti.
  - `setSortMode(manual)` su una categoria con voci (una con scadenza vicina, una lontana, una senza) → le `position` riproducono l'ordine per scadenza; `setSortMode(due)` poi rimette l'ordine per scadenza indipendentemente dalle posizioni.
  - `moveItem` dentro una categoria manuale da indice 0 a 2 → ordine atteso; verso un'altra categoria manuale a `toIndex` 1 → inserita lì; verso una categoria per scadenza → compare nel posto della sua scadenza; verso una categoria vuota → unica voce.
  - `restoreItem` dopo `deleteItem` → la voce torna negli stream con la stessa categoria e `position`.
  - `createItem` in una categoria manuale → in fondo.
  - Vista: `active`/`completed` separate; ordine manuale per `position`; completate per `completedAt` decrescente.
- [ ] **Step 2:** colonne nuove, `schemaVersion` 4, `dart run drift_dev make-migrations`, `dart run build_runner build --delete-conflicting-outputs`. Test → FAIL sulle asserzioni.
- [ ] **Step 3:** migrazione `if (from < 4)`: `m.addColumn` per le due colonne; le `position` con un `customStatement` (o lettura `customSelect` + update) per categoria in ordine di `created_at`.
- [ ] **Step 4:** metodi del repository e vista. Aggiorna i punti dell'interfaccia che usavano `section.items` perché compilino e mostrino lo stesso di prima (attive poi completate) — il nuovo aspetto arriva nel Task 2.
- [ ] **Step 5:** `flutter test` → PASS; `dart format .`; `flutter analyze` pulito.
- [ ] **Step 6: Commit** — "Checklist: ordine per scadenza o manuale, spostamento e ripristino delle voci".

---

### Task 2: Righe stile ToDo — cerchio, Annulla, swipe, completate e categorie richiudibili

**Files:**
- Modify: `lib/features/checklist/ui/checklist_screen.dart`
- Create: `lib/features/checklist/ui/checklist_item_row.dart` (riga della voce: cerchio, titolo, scadenza, swipe)
- Create: `lib/features/checklist/ui/checklist_section_view.dart` (intestazione richiudibile, voci attive, gruppo Completate)
- Modify: `lib/l10n/app_it.arb` (+ generati)
- Test: `test/features/checklist/checklist_screen_test.dart` (aggiorna i test esistenti dove il comportamento cambia: niente più conferma per eliminare una voce)

**Interfaces:**
- Consumes: Task 1 (`active`, `completed`, `restoreItem`, `setDone`, `deleteItem`, `isOverdue` con `clockProvider`).
- Produces: `ChecklistItemRow({required ChecklistItem item, required bool overdue, ...})`; `ChecklistSectionView(...)`. Lo stato aperto/chiuso di categorie e "Completate" vive nello stato della pagina (o in un `Notifier` in memoria), non nel database.
- Testi ARB (esatti): `checklistCompletedGroup` "{count, plural, =1{Completata (1)} other{Completate ({count})}}", `checklistItemCompletedSnack` "«{title}» completata", `checklistItemDeletedSnack` "«{title}» eliminata", `checklistUndo` "Annulla" (riusa una chiave esistente con lo stesso testo se c'è), `checklistCollapse` "Chiudi la categoria", `checklistExpand` "Apri la categoria".

Comportamento (spec, punti 2–5):
- Cerchio (`Icons.radio_button_unchecked` / `Icons.check_circle`, colore `primary`) con animazione breve (es. `AnimatedSwitcher` o scala, ~200 ms) e `HapticFeedback.lightImpact()`; etichetta semantica = titolo della voce, stato selezionato.
- Dopo spunta: SnackBar `checklistItemCompletedSnack` con azione Annulla (→ `setDone(false)`), durata 4 s; una nuova SnackBar sostituisce la precedente (`hideCurrentSnackBar`).
- Swipe (`Dismissible`, chiave = id): verso sinistra elimina (sfondo `colorScheme.error`, icona cestino) + SnackBar `checklistItemDeletedSnack` con Annulla (→ `restoreItem`); verso destra completa/toglie la spunta (sfondo `primary`, icona spunta) senza far sparire la riga se resta nella stessa lista. Nessuna conferma per le voci.
- "Completate (N)" in fondo alla categoria, chiuso all'inizio, si apre/chiude al tocco; non compare se N = 0. Le voci completate sono barrate e grigie (`onSurfaceVariant`).
- Tocco sul titolo della categoria (con freccia ▾/▸ e semantica `checklistCollapse`/`checklistExpand`) la chiude/apre; i conteggi restano visibili da chiusa.

- [ ] **Step 1: Test che falliscono:** tocco sul cerchio → voce nel gruppo Completate (chiuso: la voce non si vede, "Completata (1)" sì) e SnackBar; Annulla → voce di nuovo attiva; swipe a sinistra → voce sparita, SnackBar, Annulla → voce tornata; swipe a destra → completata; apertura del gruppo Completate mostra la voce barrata; tocco sul titolo della categoria → voci nascoste, conteggio visibile, secondo tocco → visibili; spuntare l'ultima voce attiva → resta "Completata (1)" e il conteggio "1/1" (Review Focus 5); etichetta semantica del cerchio = titolo.
- [ ] **Step 2:** esegui → FAIL. **Step 3:** implementa. **Step 4:** `flutter test` → PASS; `dart format .`; `flutter analyze` pulito.
- [ ] **Step 5: Commit** — "Checklist: cerchio con Annulla, swipe, completate raccolte e categorie richiudibili".

---

### Task 3: Aggiunta veloce in linea

**Files:**
- Create: `lib/features/checklist/ui/quick_add_row.dart`
- Modify: `lib/features/checklist/ui/checklist_section_view.dart`, `lib/l10n/app_it.arb` (+ generati)
- Test: `test/features/checklist/quick_add_row_test.dart` (o nel test della pagina)

**Interfaces:**
- Consumes: `ChecklistRepository.createItem` (Task 1 mette la posizione in fondo).
- Produces: `QuickAddRow({required String tripId, required String categoryId})`.
- Testi ARB (esatti): `checklistQuickAdd` "Aggiungi voce", `checklistQuickAddHint` "Nuova voce, poi Invio".

Comportamento (spec, punto 1): riga "+ Aggiungi voce" in fondo alle voci attive di ogni categoria aperta. Tocco → `TextField` con focus e `textInputAction: TextInputAction.done`; all'invio con testo valido salva (`trim()`), svuota il campo e **mantiene il focus** (tastiera aperta); testo vuoto o solo spazi → chiude il campo senza salvare; testo non valido (oltre 200 unità UTF-16, controllo di `checkText`) → messaggio d'errore sotto il campo, niente salvataggio, campo aperto; perdita del focus → chiude il campo (se c'è testo valido lo salva prima). Errore del repository → `showSaveError`, testo lasciato nel campo.

- [ ] **Step 1: Test che falliscono:** tre voci aggiunte di seguito con Invio (focus rimasto: `tester.testTextInput` / `FocusNode.hasFocus`), compaiono in fondo nell'ordine; Invio a vuoto chiude il campo; 201 caratteri → errore visibile, nessuna voce nuova, campo aperto (Review Focus 2); solo spazi → nessuna voce.
- [ ] **Step 2:** FAIL. **Step 3:** implementa. **Step 4:** PASS; format; analyze.
- [ ] **Step 5: Commit** — "Checklist: aggiunta veloce in linea".

---

### Task 4: Date rapide nel modulo

**Files:**
- Modify: `lib/features/checklist/ui/checklist_item_form_screen.dart`, `lib/l10n/app_it.arb` (+ generati)
- Test: `test/features/checklist/checklist_item_form_screen_test.dart`

**Interfaces:**
- Consumes: `clockProvider`, `calendarDateUtc`.
- Produces: nessuna interfaccia nuova per altri task.
- Testi ARB (esatti): `checklistDueToday` "Oggi", `checklistDueTomorrow` "Domani", `checklistDueNextWeek` "Tra una settimana", `checklistDuePick` "Scegli…", `checklistDueNone` "Nessuna" (riusa chiavi esistenti con lo stesso testo se ci sono).

Comportamento (spec, punto 6): sotto il campo Scadenza una fila di `ChoiceChip` (o `FilterChip`) con le cinque scelte; la scelta corrispondente alla scadenza attuale è selezionata ("Scegli…" quando la data non è oggi/domani/+7); "Scegli…" apre il calendario esistente; "Nessuna" toglie la scadenza (sostituisce il pulsante "Togli la scadenza" se c'è). Date calcolate dalla data locale di `clockProvider` con `calendarDateUtc` (+1 e +7 giorni di calendario).

- [ ] **Step 1: Test che falliscono** (clock fisso 2027-01-10 09:00 locale): "Domani" → salvata `DateTime.utc(2027, 1, 11)`; "Tra una settimana" → `DateTime.utc(2027, 1, 17)`; "Oggi" → `DateTime.utc(2027, 1, 10)`; "Nessuna" → null; voce esistente con scadenza 11 gennaio → chip "Domani" selezionato.
- [ ] **Step 2:** FAIL. **Step 3:** implementa. **Step 4:** PASS; format; analyze.
- [ ] **Step 5: Commit** — "Checklist: date rapide nel modulo".

---

### Task 5: Modo di ordinare e trascinamento delle voci

**Files:**
- Modify: `lib/features/checklist/ui/checklist_screen.dart`, `checklist_section_view.dart`, `checklist_item_row.dart`, `lib/l10n/app_it.arb` (+ generati)
- Test: `test/features/checklist/checklist_screen_test.dart` (o un file `checklist_drag_test.dart`)

**Interfaces:**
- Consumes: `setSortMode`, `moveItem` (Task 1); righe e sezioni (Task 2).
- Testi ARB (esatti): `checklistSortByDue` "Ordina per scadenza", `checklistSortManual` "Ordine manuale", `checklistSortModeDue` "per scadenza", `checklistSortModeManual` "manuale".

Comportamento (spec, punto 7):
- Menu ⋮ della categoria: due voci con spunta per il modo attuale (`checklistSortByDue` / `checklistSortManual`) → `setSortMode`. L'intestazione mostra "· per scadenza" / "· manuale" in piccolo.
- Trascinamento: pressione lunga su una voce attiva la solleva (`LongPressDraggable` + `DragTarget` per posizione e per categoria, oppure un'unica lista riordinabile delle righe di tutte le sezioni — scelta di chi implementa, purché i test passino). Al rilascio → `moveItem(itemId, toCategoryId, toIndex)`: in una categoria manuale `toIndex` = punto di rilascio; in una per scadenza la voce prende il suo posto automatico (la stessa categoria per scadenza non si riordina); rilascio sull'intestazione di una categoria (anche chiusa o vuota) → in fondo a quella categoria (Review Focus 4). Maniglia visiva `≡` solo nelle categorie manuali; nelle categorie per scadenza la pressione lunga serve solo a cambiare categoria.
- Le voci completate non si trascinano.
- Errore → `showSaveError`; l'interfaccia torna all'ordine del database (lo stream lo garantisce).

- [ ] **Step 1: Test che falliscono:** menu ⋮ → "Ordine manuale" → l'ordine visibile non cambia e compare "· manuale" (Review Focus 3); → "Ordina per scadenza" → ordine per scadenza; trascinamento della prima voce sotto la terza in una categoria manuale → ordine nuovo salvato (verifica nel repository); trascinamento in un'altra categoria manuale → inserita nel punto; trascinamento sull'intestazione di una categoria chiusa → la voce appartiene a quella categoria; in una categoria per scadenza trascinare dentro la stessa categoria non cambia l'ordine.
- [ ] **Step 2:** FAIL. **Step 3:** implementa. **Step 4:** PASS; format; analyze.
- [ ] **Step 5: Commit** — "Checklist: ordine manuale con trascinamento delle voci".

---

## Dopo i task (controller con Davide)

Sul simulatore: la migrazione 3 → 4 sul database esistente; aggiunta veloce con la tastiera; vibrazione e animazione della spunta; swipe nei due versi con Annulla; Completate; categorie chiuse; date rapide; passaggio a manuale e trascinamento (anche tra categorie); tema scuro. Poi merge in `main` e push solo dopo l'ok di Davide.
