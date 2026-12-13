# Checklist con due categorie fisse — piano di implementazione

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Sostituire le categorie libere della checklist con due categorie fisse per viaggio ("Preparazione viaggio", "Durante il viaggio") e mostrare in Oggi, prima della partenza, tutte le voci di preparazione non spuntate.

**Architecture:** Si tiene la tabella `ChecklistCategories` e le si aggiunge `kind` (`preparation` | `during`); il nome mostrato viene dall'ARB. Una migrazione v6→v7 crea le due categorie per ogni viaggio, ci sposta le voci e cancella (morbido) le vecchie. La UI perde la gestione delle categorie; `buildTodayView` aggiunge la lista di preparazione.

**Tech Stack:** Flutter, Riverpod 3, Drift (`drift_dev make-migrations`, schema in `drift_schemas/`, test in `test/drift/`), go_router.

**Spec:** `docs/superpowers/specs/2026-12-13-checklist-fasi-design.md`

## Global Constraints

- Regole dati di CLAUDE.md: UUID, date UTC, `updatedAt` aggiornato a ogni modifica, cancellazione morbida (`deletedAt`), mai cancellazioni vere.
- Migrazioni: `addColumn` solo per i database che hanno già la tabella (stesso schema di guardia di v4 e v6: `from >= 3 && from < 7` per la colonna); un database creato da zero ha già tutto. Dopo `drift_dev make-migrations` cancellare il file generato `app_database.steps.dart` se il progetto non lo usa (come per v6).
- Ordine fisso: "Preparazione viaggio" `position` 0, "Durante il viaggio" `position` 1.
- Testi solo in `lib/l10n/app_it.arb` ("Preparazione viaggio", "Durante il viaggio"); commenti e commit in italiano; commit che finiscono con `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.
- Nessun pacchetto nuovo. `dart format .`, `flutter analyze` pulito e `flutter test` verde prima di ogni commit.

## Review Focus

1. **Viaggio esistente con voci collegate a documenti e voci cancellate:** dopo la migrazione i documenti restano collegati (stesso ID), le voci cancellate non ricompaiono. Test in Task 1.
2. **Viaggio senza categorie (o con una sola fissa):** la Checklist le crea all'apertura, senza duplicati anche se aperta due volte di fila. Test in Task 1 e Task 2.
3. **Voce di preparazione in ritardo il giorno prima della partenza / il primo giorno:** il giorno prima compare con ⚠; il primo giorno sparisce. Test in Task 3.
4. **Voce spostata da Preparazione a Durante nel modulo:** cambia sezione in Checklist e in Oggi; `position` coerente (in fondo alla nuova categoria). Test in Task 2.
5. **Annulla dopo la spunta in Oggi nella sezione Preparazione:** la voce torna. Test in Task 3.

---

### Task 1: Dati — colonna `kind`, migrazione v7, repository

**Files:**
- Modify: `lib/features/checklist/data/checklist_tables.dart`, `lib/core/database/app_database.dart` (schemaVersion 7, migrazione), `lib/features/checklist/data/checklist_repository.dart`, `lib/features/trips/data/trip_repository.dart`
- Create: `drift_schemas/default/drift_schema_v7.json` (generato), test generati in `test/drift/default/generated/`
- Test: `test/drift/default/migration_test.dart` (v6→v7 con dati), `test/features/checklist/checklist_repository_test.dart`, `test/features/trips/trip_repository_test.dart`

**Interfaces:**
- Produces:
  - `enum ChecklistCategoryKind { preparation, during }`; `ChecklistCategories.kind` = `textEnum<ChecklistCategoryKind>()` (con default `preparation` per la colonna aggiunta, così `addColumn` funziona sui dati esistenti; la migrazione poi imposta i valori giusti).
  - `Future<void> ChecklistRepository.ensureFixedCategories(String tripId)` — crea in una transazione le categorie fisse che mancano (non cancellate) con `name` = nome dell'enum, `position` 0/1, `sortMode` `due`; idempotente.
  - `TripRepository.createTrip(...)` senza il parametro `defaultCategoryNames`; dentro la transazione crea le due categorie fisse.
  - `ChecklistRepository.watchCategories(tripId)` restituisce le categorie non cancellate ordinate per `position` (invariato).

- [ ] **Step 1: Test che falliscono.**
  - Migrazione v6→v7: database v6 con il viaggio A (categorie "Da prenotare" pos 0 con voci x0,x1; "Vestiti" pos 1 con voce y0 fatta e voce y1 cancellata; documento collegato a x1 via `checklistItemId`) e il viaggio B (nessuna categoria). Dopo: A ha due categorie non cancellate (`preparation` pos 0, `during` pos 1); x0,x1,y0 in preparazione con `position` 0,1,2; y1 resta cancellata nella vecchia categoria; le vecchie categorie hanno `deletedAt`; il documento punta ancora a x1. B ha le due categorie fisse.
  - `ensureFixedCategories` chiamata due volte → sempre due categorie; con solo `during` presente crea `preparation` a `position` 0.
  - `createTrip` → due categorie fisse, in ordine.
- [ ] **Step 2:** esegui i test → FAIL.
- [ ] **Step 3:** colonna, `schemaVersion` 7, `dart run build_runner build`, `dart run drift_dev make-migrations` (schema v7 e test generati), migrazione dentro `onUpgrade` per `from < 7` sui database che avevano già le categorie (`from >= 3`), repository.
- [ ] **Step 4:** test verdi; i vecchi metodi `createCategory`/`renameCategory`/`deleteCategory`/`reorderCategories` restano per ora (li toglie il Task 2 insieme alla UI). Aggiorna la chiamata a `createTrip` in `trip_form_screen.dart` (niente più nomi predefiniti) e i test che la usano.
- [ ] **Step 5:** `dart format .`, `flutter analyze`, `flutter test`; aggiorna la riga `ChecklistCategory` in CLAUDE.md (`kind` `preparation` | `during`, due per viaggio, fisse); commit "Checklist: due categorie fisse nei dati (schema v7)".

### Task 2: Checklist — solo le due categorie fisse

**Files:**
- Modify: `lib/features/checklist/ui/checklist_screen.dart`, `lib/features/checklist/ui/checklist_section_view.dart`, `lib/features/checklist/ui/checklist_item_form_screen.dart`, `lib/features/checklist/ui/quick_add_row.dart` (se usa la creazione di categorie), `lib/app/router.dart`, `lib/l10n/app_it.arb`, `lib/features/checklist/data/checklist_repository.dart`, `docs/design/linee-guida.md`
- Delete: `lib/features/checklist/ui/reorder_categories_screen.dart`, `lib/features/checklist/ui/default_categories.dart` e i loro test
- Test: test della Checklist esistenti aggiornati, più `test/features/checklist/checklist_fixed_categories_test.dart`

**Interfaces:**
- Consumes: Task 1 (`ChecklistCategoryKind`, `kind`, `ensureFixedCategories`).
- Produces: `String checklistCategoryLabel(AppLocalizations l10n, ChecklistCategory category)` (nome dall'ARB in base a `kind`), usato da Checklist, modulo e Oggi.

- [ ] **Step 1: Test che falliscono:** la Checklist di un viaggio mostra le intestazioni "Preparazione viaggio" e "Durante il viaggio" anche vuote, ciascuna con l'aggiunta veloce; non esistono "Nuova categoria", "Rinomina", "Elimina categoria", "Riordina categorie"; aprendo la Checklist di un viaggio senza categorie le due compaiono una sola volta (Review Focus 2); nel modulo la categoria si sceglie fra le due e spostare una voce da Preparazione a Durante la mette in fondo alla nuova categoria (Review Focus 4); "Per scadenza"/"Manuale", pieghe e "Completate" funzionano per entrambe.
- [ ] **Step 2:** esegui → FAIL.
- [ ] **Step 3:** la Checklist chiama `ensureFixedCategories` all'apertura (una volta per viaggio, senza scritture ripetute a ogni build); intestazioni con `checklistCategoryLabel`; via i menu e la rotta delle categorie; modulo con la scelta fra le due; togli dal repository i metodi di gestione delle categorie non più usati e dall'ARB i testi che non servono più (6 nomi predefiniti, nuova/rinomina/elimina/riordina categoria).
- [ ] **Step 4:** aggiorna le linee guida (sezione Checklist: due categorie fisse, niente gestione); test verdi.
- [ ] **Step 5:** `dart format .`, `flutter analyze`, `flutter test`; commit "Checklist: solo Preparazione viaggio e Durante il viaggio".

### Task 3: Oggi — sezione "Preparazione viaggio"

**Files:**
- Modify: `lib/features/today/data/today_view.dart`, `lib/features/today/ui/today_sections.dart`, `lib/features/today/ui/today_screen.dart`, `lib/l10n/app_it.arb`, `docs/design/linee-guida.md`
- Test: `test/features/today/today_view_test.dart`, `test/features/today/today_screen_test.dart`

**Interfaces:**
- Consumes: Task 1 (`kind`), Task 2 (`checklistCategoryLabel`).
- Produces: `TodayView.preparation` (`List<ChecklistItem>`): solo in fase `before`, tutte le voci non spuntate delle categorie `preparation`, ordinate: in ritardo (scadenza più vecchia prima), poi con scadenza crescente, poi senza data nell'ordine della Checklist. `TodayView.todos` contiene ora solo voci delle categorie `during` (non spuntate, scadenza ≤ oggi), in ogni fase. `isEmpty` considera anche `preparation`.

- [ ] **Step 1: Test che falliscono** in `today_view_test.dart`: prima della partenza, voci di preparazione con e senza data compaiono in `preparation` nell'ordine detto, quelle fatte no; il primo giorno di viaggio `preparation` è vuota anche con voci non spuntate (Review Focus 3); il giorno prima una voce in ritardo c'è; `todos` non contiene mai voci di preparazione; voce di Durante in ritardo prima della partenza → in `todos`.
- [ ] **Step 2:** widget in `today_screen_test.dart`: prima della partenza la sezione "Preparazione viaggio" (titolo dall'ARB, stessa riga di Da fare oggi con ⚠, graffetta, cerchio); spunta → sparisce e la barra ha Allega e Annulla; Annulla → torna (Review Focus 5); durante il viaggio la sezione non c'è.
- [ ] **Step 3:** esegui → FAIL; implementa riusando il widget delle righe di "Da fare oggi" (nessuna copia della riga).
- [ ] **Step 4:** aggiorna le linee guida (sezione Oggi); test verdi.
- [ ] **Step 5:** `dart format .`, `flutter analyze`, `flutter test`; commit "Oggi: sezione Preparazione viaggio fino alla partenza".
