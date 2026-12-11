# Checklist del viaggio — design

## Perché
Davide vuole usare la scheda **Checklist** di ogni viaggio per due cose:
- gli **oggetti da portare in valigia** (passaporto, adattatore prese, JR Pass…);
- le **attività da fare prima di partire** (prenotare il ryokan, cambiare gli yen,
  fare l'assicurazione…), dove conta la scadenza.

Oggi la scheda è un segnaposto (`lib/features/checklist/ui/checklist_screen.dart`) e
`lib/features/checklist/data/` è vuota.

## Obiettivi
- Voci raggruppate in **categorie libere**, proprie di ogni viaggio: si creano,
  rinominano, riordinano e cancellano.
- Ogni viaggio nuovo parte con **categorie già pronte ma vuote**, con i nomi nella
  lingua dell'app.
- Ogni voce: titolo, categoria, **scadenza facoltativa** (in qualsiasi categoria),
  spunta "fatto".
- Colpo d'occhio: conteggio "fatte/totali" per categoria e in totale; scadenze passate
  e non fatte in evidenza.

## Non obiettivi (per ora)
- **Chi se ne occupa:** il campo `assigneeId` esiste nel database ma non si mostra
  (i partecipanti `Member` arrivano con Firebase, passo 5 del piano).
- **Copia da un altro viaggio** (categorie e voci, tutte non spuntate): passo
  successivo, quando ci saranno viaggi salvati da cui copiare.
- Promemoria/notifiche sulle scadenze, quantità ("3 magliette"), note sulle voci,
  riordino manuale delle singole voci.

## Anti-obiettivi
- Categorie che ricompaiono da sole dopo che l'utente le ha cancellate.
- Perdere voci senza conferma (cancellare una categoria piena chiede sempre conferma).
- Nomi delle categorie pronte scritti nel codice invece che nei file di traduzione.

## Approcci considerati
### Come raggruppare le voci
- **A. Due sezioni fisse** "Prima di partire" e "Valigia": semplice, ma rigido.
- **B. Due schede in alto:** non si vede tutto insieme.
- **C. Categorie libere — scelto da Davide.** La più flessibile; adatta a liste lunghe.

### Dove salvare le categorie
- **Tabella a sé `ChecklistCategories` — scelto (unica strada sensata).** Permette
  categorie vuote (servono per quelle pronte) e rinominare senza toccare le voci.
- Categoria come testo dentro ogni voce: scartato, niente categorie vuote e
  rinominare vorrebbe dire riscrivere tutte le voci.

### Da dove parte la checklist di un viaggio nuovo
- Vuota; **con categorie pronte ma vuote — scelto da Davide**; copiata da un altro
  viaggio (rimandata, vedi Non obiettivi).

## Dati
Regole di `CLAUDE.md`: ID UUID v4, `createdAt`/`updatedAt` UTC, `deletedAt` per la
cancellazione morbida (mixin `SyncColumns`), l'interfaccia legge solo dal database locale.

- **`ChecklistCategories`**: id, tripId, name, position (intero, ordine nella pagina).
- **`ChecklistItems`**: id, tripId, categoryId, title, dueDate? (data di calendario,
  mezzanotte UTC come le date dell'Itinerario), assigneeId? (sempre null per ora),
  done (bool), completedAt? (UTC, quando è stata spuntata; utile alla sincronizzazione).
- Il modello in `CLAUDE.md` va aggiornato: `ChecklistItem` ottiene `categoryId` e si
  aggiunge `ChecklistCategory`.
- **schemaVersion 2 → 3:** crea le due tabelle e aggiunge le categorie pronte (in
  italiano) a ogni viaggio esistente non cancellato. È l'unico posto dove i nomi sono
  scritti nel codice (la migrazione non ha accesso alle traduzioni): un commento lo
  spiega. ID e date con gli stessi aiuti del resto del database (`newId`, `nowUtc`).
- **Cancellare un viaggio** non cancella categorie e voci, come già succede per tappe e
  voci dell'Itinerario: tutte le letture filtrano per `tripId`, e un viaggio cancellato
  non si apre più.
- **`position`:** una categoria nuova va in fondo (massimo + 1); "Ordina categorie"
  riscrive tutte le posizioni da 0; dopo una cancellazione restano i buchi (l'ordine
  non cambia).
- **Cancellare una categoria** imposta `deletedAt` e `updatedAt` della categoria e
  delle sue voci allo stesso istante.
- **`completedAt`:** si imposta quando si spunta, torna null quando si toglie la spunta,
  non cambia se si modifica il testo di una voce già fatta.

## Categorie pronte
In quest'ordine, con i nomi presi dal file ARB della lingua dell'app (oggi solo
italiano): **Da prenotare, Documenti, Vestiti, Igiene, Elettronica, Varie**.
- Si creano **insieme al viaggio**, nella stessa transazione di `createTrip` (viaggio e
  categorie si salvano tutti o nessuno). I nomi arrivano dall'interfaccia come lista di
  stringhe: il repository non conosce la lingua. `createTrip` riceve un parametro
  **obbligatorio** con i nomi (una lista vuota è permessa, per esempio nei test), così
  nessun chiamante se lo dimentica; il modulo "Nuovo viaggio"
  (`trip_form_screen.dart`) lo riempie con le sei stringhe ARB.
- Una volta salvati sono dati dell'utente: se cambia la lingua del telefono, non
  cambiano.
- Quando l'app avrà l'inglese basterà tradurre le sei chiavi nel file ARB inglese.

## La pagina Checklist
```
 Checklist                          3/12  ⋮
 ── Da prenotare ───────────── 1/3  ⋮
 ☐ Ryokan Kyoto        entro 10 gen ⚠
 ☐ Cambiare yen        entro 20 gen
 ☑ Assicurazione viaggio     (grigia)
 ── Documenti ──────────────── 0/0  ⋮
   Nessuna voce
                                  [ + ]
```
- **In alto:** totale "fatte/totali"; menu ⋮ con **Nuova categoria** e
  **Ordina categorie**.
- **Categorie** nell'ordine di `position`, ognuna con "fatte/totali" e menu ⋮:
  **Aggiungi voce qui**, **Rinomina**, **Cancella**. Una categoria vuota mostra
  "Nessuna voce".
- **Ordine delle voci in una categoria:** prima le non fatte con scadenza (dalla più
  vicina), poi le non fatte senza scadenza (in ordine di creazione), in fondo le fatte
  (in ordine di creazione).
- **Spunta:** tocco sulla casella; la voce fatta diventa grigia e barrata e scende in
  fondo alla categoria.
- **Scadenza passata e voce non fatta:** data in rosso con ⚠. "Passata" = la data di
  calendario della scadenza è prima di oggi, dove "oggi" è la data di calendario del
  telefono (le attività prima di partire si fanno a casa), convertita con
  `calendarDateUtc` e letta da `clockProvider` per i test. La scadenza del giorno
  stesso non è passata.
- **Pulsante +:** modulo nuova voce (titolo, categoria preselezionata sulla prima,
  scadenza facoltativa). "Aggiungi voce qui" apre lo stesso modulo con quella categoria.
  Il campo categoria è un menu a tendina, anche in modifica: si può spostare una voce
  in un'altra categoria, dove prende il posto che le spetta per scadenza e creazione.
- **Tocco sul testo di una voce:** stesso modulo in modifica, con **Elimina**.
- **Cancella categoria:** se ha voci, conferma "Cancellare «Vestiti» e le sue 5 voci?";
  poi cancellazione morbida della categoria e delle sue voci. Se è vuota, si cancella
  senza conferma.
- **Ordina categorie:** pagina o foglio con le categorie trascinabili; salva le
  nuove `position`.
- **Nessuna categoria** (l'utente le ha cancellate tutte): messaggio con il pulsante
  "Nuova categoria"; il **+** delle voci chiede prima di creare una categoria.

## Regole
- Titolo voce e nome categoria obbligatori, con la lunghezza massima controllata dal
  validatore comune (`textValidator`, `lib/core/widgets/text_validation.dart`).
- Due categorie con lo stesso nome sono permesse (scelta di Claude: non vale un errore).
- Errori di salvataggio mostrati con `showSaveError`, come negli altri moduli.

## Test
- **Repository:** creazione del viaggio con le categorie pronte (ordine e nomi);
  aggiungere/modificare/spuntare/cancellare voci (`updatedAt`, `completedAt`);
  cancellare una categoria cancella le sue voci; riordino delle categorie.
- **Migrazione 2 → 3:** un viaggio esistente riceve le categorie pronte; uno cancellato
  no.
- **Logica pura:** ordine delle voci in una categoria, conteggi, "scadenza passata".
- **Widget:** pagina con categorie e voci, spunta, modulo nuova voce e modifica,
  conferma di cancellazione categoria, pagina vuota.

## Scelte fatte da Claude (da verificare)
- "Scadenza passata" calcolata sulla data del telefono, non sul fuso del viaggio.
- Nomi di categoria duplicati permessi.
- Campo `completedAt` in più rispetto al modello di `CLAUDE.md`.
- Migrazione: categorie pronte in italiano per i viaggi già esistenti (la migrazione non
  ha accesso alla lingua del telefono).
- Cancellare un viaggio non cancella categorie e voci (come per l'Itinerario).
- Le voci si possono spostare di categoria dal modulo di modifica.

## Lasciato a chi costruisce
- Se "Ordina categorie" è una pagina o un foglio dal basso.
- Nomi esatti di file, classi, provider e chiavi ARB, nel rispetto della struttura del
  progetto.
