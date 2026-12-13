# Documenti offline — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Documenti del viaggio (PDF e immagini) copiati nell'app e apribili offline, collegabili a una voce dell'itinerario, con scadenza e "Mostra QR".

**Architecture:** Nuova feature `lib/features/documents/` (data + ui). I file stanno in `<Documents dell'app>/documents/<id>.<ext>`, gestiti da un `DocumentFileStore`; il database tiene solo il nome relativo. I servizi di sistema (scelta file/foto, luminosità) passano da piccole interfacce con un provider Riverpod, così i test le sostituiscono. Il visualizzatore usa `InteractiveViewer` per le immagini e `pdfrx` per i PDF.

**Tech Stack:** Flutter 3.50, Dart 3, Riverpod 3, Drift (`make-migrations`), go_router, ARB l10n; pacchetti nuovi approvati: `path_provider`, `file_picker`, `image_picker`, `pdfrx`, `screen_brightness`.

**Spec:** `docs/superpowers/specs/2026-12-12-documenti-design.md` (compresa la sezione finale "Scelte di Claude").

## Global Constraints

- Pacchetti consentiti in più: solo `path_provider`, `file_picker`, `image_picker`, `pdfrx`, `screen_brightness` (ultima versione compatibile con iOS 15.5; se uno richiede un iOS minimo più alto, fermarsi e segnalarlo).
- ID UUID v4 (`newId`), date UTC (`nowUtc`), cancellazione morbida con `deletedAt`, `updatedAt` a ogni modifica (mixin `SyncColumns`); date di calendario a mezzanotte UTC (`calendarDateUtc`).
- Nel database **mai percorsi assoluti**: solo `fileName` relativo (`<id>.<ext>`).
- Formati: `pdf`, `png`, `jpg`, `jpeg`, `heic`, `webp` (estensione confrontata in minuscolo); immagini salvate senza ricompressione; limite 50 MB (52 428 800 byte).
- Titolo 1..200 (UTF-16), validato con `textValidator`/`checkText`; errori di salvataggio con `showSaveError`.
- Testi solo in `lib/l10n/app_it.arb` (+ `flutter gen-l10n`); commenti e commit in italiano; colori solo dal tema; scadenze in errore con colore `error` **e** icona.
- Migrazione 4 → 5 con solo `createTable`; nessuna tabella esistente cambia; cancella `lib/core/database/app_database.steps.dart` se generato.
- Prima di chiudere un task: `dart format .`, `flutter analyze` pulito, `flutter test` tutto verde.
- Commit che finiscono con `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.

## Review Focus

1. Copia fallita a metà (file sorgente sparito, errore di scrittura): niente file parziale e niente riga nel database.
2. File del documento sparito dal disco: il visualizzatore mostra "File non trovato" con Sostituisci/Elimina invece di un errore o di una pagina vuota.
3. "Sostituisci file" con estensione diversa (pdf → png): `kind` e `fileName` aggiornati insieme, vecchio file cancellato, il visualizzatore mostra il nuovo.
4. Luminosità: ripristinata uscendo dalla pagina (indietro), con l'app in background e quando il documento viene eliminato dal visualizzatore.
5. Cancellare una voce dell'itinerario con documenti collegati: i documenti restano, scollegati, e il pulsante biglietto sparisce senza errori.

---

### Task 1: Dati — tabella, file sul disco, repository, scadenza

**Files:**
- Create: `lib/features/documents/data/documents_table.dart`, `document_file_store.dart`, `document_repository.dart`, `document_providers.dart`, `document_expiry.dart`
- Modify: `lib/core/database/app_database.dart` (tabella, schemaVersion 5, migrazione), `lib/features/itinerary/data/itinerary_repository.dart` (`deleteItem`), `pubspec.yaml` (`path_provider`), `CLAUDE.md` (modello `Document`)
- Generati: `drift_schemas/default/drift_schema_v5.json`, `test/drift/default/generated/schema_v5.dart`, `schema.dart`
- Test: `test/features/documents/document_repository_test.dart`, `document_expiry_test.dart`, `document_file_store_test.dart`, `test/drift/default/migration_test.dart`, test di `deleteItem` in itinerario

**Interfaces:**
- Produces:
  - `enum DocumentKind { pdf, image }`, salvato come testo `'pdf'`/`'image'`; tabella `Documents`: tripId, title (1..200), kind, fileName, itemId?, expiresAt? + `SyncColumns`.
  - `const documentExtensions = {'pdf','png','jpg','jpeg','heic','webp'}`; `const maxDocumentBytes = 52428800`; `DocumentKind? documentKindForPath(String path)`.
  - `class DocumentFileStore { DocumentFileStore(Future<Directory> Function() baseDir); Future<String> import(String sourcePath, String id); Future<File> fileFor(String fileName); Future<void> delete(String fileName); }` — `import` controlla estensione e dimensione, copia in `documents/<id>.<ext>` (crea la cartella), su errore cancella il parziale e rilancia; `delete` non fallisce se il file manca. Eccezioni: `UnsupportedDocumentException`, `DocumentTooLargeException`.
  - `documentFileStoreProvider` (base = `getApplicationDocumentsDirectory()`), `documentRepositoryProvider`.
  - `DocumentRepository`: `Stream<List<Document>> watchDocuments(String tripId)`, `Stream<Document?> watchDocument(String id)`, `Stream<List<Document>> watchItemDocuments(String itemId)`, `Future<String> createDocument({required String tripId, required String sourcePath, required String title, String? itemId, DateTime? expiresAt})` (prima copia, poi riga), `Future<void> updateDocument(String id, {required String title, required String? itemId, required DateTime? expiresAt})`, `Future<void> replaceFile(String id, String sourcePath)` (nuovo file → riga con kind e fileName → cancella il vecchio se il nome è diverso), `Future<void> linkToItem(String id, String? itemId)`, `Future<void> deleteDocument(String id)` (`deletedAt` + file tolto).
  - Provider: `documentsProvider(tripId)`, `documentProvider(id)`, `itemDocumentsProvider(itemId)`.
  - `enum DocumentExpiry { expired, beforeTripEnd }`; `DocumentExpiry? documentExpiry({required DateTime? expiresAt, required DateTime tripEnd, required DateTime today})` — tutte date di calendario UTC; `expired` se `expiresAt < today`, altrimenti `beforeTripEnd` se `expiresAt < tripEnd`, altrimenti null.
  - `ItineraryRepository.deleteItem`: in una transazione, oltre alla voce, mette `itemId = null` e `updatedAt` sui documenti collegati.

- [ ] **Step 1: Test che falliscono:** store su cartella temporanea: import pdf → `<id>.pdf` con gli stessi byte; estensione `.PNG` → `<id>.png`; `.docx` → `UnsupportedDocumentException`, nessun file; file > 50 MB (file sparso creato con `setLength`) → `DocumentTooLargeException`; sorgente inesistente → eccezione, nessun file, nessuna riga (Review Focus 1). Repository: create/watch; update; `replaceFile` pdf → png (kind `image`, fileName `<id>.png`, `<id>.pdf` sparito — Review Focus 3); delete con file già mancante va a buon fine; `deleteItem` scollega i documenti e aggiorna `updatedAt` (Review Focus 5). Scadenza: casi expired, beforeTripEnd, uguale alla fine → null, null. Migrazione 4 → 5 con dati intatti.
- [ ] **Step 2:** tabella, `schemaVersion` 5, `make-migrations`, `build_runner`. Test → FAIL sulle asserzioni.
- [ ] **Step 3:** implementa. **Step 4:** PASS; format; analyze.
- [ ] **Step 5: Commit** — "Documenti: tabella, file nell'app e repository".

---

### Task 2: Elenco in Altro e modulo del documento

**Files:**
- Create: `lib/features/documents/data/document_source_picker.dart`, `lib/features/documents/ui/documents_screen.dart`, `document_form_screen.dart`, `add_document_sheet.dart`
- Modify: `lib/features/trips/ui/trip_more_screen.dart` (voce Documenti attiva), `lib/app/router.dart` (sottopagine di `more`), `pubspec.yaml` (`file_picker`, `image_picker`), `ios/Runner/Info.plist` (`NSPhotoLibraryUsageDescription` in italiano), `lib/l10n/app_it.arb`
- Test: `test/features/documents/documents_screen_test.dart`, `document_form_screen_test.dart`

**Interfaces:**
- Consumes: Task 1.
- Produces:
  - `abstract class DocumentSourcePicker { Future<String?> pickFile(); Future<String?> pickPhoto(); }` (percorso del file scelto o null se annullato); implementazione reale con `file_picker` (estensioni di `documentExtensions`) e `image_picker` (senza `imageQuality`/`maxWidth`); `documentSourcePickerProvider`.
  - `Future<String?> showAddDocumentSheet(BuildContext context)` → bottom sheet "Da File" / "Da Foto", restituisce il percorso scelto.
  - Rotte: `/trips/:tripId/more/documents`, `documents/new?source=<percorso>&item=<itemId>` (il percorso passa come `extra`, non nell'URL — dati personali), `documents/:documentId/edit`.
  - `DocumentFormScreen({required String tripId, String? documentId, String? sourcePath, String? initialItemId})`.
  - Elenco: icona tipo, titolo, sottotitolo "Giorno N · titolo voce" se collegato, avviso di scadenza (colore errore + icona, testo diverso per expired / beforeTripEnd). Ordine: collegati per data e ora della voce, poi gli altri per titolo. Stato vuoto con pulsante. Tocco → visualizzatore (rotta del Task 3; fino ad allora → modulo).
  - Modulo: titolo precompilato (nome file senza estensione; per le foto "Immagine"), menu voce collegata con le voci raggruppate per giorno + "Nessuna", scadenza con calendario + "Nessuna"; in modifica "Sostituisci file" ed "Elimina" con conferma. Errori `UnsupportedDocumentException` / `DocumentTooLargeException` con messaggio chiaro.

- [ ] **Step 1: Test che falliscono** (picker finto nel provider, file temporanei): Altro → Documenti apre l'elenco vuoto; aggiungi "Da File" → modulo con titolo dal nome file → Salva → in elenco; collegamento a una voce → sottotitolo; ordine collegati/non collegati; scadenza passata → "Scaduto" con icona; scadenza prima della fine → avviso; scelta annullata → niente modulo; file troppo grande → messaggio, niente documento; Elimina con conferma → sparisce e file tolto.
- [ ] **Step 2:** FAIL. **Step 3:** implementa. **Step 4:** PASS; format; analyze.
- [ ] **Step 5: Commit** — "Documenti: elenco in Altro e modulo".

---

### Task 3: Visualizzatore e "Mostra QR"

**Files:**
- Create: `lib/features/documents/data/screen_brightness_controller.dart`, `lib/features/documents/ui/document_viewer_screen.dart`
- Modify: `lib/app/router.dart` (`documents/:documentId`), `documents_screen.dart` (tocco → visualizzatore), `pubspec.yaml` (`pdfrx`, `screen_brightness`), `lib/l10n/app_it.arb`
- Test: `test/features/documents/document_viewer_screen_test.dart`

**Interfaces:**
- Consumes: Task 1–2.
- Produces:
  - `abstract class ScreenBrightnessController { Future<void> setMax(); Future<void> reset(); }`, implementazione con `screen_brightness` (luminosità dell'app, ripristino del valore di sistema); `screenBrightnessControllerProvider`.
  - `DocumentViewerScreen({required String tripId, required String documentId})`; rotta `/trips/:tripId/more/documents/:documentId` (aperta anche dall'itinerario nel Task 4).
  - Comportamento: immagine con `InteractiveViewer` (`Image.file`); PDF con il visualizzatore di `pdfrx` (pagine e zoom); azioni "Mostra QR" (attiva/disattiva) e "Modifica"; `reset()` in `dispose`, quando l'app va in background (`AppLifecycleListener`) e quando il documento sparisce; al ritorno dall'app in background il QR resta spento. File mancante o illeggibile → "File non trovato" con "Sostituisci file" ed "Elimina".
  - Nei test il widget PDF di `pdfrx` può non funzionare: isolare la vista PDF in un widget sostituibile o verificare solo i casi immagine/file mancante e che per i PDF venga scelto il widget PDF.

- [ ] **Step 1: Test che falliscono** (controller finto che registra le chiamate): immagine aperta → `Image` presente; "Mostra QR" → `setMax`; secondo tocco → `reset`; indietro → `reset` (Review Focus 4); app in background → `reset`, al ritorno nessun `setMax`; file cancellato dal disco → "File non trovato" con i due pulsanti (Review Focus 2); dopo "Sostituisci file" con un'immagine diversa la pagina mostra il nuovo file.
- [ ] **Step 2:** FAIL. **Step 3:** implementa. **Step 4:** PASS; format; analyze.
- [ ] **Step 5: Commit** — "Documenti: visualizzatore e Mostra QR".

---

### Task 4: Documenti nell'itinerario

**Files:**
- Modify: `lib/features/itinerary/ui/itinerary_screen.dart`, `itinerary_day_screen.dart` (passano `onTicketTap`), `item_form_screen.dart` (sezione Documenti per voci esistenti), `itinerary_item_tile.dart` (doc comment), `lib/l10n/app_it.arb`
- Create: `lib/features/documents/ui/item_documents_section.dart`, `pick_trip_document_sheet.dart`
- Test: `test/features/documents/item_documents_test.dart` (+ aggiornare i test dell'itinerario se cambia qualcosa)

**Interfaces:**
- Consumes: Task 1–3 (`itemDocumentsProvider`, `linkToItem`, `showAddDocumentSheet`, rotta del visualizzatore e del modulo con `initialItemId`).
- Comportamento (spec, "Itinerario"):
  - Riga della voce: pulsante biglietto solo se la voce ha documenti; uno → apre il visualizzatore; più → bottom sheet con l'elenco (titolo + tipo) e tocco → visualizzatore. Per non fare una query per riga, un provider per viaggio `itemDocumentCountsProvider(tripId)` (mappa itemId → documenti) o equivalente.
  - Modulo voce esistente: sezione "Documenti" con i documenti collegati (tocco → visualizzatore, azione "Scollega" → `linkToItem(id, null)`) e "Allega documento" → "Da File" / "Da Foto" (→ modulo documento con la voce già scelta) / "Già nel viaggio" (sheet con i documenti del viaggio non collegati a questa voce → `linkToItem`). Nel modulo di una voce nuova la sezione non c'è.

- [ ] **Step 1: Test che falliscono:** voce con un documento → pulsante, tocco → visualizzatore di quel documento; con due → sheet con due titoli; senza → niente pulsante; modulo voce esistente → "Allega documento" → "Già nel viaggio" collega; "Scollega"; modulo voce nuova → niente sezione; cancellare la voce con un documento → il documento resta in Altro → Documenti senza collegamento (Review Focus 5).
- [ ] **Step 2:** FAIL. **Step 3:** implementa. **Step 4:** PASS; format; analyze.
- [ ] **Step 5: Commit** — "Documenti: biglietto nell'itinerario e allegati nella voce".

---

## Dopo i task (controller con Davide)

Sul simulatore: migrazione 4 → 5 sul database esistente; aggiungere un PDF da File (trascinare un PDF sul simulatore lo mette in File) e uno screenshot da Foto; collegarlo a una voce e aprirlo dal pulsante biglietto; "Mostra QR"; modalità aereo (l'apertura funziona offline); scadenza; tema scuro. Merge e push solo dopo l'ok di Davide.
