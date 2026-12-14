# TPlanner — istruzioni di progetto per Claude

## Cos'è
TPlanner è un'app per pianificare e vivere un viaggio, da soli o in gruppo.
Deve funzionare **sia online sia offline**. Nasce dal sito "Yuki Mori Gang"
del viaggio in Giappone, ma l'app è **generica**: va bene per qualsiasi viaggio.
Obiettivo: pubblicarla sull'App Store. Prima iOS, poi Android con lo stesso codice.

## Chi sviluppa
- Davide è ingegnere elettronico e ha esperienza di firmware in C su microcontrollori (STM32).
  Non conosce Dart né Flutter.
- **Spiega sempre in italiano** cosa fai e perché, collegando i concetti a C quando aiuta
  (classi ↔ struct con funzioni, `Future` ↔ operazione asincrona, null safety, ecc.).
- Procedi a piccoli passi. Dopo ogni passo:
  1. riassumi cosa è cambiato;
  2. scrivi come provarlo sul simulatore;
  3. aspetta la conferma prima di andare avanti.
- Prima di una modifica non banale, riformula la richiesta e aspetta la conferma.
- Ambiente: macOS, VS Code con le estensioni Flutter e Dart, Xcode con il simulatore iPhone.

## Scelte tecniche (decise)
| Area | Scelta | Motivo |
|---|---|---|
| Framework | Flutter stabile, Dart 3 | un solo codice per iOS e Android |
| Stato | `flutter_riverpod` (senza generazione di codice all'inizio) | standard, testabile, chiaro |
| Navigazione | `go_router`, con `StatefulShellRoute` per la barra in basso | rotte dichiarative, deep link per gli inviti |
| Database locale | `drift` (SQLite) | offline first, relazioni tra tabelle, migrazioni |
| Cloud (più avanti) | Firebase: Auth con Apple, Firestore, Cloud Messaging, Storage | sincronizzazione e funzioni di gruppo |
| Lingue | `flutter_localizations` + file ARB, prima italiano poi inglese | serve per l'App Store |
| Aspetto | Material 3 Expressive (variante B), font Roboto Flex incluso nell'app (OFL, nessun pacchetto); regole in `docs/design/linee-guida.md` | scelto da Davide; funziona offline |
| Mappe | `maplibre_gl` + stile OpenFreeMap Liberty (ricerca luoghi: Photon mentre si scrive, Nominatim con un tocco), iOS minimo 15.5 | tile gratuite, nessuna chiave API |
| Meteo | radar della pioggia RainViewer (dietro l'interfaccia `RadarSource`) più il link "Apri in Windy" | gratis e senza chiave, ma **solo per uso personale**: da sostituire (es. Rainbow.ai) prima dell'App Store |
| Link esterni | `url_launcher` (Mappe di Apple per le indicazioni, Windy) | apre l'app giusta o Safari |

## Regole sui dati (servono per la sincronizzazione futura)
- Ogni ID è una **stringa UUID v4** generata sul telefono. Mai ID numerici autoincrementali.
- Ogni tabella ha i campi `createdAt` e `updatedAt` in UTC, e `deletedAt` per la
  cancellazione morbida, cioè un record segnato come cancellato invece di rimosso.
- **Importi** sempre come intero in centesimi (`amountMinor`) più il codice della valuta ISO
  (`EUR`, `JPY`). Mai `double` per i soldi.
- **Date:** salvate in UTC. Ogni viaggio ha il proprio fuso orario (`timeZone`, es. `Asia/Tokyo`).
- L'interfaccia legge i dati **solo dal database locale**. La rete, quando ci sarà,
  aggiorna il database locale e non lo scavalca mai.

## Modello dei dati (prima versione)
- `Trip`: id, title, destination, startDate, endDate, timeZone, baseCurrency, coverImage?
- `Member`: id, tripId, displayName, role (`organizer` | `participant`)
  - entrare in un viaggio vale già come adesione
- `Stop` (tappa): id, tripId, name, lat?, lng?, arrivalDate, departureDate, notes
- `ItineraryItem`: id, tripId, date, startMinutes? (minuti dalla mezzanotte, ora locale del viaggio),
  title, place, notes, kind (`activity` | `transport` | `stay`)
  - la tappa di un giorno si ricava dalle date (vedi `docs/superpowers/specs/2026-12-08-itinerario-design.md`)
- `ActivityParticipant`: itemId, memberId (chi partecipa a cosa)
- `ChecklistItem`: id, tripId, categoryId, title, dueDate?, assigneeId?, done, completedAt?, position
- `ChecklistCategory`: id, tripId, name, kind (`preparation` | `during`), position, sortMode (`due` | `manual`)
  - due per viaggio, fisse ("Preparazione viaggio" e "Durante il viaggio"); `name` contiene il valore di `kind`
- `Expense`: id, tripId, payerId, amountMinor, currency, fxRateToBase, category, date, note
- `ExpenseShare`: expenseId, memberId, shareMinor
- `Document`: id, tripId, title, kind (`pdf` | `image`),
  fileName (relativo alla cartella `documents/` dell'app, es. `<id>.pdf`), itemId? (voce dell'itinerario collegata), checklistItemId? (voce della checklist collegata), expiresAt? (non usato per ora)
- `Proposal` / `Vote`: proposta di tappa o di attività e voti del gruppo, con la decisione dell'organizzatore

## Struttura delle cartelle
```
lib/
  main.dart
  app/            # MaterialApp, router, tema, localizzazione
  core/           # database Drift, utilità (uuid, date, soldi), widget comuni
  features/
    trips/        # elenco viaggi, crea e modifica viaggio
    today/        # schermata "Oggi"
    itinerary/    # tappe e giorni
    checklist/
    expenses/
    documents/
    proposals/
  l10n/           # file .arb
test/
```
Ogni funzionalità ha due sottocartelle:
- `data/`: tabelle, repository e provider;
- `ui/`: schermate e widget.

## Navigazione
- Avvio: **I miei viaggi** (elenco, più il pulsante "Nuovo viaggio").
- Dentro un viaggio, barra in basso con: **Oggi · Itinerario · Checklist · Spese · Altro**.
  In "Altro" ci sono documenti, proposte e impostazioni del viaggio.

## Piano di lavoro
1. **Base:**
   - dipendenze, struttura delle cartelle, tema chiaro e scuro, localizzazione italiana;
   - router con l'elenco viaggi e la barra in basso con schermate segnaposto;
   - database Drift con la tabella `Trip`;
   - creare un viaggio e vederlo nell'elenco anche dopo il riavvio dell'app.
2. Itinerario: tappe e giorni, poi la mappa (fatti). Mappa offline rimandata a più avanti:
   per ora l'app si usa con internet (progetto nella specifica della mappa, passo 3).
3. Checklist, documenti offline, schermata "Oggi".
4. Spese in più valute e saldi.
5. Firebase: accesso con Apple, inviti, sincronizzazione, proposte e voti, attività, notifiche.

## Convenzioni
- **Design: tutto ciò che si crea o si modifica segue Material Design 3** (componenti, colori dai
  ruoli del `ColorScheme`, scala tipografica, forme, spazi, movimento). Regola decisa da Davide il
  13/12/2026. Le regole pratiche sono in `docs/design/linee-guida.md`.
- Esegui `flutter analyze` e `dart format .` prima di dire che un passo è finito.
- Aggiungi test per la logica: calcolo dei saldi, conversione di valuta, date.
- Non aggiungere pacchetti senza spiegare perché servono e chiedere conferma.
- Simulatore iOS: `flutter run` spesso fallisce con 'requires minimum platform version 15.5'
  (Flutter riscrive il pacchetto dei plugin generato con iOS 15.0 dopo averlo corretto).
  Metodo che funziona sempre: `flutter build ios --simulator --debug`, poi
  `flutter run -d <simulatore> --use-application-binary build/ios/iphonesimulator/Runner.app`.
