# Pagina Itinerario — design (passo 2a)

Data: 2026-12-08 · Stato: bozza da approvare

## Perché
TPlanner deve servire sia **prima** del viaggio (costruire il piano) sia **durante**
(sapere cosa fare). Le due cose sono divise tra due schede che usano gli stessi dati:

- **Itinerario** = il piano completo, dal primo all'ultimo giorno. Si costruisce prima,
  si consulta e si corregge durante. È l'oggetto di questo documento.
- **Oggi** = la vista del "durante", solo la giornata corrente. Verrà dopo e leggerà
  gli stessi dati.

L'app è **generica**: deve andare bene sia per chi pianifica ogni ora sia per chi
ha solo una lista di cose da vedere.

## Obiettivi
1. Vedere tutto il viaggio in un unico elenco scorrevole, giorno per giorno, con le
   tappe (città/zone) come intestazioni.
2. Creare, modificare e cancellare **tappe**.
3. Creare, modificare e cancellare **voci** di un giorno (attività, trasporto, pernottamento),
   con orario facoltativo.
4. Predisporre nella riga di una voce lo spazio per l'**iconcina del biglietto**,
   che in futuro aprirà direttamente il documento dell'utente.
5. Tutto offline, tutto nel database locale Drift.

## Non obiettivi (per ora)
- Il database dei documenti e l'apertura vera del biglietto (passo successivo).
- La mappa e le coordinate usate davvero (le colonne `lat`/`lng` esistono ma la UI non le usa).
- Partecipanti alle attività, membri, gruppo, sincronizzazione.
- Riordinare a mano le voci senza orario (trascinamento).
- Spostamenti tra fusi orari diversi all'interno dello stesso viaggio.
- Modifica delle date del viaggio (non esiste ancora; vedi "Fuori dalle date").

## Anti-obiettivi
- Non deve diventare un'agenda rigida: una voce senza orario è normale, non un errore.
- Non deve perdere i viaggi già salvati: la migrazione dello schema è obbligatoria.

## Approcci considerati
| | Approccio | Pro | Contro |
|---|---|---|---|
| **A (scelto)** | Unico elenco di tutti i giorni, tappe come intestazioni | Vedi tutto il viaggio, giorni vuoti e pieni a colpo d'occhio: ideale per pianificare | Lungo per viaggi lunghi → serve "vai al giorno" |
| B | Elenco tappe → dentro i giorni | Ordinato | Entra/esci continuo, mai il viaggio intero |
| C | Fila di giorni in alto + agenda del giorno | Ottimo durante il viaggio | Doppione della scheda Oggi, un giorno alla volta |

Davide ha scelto **A**.

## Come appare
```
Itinerario                           [📅] [📍]
──────────────────────────────────────────────
▸ FIRENZE · 13–15 mag                   (tocca = modifica tappa)
  Lun 13 mag · Giorno 2                    [+]
    15:00 🏨 Check-in Hotel Duomo
  Mar 14 mag · Giorno 3                    [+]
    08:12 🚆 Treno Roma → Firenze
    10:00 🎟 Galleria degli Uffizi        [🎫]
    Da fare in giornata
      ○ Piazzale Michelangelo
  Mer 15 mag · Giorno 4                    [+]
    Nessun programma
▸ SENZA TAPPA
  Gio 16 mag · Giorno 5                    [+]
  ...
                                  [+ Nuova voce]
```
- `[📅]` = **Vai al giorno**: selettore di data limitato alle date del viaggio, scorre
  l'elenco fino a quel giorno.
- `[📍]` = **Tappe**: apre l'elenco delle tappe (crea, modifica, cancella).
- `[+]` su un giorno = nuova voce con quel giorno già scelto.
- Pulsante flottante **Nuova voce** = nuova voce con il primo giorno del viaggio
  (o oggi, se il viaggio è in corso).
- Tocca una voce = modifica la voce. Tocca l'iconcina 🎫 = apre il documento (in futuro).
- All'apertura, se oggi cade dentro il viaggio, l'elenco si posiziona su oggi.

### Aggiornamento: design v1 (8–10 dicembre 2026)
Lo schema qui sopra è la prima versione. Con il design v1
(`docs/design/linee-guida.md`) l'elenco è cambiato così:
- ogni giorno è una **card** con l'anteprima delle prime 2 voci; toccandola si
  apre il **dettaglio del giorno**, dove si passa da un giorno all'altro con
  uno swipe o con le frecce;
- il `[+]` sul giorno è passato nel dettaglio ("Nuova voce" con il giorno già
  scelto); le voci si modificano dal dettaglio;
- in cima: "Vai a oggi" (solo durante il viaggio), l'icona `[📅]` **Vai al
  giorno** (sempre) e **Tappe**.

## Dati

### Tabella `Stops` (tappe)
`with SyncColumns` (id UUID, createdAt, updatedAt, deletedAt) più:
- `tripId` text, riferimento a `Trips.id`
- `name` text, 1–100 caratteri
- `arrivalDate`, `departureDate` dateTime, giorni del calendario a mezzanotte UTC
  (`calendarDateUtc`), `departureDate >= arrivalDate`
- `notes` text, default vuoto
- `lat`, `lng` real nullable (per la mappa futura)

### Tabella `ItineraryItems` (voci)
`with SyncColumns` più:
- `tripId` text, riferimento a `Trips.id`
- `date` dateTime, giorno del calendario a mezzanotte UTC
- `startMinutes` int nullable: orario come minuti dalla mezzanotte **nell'ora locale
  del viaggio** (`timeZone` del viaggio). 08:12 → 492. Null = "da fare in giornata".
  Motivo: un orario di un viaggio si pensa nell'ora del posto; giorno + minuti locali +
  fuso del viaggio danno comunque l'istante UTC esatto quando servirà (notifiche).
- `kind` text: `activity` | `transport` | `stay`
- `title` text, 1–200 caratteri
- `place` text, default vuoto (luogo o indirizzo, testo libero)
- `notes` text, default vuoto

Differenze rispetto al modello in `CLAUDE.md`: niente `stopId` (la tappa di un giorno
si ricava dalle date, vedi sotto), `time` diventa `startMinutes`, aggiunto `place`.
`CLAUDE.md` va aggiornato di conseguenza.

### Predisposizione per il biglietto
Nessuna colonna ora. Nel passo dei documenti il collegamento sarà
**voce + membro → documento** (ogni persona apre il proprio biglietto). Finché l'app
ha un solo utente, "il mio biglietto" è quello collegato alla voce. In questo passo
la riga della voce accetta un'azione facoltativa per il biglietto: se è presente
mostra l'iconcina, se è null non mostra niente. Oggi è sempre null.

### Migrazione
`schemaVersion` da 1 a 2; `onUpgrade` crea le due tabelle. I viaggi esistenti restano.

## Regole
- **Giorni:** l'elenco mostra ogni giorno da `startDate` a `endDate` del viaggio,
  anche se vuoto ("Nessun programma"). "Giorno N" parte da 1.
- **Tappa di un giorno:** il giorno D appartiene alla tappa con
  `arrivalDate <= D <= departureDate`; se più tappe lo contengono vince quella con
  l'`arrivalDate` più recente (nel giorno di trasferimento conta la città in cui arrivi).
  A parità vince quella creata per prima. Giorni senza tappa vanno sotto "Senza tappa".
  Giorni consecutivi con la stessa tappa stanno sotto una sola intestazione;
  la stessa tappa può ricomparire se il viaggio ci ritorna.
- **Ordine nel giorno:** prima le voci con orario, in ordine di `startMinutes`
  (a parità, `createdAt`); poi il gruppo "Da fare in giornata" con le voci senza
  orario in ordine di `createdAt`.
- **Fuori dalle date:** voci con `date` fuori dal viaggio (possibile quando si potranno
  cambiare le date) compaiono in fondo in una sezione "Fuori dalle date del viaggio",
  mai nascoste.
- **Tappe fuori dalle date** sono ammesse; il modulo limita comunque le date al viaggio.
- **Tappe senza sovrapposizioni** (decisione di Davide, dopo la prima prova): una tappa
  occupa i giorni da arrivo al giorno prima della partenza; una tappa di un giorno
  occupa quel giorno. Due tappe possono condividere **solo** il giorno di confine
  (partenza dell'una = arrivo dell'altra). Nel calendario i giorni occupati sono
  disattivati; il repository rifiuta comunque una sovrapposizione
  (`StopOverlapException`) e il modulo mostra con quale tappa.
- **Date proposte per una nuova tappa:** arrivo nel primo giorno libero del viaggio,
  partenza il giorno dopo (se è ancora nel viaggio, altrimenti lo stesso giorno).
- **Date da tastiera:** in tutti i calendari le barre si aggiungono da sole
  (`25122026` → `25/12/2026`).
- **Cancellazione** sempre morbida (`deletedAt`), con conferma. Le query escludono
  i record cancellati. Cancellare una tappa non tocca le voci (si ricalcola il raggruppamento).

## Moduli
- **Voce:** titolo (obbligatorio), tipo (scelta a tre: Attività / Trasporto /
  Pernottamento, default Attività), giorno (limitato alle date del viaggio), orario
  facoltativo (si può togliere), luogo, note. In modifica: pulsante Elimina.
- **Tappa:** nome (obbligatorio), arrivo, partenza (≥ arrivo), note. In modifica: Elimina.
- **Elenco tappe:** in ordine di arrivo, con date; pulsante "Nuova tappa".

## Struttura del codice
Come il resto del progetto (`CLAUDE.md`):
- `features/itinerary/data/`: `stops_table.dart`, `itinerary_items_table.dart`,
  `itinerary_repository.dart` (stream e CRUD, come `TripRepository`),
  `itinerary_providers.dart`, e una funzione **pura** che costruisce le sezioni
  (tappe → giorni → voci) da viaggio + tappe + voci: è la logica da testare.
- `features/itinerary/ui/`: schermata elenco, riga della voce (con lo spazio
  per il biglietto), modulo voce, elenco tappe, modulo tappa.
- Rotte dentro il ramo `itinerary` di `router.dart`
  (es. `itinerary/items/new`, `itinerary/items/:itemId`, `itinerary/stops`,
  `itinerary/stops/new`, `itinerary/stops/:stopId`).
- Tutte le scritte nel file `app_it.arb`.

## Test
- Funzione delle sezioni: giorni vuoti, giorno di trasferimento, tappe sovrapposte,
  ritorno in una tappa, giorni senza tappa, voci fuori dalle date, ordinamento.
- Conversione minuti ↔ orario.
- Repository: crea, modifica, cancellazione morbida, stream filtrato per viaggio.
- Migrazione da 1 a 2 con un viaggio già presente.
- Widget: la riga mostra l'iconcina solo se c'è l'azione del biglietto e la tocca.
- Navigazione: dalla scheda Itinerario si crea una voce e la si vede nell'elenco.

## Scelte fatte da Claude (da verificare)
- **"Oggi"** (per posizionare l'elenco e per il giorno predefinito di una nuova voce)
  = la data del telefono, non quella del fuso del viaggio: il progetto non ha un
  pacchetto per i fusi orari e per ora non ne aggiungiamo. Durante il viaggio il
  telefono è comunque nel fuso del posto.
- Campo **luogo** aggiunto alla voce come testo libero.
- Nel **giorno di trasferimento** il giorno va sotto la città d'arrivo.
- **`stopId` tolto** dalle voci: la tappa si ricava dalle date.
- Test della migrazione con gli strumenti di `drift_dev` (già presente tra le
  dipendenze di sviluppo): `drift_dev schema dump` per salvare lo schema v1 e v2.

## Lasciato a chi costruisce
- Come realizzare "vai al giorno" e il posizionamento su oggi **senza nuovi pacchetti**;
  se un pacchetto si rivela necessario, va proposto e approvato prima.
- Se i moduli nascondono o no la barra in basso.
- Icone esatte e dettagli grafici, seguendo il tema esistente.
