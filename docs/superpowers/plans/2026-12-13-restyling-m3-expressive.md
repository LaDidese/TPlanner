# Restyling M3 Expressive — piano di implementazione

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Portare tutte le schermate di TPlanner all'aspetto della variante B (Material 3 Expressive) della tela di riferimento, senza cambiare il comportamento.

**Architecture:** Le regole visive vivono nel tema (`lib/app/theme.dart`: font Roboto Flex, scala tipografica, forme, temi dei componenti) e in pochi widget comuni in `lib/core/widgets/` (blocco di lista, gruppo di pulsanti uniti, titolo grande, barra in basso, pulsante indietro). Poi ogni gruppo di schermate passa a quei widget, un passo alla volta.

**Tech Stack:** Flutter (`material_ui` 1.12, con `StyleVariant.material3Expressive` dove esiste), Riverpod, go_router. Nessun pacchetto nuovo; il font è un file nell'app.

**Spec:** `docs/superpowers/specs/2026-12-13-restyling-m3-expressive-design.md` (approvata da Davide il 13/12/2026, variante B, font Roboto Flex).

## Global Constraints

- Tutto segue Material 3, variante B della spec: tipografia, forme, ruoli di colore delle sue tabelle, valori copiati da lì.
- Colori solo dai ruoli del `ColorScheme` (seme `#2E6B8A`); **mai** colori esadecimali né raggi numerici nelle schermate: i numeri stanno in `AppShapes` / `AppSpacing` / tema.
- Aree da toccare ≥ 48 px; contrasto testo ≥ 4,5:1; tema scuro funzionante (eccezione dei blocchi in scuro: `surfaceContainer`).
- Nessun cambio di comportamento: stessi flussi, stesse rotte, stessi testi (salvo il titolo duplicato di Oggi, spec "Titoli e barra in alto").
- I test esistenti restano verdi; si cambiano solo i finder che cercano elementi visivi sostituiti (es. i cerchi delle spunte → `Checkbox`).
- Ogni schermata toccata: un test a 320 px di larghezza con testo 1,5× senza overflow.
- Commenti e commit in italiano, commit che finiscono con `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`. `dart format .`, `flutter analyze` pulito, `flutter test` verde.
- `docs/design/linee-guida.md` aggiornato nello stesso task che cambia le regole o la schermata.

## Review Focus

1. **Tema scuro:** blocchi di lista, card del giorno e card `primary` leggibili e staccati dallo sfondo. Test in Task 1 (widget comuni in scuro) e verifica sul simulatore a ogni passo.
2. **Testo grande (1,5×) a 320 px:** titoli 36/44, gruppi di pulsanti uniti e barra in basso con la pillola non vanno in overflow. Test in ogni task.
3. **VoiceOver:** la barra in basso dice quale scheda è selezionata; il gruppo di pulsanti dice quale opzione è scelta; la `Checkbox` dice "selezionata". Test in Task 1 e nei task delle schermate.
4. **Gesti esistenti:** swipe sulle voci della checklist, trascinamento, swipe di lato nel dettaglio del giorno e gesti a due dita sul radar continuano a funzionare dentro i blocchi di lista. Test esistenti verdi in Task 3, 4, 5.
5. **Offline:** il font è nell'app, nessuna richiesta di rete per il testo. Test in Task 1 (il tema usa la famiglia registrata in pubspec).

---

### Task 1: Tema, font e widget comuni

**Files:**
- Create: `assets/fonts/RobotoFlex.ttf`, `assets/fonts/OFL.txt` (licenza), widget comuni in `lib/core/widgets/` (nomi del builder), loro test in `test/core/widgets/`
- Modify: `pubspec.yaml` (sezione `fonts:` con la famiglia `RobotoFlex`), `lib/app/theme.dart`, `lib/features/trips/ui/trip_shell.dart` (barra in basso), `docs/design/linee-guida.md` (sezioni 2–6 riscritte per la variante B), `CLAUDE.md` (riga Lingue/aspetto se serve)

**Interfaces:**
- Produces (usati dai task 2–6): un blocco di lista che prende una lista di figli e applica raggi 20/6 e stacco 2; un gruppo di pulsanti uniti (azioni, oppure scelta singola con valore selezionato e `onChanged`); un titolo grande di pagina (36/44, 700) da mettere sotto la barra; la barra in basso B; un pulsante indietro tondo. Costanti nuove in `AppShapes` per 28, 22, 20/6, 16, 12–14.

- [ ] **Step 1:** test che falliscono per i widget comuni: raggi del primo/intermedio/ultimo elemento del blocco; colore del blocco in chiaro (`surfaceContainerLowest`) e in scuro (`surfaceContainer`); gruppo di pulsanti con selezione e semantica "selezionato"; barra in basso con `selected` sulla scheda attiva; tema con `fontFamily` `RobotoFlex` e i pesi della spec; 320 px + 1,5× senza overflow.
- [ ] **Step 2:** esegui → FAIL.
- [ ] **Step 3:** font in pubspec, tema (tipografia, forme, `filledButtonTheme`/`iconButtonTheme` con `StyleVariant.material3Expressive` se rende come il mock, campi pieni raggio 16 senza bordo, FAB 64 raggio 20, chip a pillola, dialog e fogli raggio 28, `Checkbox`), widget comuni, barra in basso nel `trip_shell`.
- [ ] **Step 4:** linee guida riscritte (colore, tipografia, forme, componenti comuni); test verdi.
- [ ] **Step 5:** `dart format .`, `flutter analyze`, `flutter test`; commit "Restyling: tema M3 Expressive, Roboto Flex e widget comuni".

### Task 2: I miei viaggi e modulo del viaggio

**Files:** Modify `lib/features/trips/ui/trips_list_screen.dart`, `trip_form_screen.dart`, `trip_more_screen.dart` (titolo grande "Altro"); test in `test/features/trips/`.
**Interfaces:** Consumes Task 1.

- [ ] **Step 1:** test: card in evidenza `primary` raggio 28 con chip "Fra N giorni"; altri viaggi in un blocco di lista con quadrato `tertiaryContainer`; passati con quadrato grigio; modulo con campi pieni e "Salva" pieno a tutta larghezza; 320 px + 1,5×.
- [ ] **Step 2–4:** FAIL → implementa → verde; linee guida (Pagina iniziale, Moduli).
- [ ] **Step 5:** verifiche e commit "Restyling: I miei viaggi e modulo del viaggio".

### Task 3: Itinerario

**Files:** Modify `lib/features/itinerary/ui/itinerary_screen.dart`, `itinerary_day_screen.dart`, `itinerary_item_tile.dart`, `stops_screen.dart`, `trip_map_screen.dart` (solo pannelli e pulsanti), `item_form_screen.dart`, `stop_form_screen.dart`, `stop_location_field.dart`, `map_picker_screen.dart`; test in `test/features/itinerary/`.
**Interfaces:** Consumes Task 1 (blocco di lista, gruppo di pulsanti per Attività | Trasporto | Alloggio al posto del `SegmentedButton`).

- [ ] **Step 1:** test: card del giorno raggio 22 su `surfaceContainerLowest`, oggi su `primaryContainer` con riquadro data `primary`; "Vai a oggi" tonale; dettaglio con card della tappa raggio 28 e voci in un blocco; tipo di voce scelto col gruppo di pulsanti (semantica); swipe di lato tra i giorni ancora funzionante; 320 px + 1,5×.
- [ ] **Step 2–4:** FAIL → implementa → verde; linee guida (Itinerario, Riga di una voce, Elenco delle tappe, Moduli).
- [ ] **Step 5:** verifiche e commit "Restyling: Itinerario".

### Task 4: Oggi

**Files:** Modify `lib/features/today/ui/today_screen.dart`, `today_now_card.dart`, `today_sections.dart`, `radar_card.dart`; test in `test/features/today/`.
**Interfaces:** Consumes Task 1.

- [ ] **Step 1:** test: titolo grande = tappa del giorno (prima tappa prima del viaggio, ultima dopo, nome del viaggio se non ci sono tappe e allora la barra non lo ripete); radar in card raggio 28 con play 56 `primary`; Adesso su `primary` con gruppo "Biglietto | Indicazioni"; Dopo, Da fare oggi, Preparazione viaggio in blocchi con `Checkbox`; Adesso ancora visibile senza scorrere sull'iPhone SE (test esistente); 320 px + 1,5×.
- [ ] **Step 2–4:** FAIL → implementa → verde; linee guida (Oggi).
- [ ] **Step 5:** verifiche e commit "Restyling: Oggi".

### Task 5: Checklist

**Files:** Modify `lib/features/checklist/ui/checklist_screen.dart`, `checklist_section_view.dart`, `checklist_item_row.dart`, `quick_add_row.dart`, `checklist_item_form_screen.dart`, `checklist_done_bar.dart`; test in `test/features/checklist/`.
**Interfaces:** Consumes Task 1.

- [ ] **Step 1:** test: titolo grande "Checklist"; intestazione 18/700 con contatore in chip `secondaryContainer`; voci in un blocco con `Checkbox` (semantica selezionata); "Aggiungi voce" ultima riga del blocco; "Completate (N)" chip tonale; swipe, trascinamento e Annulla ancora funzionanti; 320 px + 1,5×.
- [ ] **Step 2–4:** FAIL → implementa → verde; linee guida (Checklist, Barra con Annulla).
- [ ] **Step 5:** verifiche e commit "Restyling: Checklist".

### Task 6: Altro e documenti

**Files:** Modify `lib/features/documents/ui/documents_screen.dart`, `document_form_screen.dart`, `document_viewer_screen.dart`, `add_document_sheet.dart`, `pick_trip_document_sheet.dart`, `item_documents_section.dart`, `document_kind_icon.dart`; `lib/features/expenses/ui/expenses_screen.dart` (segnaposto con titolo grande); test in `test/features/documents/`.
**Interfaces:** Consumes Task 1.

- [ ] **Step 1:** test: titolo grande "Documenti"; documenti in un blocco con icona `tertiaryContainer`; fogli dal basso raggio 28; 320 px + 1,5×.
- [ ] **Step 2–4:** FAIL → implementa → verde; linee guida (Documenti, Modulo del documento, Visualizzatore).
- [ ] **Step 5:** verifiche e commit "Restyling: Altro e documenti".
