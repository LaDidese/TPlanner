# Documenti nella Checklist — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Collegare i documenti alle voci della Checklist: "Allega" nella barra dopo la spunta, graffetta sulla riga, sezione Documenti nel modulo della voce.

**Architecture:** Una colonna `checklistItemId` nei documenti (schema 6). Il repository dei documenti ottiene il collegamento alla checklist; la parte UI riusa il foglio "Da File / Da Foto", il modulo e il visualizzatore dei documenti, con rotte proprie sotto la scheda Checklist. La sezione Documenti dell'itinerario (`ItemDocumentsSection`) diventa generica o ha una gemella per la checklist.

**Tech Stack:** Flutter 3.50, Dart 3, Riverpod 3, Drift (`make-migrations`), go_router, ARB l10n. Nessun pacchetto nuovo.

**Spec:** `docs/superpowers/specs/2026-12-13-checklist-documenti-design.md` (si appoggia a `2026-12-12-documenti-design.md` e `2026-12-11-checklist-design.md`).

## Global Constraints

- Nessun pacchetto nuovo. Ramo `documenti`.
- ID UUID v4, date UTC, `updatedAt` a ogni modifica, cancellazione morbida.
- Migrazione 5 → 6 che aggiunge solo `documents.checklist_item_id` (nullable); cancella `lib/core/database/app_database.steps.dart` se generato.
- Il percorso del file scelto passa tra le schermate solo con go_router `extra`, mai nell'URL; gli ID delle voci possono andare in query.
- Testi solo in `lib/l10n/app_it.arb`; commenti e commit in italiano; colori solo dal tema; errori con `showSaveError`.
- Prima di chiudere un task: `dart format .`, `flutter analyze` pulito, `flutter test` tutto verde.
- Commit che finiscono con `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.

## Review Focus

1. Swipe di una voce con documento → Annulla: la voce torna **con** la graffetta (il collegamento non è mai stato tolto).
2. Voce cancellata (o categoria cancellata): il suo documento in Altro → Documenti appare senza "Checklist · …" e il visualizzatore funziona.
3. Spunte veloci di seguito: ogni barra nuova sostituisce la precedente; "Allega" collega alla voce della **propria** barra.
4. La graffetta non ruba lo swipe, il trascinamento né il tocco sul cerchio; c'è anche sulle voci nel gruppo "Completate".
5. Documento aperto dalla Checklist: indietro torna alla Checklist (non cambia scheda); eliminarlo dal visualizzatore chiude la pagina e toglie la graffetta.

---

### Task 1: Dati — colonna, migrazione, repository e provider

**Files:**
- Modify: `lib/features/documents/data/documents_table.dart`, `document_repository.dart`, `document_providers.dart`, `lib/core/database/app_database.dart`, `CLAUDE.md` (modello `Document`)
- Generati: `drift_schemas/default/drift_schema_v6.json`, `test/drift/default/generated/schema_v6.dart`, `schema.dart`
- Test: `test/features/documents/document_repository_test.dart`, `test/drift/default/migration_test.dart`

**Interfaces:**
- Produces:
  - `Documents.checklistItemId` (text, nullable).
  - `createDocument({..., String? checklistItemId})`.
  - `Future<void> linkToChecklistItem(String id, String? checklistItemId)` (aggiorna `updatedAt`).
  - `Stream<List<Document>> watchChecklistItemDocuments(String checklistItemId)` + `checklistItemDocumentsProvider(checklistItemId)`.
  - `tripChecklistDocumentsProvider(tripId)`: `Map<String, List<Document>>` checklistItemId → documenti (derivato da `documentsProvider`, come `tripItemDocumentsProvider`).
  - `updateDocument` **non** tocca `checklistItemId`.
  - La cancellazione di voci/categorie della checklist **non** tocca i documenti (nessuna modifica a `ChecklistRepository`).

- [ ] **Step 1: Test che falliscono:** create con `checklistItemId` → salvato; `linkToChecklistItem` collega/scollega e aggiorna `updatedAt`; `watchChecklistItemDocuments` esclude i documenti cancellati; `updateDocument` lascia invariato `checklistItemId`; cancellare la voce di checklist (`deleteItem`) e poi `restoreItem` → il documento ha ancora `checklistItemId` (Review Focus 1); migrazione 5 → 6 con dati intatti e colonna null.
- [ ] **Step 2:** colonna, `schemaVersion` 6, `make-migrations`, `build_runner`. FAIL sulle asserzioni. **Step 3:** implementa. **Step 4:** PASS; format; analyze.
- [ ] **Step 5: Commit** — "Documenti: collegamento alle voci della checklist (dati)".

---

### Task 2: Checklist — "Allega" dopo la spunta, graffetta, sezione Documenti

**Files:**
- Modify: `lib/features/checklist/ui/checklist_screen.dart` (barra), `checklist_item_row.dart` (graffetta), `checklist_section_view.dart` se serve, `checklist_item_form_screen.dart` (sezione Documenti per voci salvate), `lib/app/router.dart` (rotte documenti sotto `checklist`), `lib/features/documents/ui/item_documents_section.dart` (renderla generica o aggiungerne una per la checklist), `document_form_screen.dart` (parametro `initialChecklistItemId`, salvato in `createDocument`), `lib/l10n/app_it.arb`, `docs/design/linee-guida.md`
- Test: `test/features/checklist/checklist_documents_test.dart` (nuovo), test esistenti della checklist da aggiornare se cambia la barra

**Interfaces:**
- Consumes: Task 1; `showAddDocumentSheet` (→ `PickedDocument?`), rotte e `DocumentViewerScreen(documentsPath:)` come per l'itinerario (`_documentRoutes(tab, prefix:)` nel router).
- Produces:
  - Rotte `/trips/:tripId/checklist/documents/{new,:documentId,:documentId/edit}` sul navigatore principale; `new` accetta `?checklistItem=<id>` (oltre a `item`) e il file in `extra`.
  - Barra dopo la **spunta**: "«titolo» completata" con **Allega** e **Annulla** (contenuto proprio della SnackBar o equivalente accessibile), circa 4 s; Annulla = `reopenItem` come oggi; Allega = foglio Da File / Da Foto → modulo documento con la voce collegata. Togliere la spunta: barra come oggi senza Allega.
  - Graffetta sulla riga (attiva e completata) se `tripChecklistDocumentsProvider` ha documenti per quella voce: uno → visualizzatore; più → foglio di scelta (riusa quello dell'itinerario).
  - Modulo voce salvata: sezione "Documenti" (elenco, tocco → visualizzatore, Scollega → `linkToChecklistItem(id, null)`, "Allega documento" → Da File / Da Foto / Già nel viaggio → `linkToChecklistItem`). Voce nuova: nessuna sezione.

- [ ] **Step 1: Test che falliscono:** spunta → barra con "Allega" e "Annulla"; Allega → (picker finto) modulo → Salva → documento con `checklistItemId` e graffetta sulla riga; due spunte di fila → "Allega" della seconda collega alla seconda voce (Review Focus 3); togliere la spunta → niente Allega; graffetta con un documento apre il visualizzatore, indietro torna alla Checklist (Review Focus 5); graffetta su una voce nel gruppo Completate; swipe a sinistra della voce con documento → Annulla → graffetta di nuovo (Review Focus 1); swipe e trascinamento ancora funzionanti su una riga con graffetta (Review Focus 4); modulo voce salvata: Già nel viaggio collega, Scollega toglie; modulo voce nuova senza sezione; eliminare il documento dal visualizzatore → pagina chiusa e graffetta sparita (Review Focus 5).
- [ ] **Step 2:** FAIL. **Step 3:** implementa. **Step 4:** PASS; format; analyze.
- [ ] **Step 5: Commit** — "Checklist: allegare documenti alle voci".

---

### Task 3: Documenti — collegamento alla checklist nel modulo e nell'elenco

**Files:**
- Modify: `lib/features/documents/ui/document_form_screen.dart`, `documents_screen.dart`, `lib/l10n/app_it.arb`
- Test: `test/features/documents/document_form_screen_test.dart`, `documents_screen_test.dart`

**Interfaces:**
- Consumes: Task 1; i provider della checklist (`checklistItemsProvider` o simile) per titolo e stato della voce.
- Comportamento:
  - Modulo (modifica): se il documento ha una voce di checklist **non cancellata**, una riga "Checklist · titolo" con un'azione per toglierla (`linkToChecklistItem(id, null)`); voce cancellata o assente → niente riga.
  - Elenco Altro → Documenti: sottotitolo = voce dell'itinerario se c'è; altrimenti "Checklist · titolo" se la voce di checklist esiste e non è cancellata; altrimenti niente (Review Focus 2). L'ordine dell'elenco non cambia (i collegati solo alla checklist stanno con i non collegati, per titolo).

- [ ] **Step 1: Test che falliscono:** documento collegato solo alla checklist → "Checklist · Biglietti aerei" in elenco; collegato a entrambi → sottotitolo dell'itinerario; voce di checklist cancellata → nessun sottotitolo; modulo con la riga "Checklist · …" e il suo togli → `checklistItemId` null.
- [ ] **Step 2:** FAIL. **Step 3:** implementa. **Step 4:** PASS; format; analyze.
- [ ] **Step 5: Commit** — "Documenti: collegamento alla checklist nel modulo e nell'elenco".

---

## Dopo i task (controller con Davide)

Sul simulatore: migrazione 5 → 6; spunta "Biglietti aerei" → Allega → PDF da File → graffetta; apertura e ritorno alla Checklist; voce nel gruppo Completate; swipe + Annulla; Altro → Documenti con "Checklist · …". Poi merge del ramo `documenti` in `main` e push solo dopo l'ok di Davide.
