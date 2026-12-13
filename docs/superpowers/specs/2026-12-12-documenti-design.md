# Documenti offline — design

## Perché
Durante il viaggio in Giappone Davide ha usato spesso **QR e prenotazioni**: li aveva presi
da siti internet o dalle email, a volte come **screenshot**. Al momento di usarli (tornello,
reception, gate) vuole trovarli **legati alla voce dell'itinerario** a cui servono, e
aprirli **anche senza internet**.

Oggi in "Altro" la voce "Documenti" è disattivata (`lib/features/trips/ui/trip_more_screen.dart`),
`lib/features/documents/` è vuota, e la riga dell'itinerario (`ItineraryItemTile`) ha già lo
spazio per un pulsante biglietto (`onTicketTap`, oggi sempre null).

## Obiettivi
- Aggiungere a un viaggio **PDF e immagini** (screenshot, foto), scelti da **File** o da **Foto**.
- Il file viene **copiato dentro l'app**: resta disponibile offline anche se l'originale
  sparisce (mail cancellata, screenshot eliminato).
- Collegare un documento a **una voce dell'itinerario** (facoltativo); una voce può avere
  più documenti.
- Aprire il documento a schermo intero: immagini con zoom, PDF pagina per pagina con zoom.
- **"Mostra QR"**: luminosità dello schermo al massimo mentre il documento è aperto, poi
  ripristinata.
- **Scadenza facoltativa** (passaporto, visto, assicurazione): avviso se scade prima della
  fine del viaggio o è già scaduta.

## Non obiettivi (per ora)
- **"Condividi → TPlanner"** da Mail/Safari (Share Extension iOS): passo successivo, scelta
  di Davide. Per ora da Mail si salva l'allegato in File e poi lo si sceglie dall'app.
- Leggere/decodificare il QR, scattare foto con la fotocamera, scansione documenti.
- Formati diversi da PDF e immagini (Word, pagine web, pass di Wallet `.pkpass`).
- Condivisione dei documenti con il gruppo e backup in rete (passo 5, Firebase).
- Notifiche sulla scadenza.
- Un documento collegato a più voci (es. JR Pass di più giorni): si collega a una voce o
  a nessuna.

## Anti-obiettivi
- Un documento che non si apre offline.
- Il database che punta a un file che non esiste più senza che l'app lo dica.
- Percorsi assoluti salvati nel database (su iOS la cartella dell'app cambia a ogni
  aggiornamento).
- Luminosità lasciata al massimo dopo aver chiuso il documento.

## Approcci considerati
### A cosa si collega un documento
- **A. A una voce dell'itinerario — scelto da Davide.** Al tornello cerchi "il treno delle
  9:30": la graffetta/biglietto è sulla riga della voce.
- B. A un giorno: semplice, ma in un giorno con più voci i documenti si mescolano.
- C. A una tappa: va bene per l'hotel, troppo largo per un biglietto.

### Come entra un documento
- **1. Dall'app, "Da File" / "Da Foto" — scelto da Davide per questa versione.**
- 2. Anche da "Condividi → TPlanner" (Share Extension): più comodo ma molto più lavoro;
  rimandato, si aggiunge senza buttare niente.

### Come mostrare i PDF
- **`pdfrx` (PDFium) — scelta di Claude, approvata con i pacchetti.** Aggiornato, uguale su
  iOS e Android, zoom e pagine. Costa ~5–6 MB nell'app.
- `flutter_pdfview` (PDFKit nativo): più leggero, ma vista nativa dentro Flutter, meno
  controllabile.

## Pacchetti (approvati da Davide)
`file_picker` (File di iOS), `image_picker` (galleria Foto), `pdfrx` (PDF),
`screen_brightness` (luminosità), `path_provider` (cartella dell'app; oggi solo indiretto
tramite Drift, diventa esplicito). iOS: in `Info.plist` la descrizione d'uso della libreria
Foto (`NSPhotoLibraryUsageDescription`), in italiano.

## Dati
Regole di `CLAUDE.md`: ID UUID v4, date UTC, `deletedAt`, `updatedAt` (mixin `SyncColumns`).

- **`Documents`**: id, tripId, title (1..200), kind (`pdf` | `image`), fileName (percorso
  **relativo** dentro la cartella documenti, es. `<id>.pdf`), itemId? (voce collegata),
  expiresAt? (data di calendario, mezzanotte UTC come le altre date).
- `localPath` del modello in `CLAUDE.md` diventa `fileName` (relativo) e si aggiunge `itemId?`.
- Nuova versione dello schema con migrazione (nessuna tabella esistente cambia).
- **File:** cartella `documents/` dentro la cartella Documenti dell'app
  (`getApplicationDocumentsDirectory`, che iOS include nel backup del telefono). Nome file
  = id del documento + estensione originale in minuscolo.
- **Cancellare un documento:** `deletedAt` nel database e il file viene **tolto subito** dal
  disco (non serve tenerlo: niente Annulla qui). Se il file non c'è già più, la cancellazione
  va avanti lo stesso.
- **Cancellare una voce dell'itinerario:** i documenti collegati restano, con `itemId` a
  null (nella stessa transazione della cancellazione della voce).
- **Cancellare un viaggio:** i documenti restano come sono (cancellazione morbida del viaggio,
  come per le altre tabelle; nessuna cascata).

## Interfaccia
### Altro → Documenti
- La voce "Documenti" in Altro si attiva e apre l'elenco dei documenti del viaggio.
- Elenco: per ogni documento icona del tipo (PDF/immagine), titolo, sotto la voce collegata
  ("Giorno 3 · Treno Tokyo → Kyoto") oppure niente; a destra l'avviso di scadenza se serve.
  Ordine: prima i collegati in ordine di itinerario (data, ora), poi i non collegati per titolo.
- Pulsante "Aggiungi documento" → scelta "Da File" / "Da Foto" → modulo.
- Stato vuoto con spiegazione breve e il pulsante.

### Modulo del documento (nuovo e modifica)
- Titolo: precompilato con il nome del file senza estensione (per le foto: "Immagine").
- Voce collegata: menu con le voci dell'itinerario raggruppate per giorno, più "Nessuna".
- Scadenza: facoltativa, con calendario e "Nessuna".
- In modifica: "Sostituisci file" (stessa scelta File/Foto) ed "Elimina" (con conferma).

### Visualizzatore
- Schermo intero; titolo in alto; immagini con `InteractiveViewer` (pinza per lo zoom),
  PDF con `pdfrx` (scorrimento tra pagine, zoom).
- Pulsante "Mostra QR": luminosità al massimo; si spegne con un secondo tocco e comunque
  all'uscita dalla pagina o quando l'app va in background.
- Pulsante "Modifica" → modulo.
- Se il file manca o non si apre: messaggio "File non trovato" con "Sostituisci file" ed
  "Elimina".

### Itinerario
- Nella riga della voce (`ItineraryItemTile`) il pulsante biglietto compare quando la voce
  ha almeno un documento: con **un** documento lo apre subito; con **più** apre un elenco
  in basso (bottom sheet) per scegliere.
- **Solo voci già salvate (scelta di Davide):** nel modulo di una voce nuova non c'è la
  sezione Documenti; si allega dopo aver salvato, oppure da Altro → Documenti.
- Nel modulo della voce (`ItemFormScreen`, voce esistente) una sezione "Documenti" con i
  documenti collegati e "Allega documento" → "Da File" / "Da Foto" / "Già nel viaggio"
  (sceglie un documento esistente e lo collega a questa voce).

### Scadenza
- "Scade prima della fine del viaggio" se `expiresAt` < data di fine viaggio; "Scaduto" se
  `expiresAt` < oggi (data locale, `clockProvider`). Testo con il colore di errore **e**
  un'icona (come le scadenze della Checklist, linee guida).

## Lasciato a chi costruisce
- Organizzazione esatta di file, provider e repository dentro `lib/features/documents/`.
- Testi esatti (in `app_it.arb`), icone, aspetto del bottom sheet.
- Come i test simulano i pacchetti (file_picker, image_picker, screen_brightness, pdfrx):
  interfacce sottili sostituibili nei test, così i test non chiamano il sistema.
- Dimensione massima del file (se serve un limite, proporlo).

## Scelte di Claude dopo la lettura del revisore (da verificare)
- **Scrittura del file sicura:** prima si copia il file, poi si crea la riga nel database;
  se la copia fallisce si cancella il file parziale e non si crea niente. "Sostituisci
  file": si scrive il nuovo file, si aggiornano `kind` e `fileName` insieme, poi si
  cancella il vecchio (anche se cambia estensione, es. pdf → png).
- **Formati accettati:** `pdf`, `png`, `jpg`/`jpeg`, `heic`, `webp`. Le immagini si
  salvano **così come sono**, senza ricompressione (i QR restano nitidi). Limite di
  **50 MB** per file, con un messaggio se si supera.
- **Scadenza:** "Scaduto" si controlla per primo (`expiresAt` prima di oggi); poi "Scade
  prima della fine del viaggio" se `expiresAt` è **strettamente prima** della data di fine.
  Scadere proprio l'ultimo giorno non dà avviso.
- **Voce cancellata:** i documenti collegati prendono `itemId` null **e** `updatedAt`
  aggiornato, nella stessa transazione.
- **"Mostra QR" e app in background:** al ritorno la luminosità resta normale; si
  riattiva con un tocco.
- Solo due ingressi ai documenti: Altro → Documenti e il pulsante sulla riga della voce.

## Aggiornamento del 13 dicembre 2026 — niente scadenza
Dopo la prova sul simulatore Davide ha deciso:
- **Niente avvisi di scadenza** nell'elenco Altro → Documenti (né "Scaduto" né "Scade prima
  della fine"): le righe mostrano icona, titolo e voce collegata.
- **Il campo Scadenza esce dal modulo.** La colonna `expiresAt` resta nel database (nessuna
  migrazione) ma l'app non la mostra né la modifica; salvando un documento il valore che c'è
  resta com'è.
- **Schermata "Oggi" (quando la costruiremo):** mostrerà i documenti collegati alle voci di
  oggi, così il biglietto è a portata di mano nel giorno in cui serve.
Le sezioni "Scadenza" e le righe sulla scadenza qui sopra non valgono più.

## Conferma del 13 dicembre 2026 — "Già nel viaggio"
Davide conferma: "Già nel viaggio" mostra anche i documenti già collegati a un'altra voce,
con la voce attuale come sottotitolo; sceglierne uno lo sposta sulla voce corrente.
