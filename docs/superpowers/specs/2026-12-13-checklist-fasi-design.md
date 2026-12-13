# Checklist con due categorie fisse — design

Data: 13 dicembre 2026. Stato: approvato da Davide il 13 dicembre 2026 (comportamento);
le scelte tecniche sono di Claude e segnate come tali.

## Perché
Davide vuole che la checklist distingua le cose da fare **prima** del viaggio da quelle da fare
**durante**, e che la pagina Oggi gli ricordi ogni giorno, fino alla partenza, tutto quello che
manca alla preparazione. Le categorie libere (Da prenotare, Documenti, Vestiti, …) non servono
più: "più pulito e ordinato".

## Obiettivi
- Ogni viaggio ha **esattamente due categorie fisse**, in quest'ordine: **"Preparazione
  viaggio"** e **"Durante il viaggio"**. Non si creano, rinominano, cancellano né riordinano.
- In **Oggi**, prima della partenza, la sezione **"Preparazione viaggio"** mostra *tutte* le voci
  di preparazione non spuntate (anche senza data); dal primo giorno di viaggio non si vedono più
  in Oggi, anche se non spuntate.
- Le voci di **"Durante il viaggio"** compaiono in "Da fare oggi" quando scadono oggi o sono in
  ritardo (come adesso per tutte le voci).

## Non obiettivi
- Sottocategorie, etichette, colori.
- Spostare automaticamente le voci da una fase all'altra.

## Approcci considerati (scelta di Davide: B)
| | Cosa | Perché no / perché sì |
|---|---|---|
| A. Due livelli | Macro categoria → categorie libere → voci | Tiene la divisione per tipo, ma più complesso |
| **B. Solo due categorie** | Le categorie libere spariscono | **Scelto**: semplice e ordinato |
| C. Fase sulla voce | Categorie libere + interruttore Prima/Durante | La fase non si vede a colpo d'occhio |

### Come si realizza B (scelta di Claude)
Si **tiene la tabella `ChecklistCategories`** e le si aggiunge la colonna **`kind`**
(`preparation` | `during`, `textEnum`). Così restano invariati tutto ciò che già lavora per
categoria (sezioni, ordine "Per scadenza"/"Manuale" per categoria, pieghe, aggiunta veloce,
trascinamento) e gli ID delle voci. Il **nome mostrato** viene dall'ARB in base a `kind`, non
dalla colonna `name` (che resta per compatibilità e contiene il valore di `kind`).
Scartato: togliere la tabella e mettere la fase sulla voce (molto codice da riscrivere, nessun
vantaggio per l'utente).

## Il design

### Dati
- Schema **v7**: `ChecklistCategories.kind` (testo, non nullo).
- **Migrazione** (per i viaggi esistenti, una volta sola): per ogni viaggio
  1. crea le due categorie fisse (UUID nuovi, `position` 0 e 1, `sortMode` `due`);
  2. sposta **tutte** le voci non cancellate delle vecchie categorie in "Preparazione viaggio",
     nell'ordine di prima (posizione della vecchia categoria, poi `position` della voce),
     rinumerando `position` da 0; aggiorna `updatedAt`;
  3. segna le vecchie categorie come cancellate (`deletedAt`, cancellazione morbida).
  Le voci già cancellate restano dove sono. Documenti collegati alle voci: invariati (l'ID della
  voce non cambia).
  *Modifica dopo la revisione:* se almeno una vecchia categoria del viaggio era in ordine
  manuale, "Preparazione viaggio" nasce con `sortMode` `manual` (altrimenti `due`).
- **Nuovo viaggio**: il repository crea le due categorie fisse (non più i 6 nomi dell'ARB).
- `ChecklistRepository.ensureFixedCategories(tripId)`: crea quelle che mancano (idempotente);
  la usa la creazione del viaggio, e la Checklist la chiama all'apertura come rete di sicurezza.
- Si tolgono `createCategory` pubblica, `renameCategory`, `deleteCategory`,
  `reorderCategories` e i testi delle 6 categorie predefinite.

### Checklist
- Due sezioni, sempre presenti anche se vuote (con l'aggiunta veloce), intestazione con il nome
  fisso e il contatore "3/8".
- Restano: aggiunta veloce, spunta con Annulla/Allega, swipe, "Completate", piega della categoria,
  "Per scadenza"/"Manuale" per categoria, trascinamento (anche da una categoria all'altra, se già
  permesso oggi), graffetta.
- Spariscono: "Nuova categoria", "Rinomina", "Elimina categoria", la pagina "Riordina categorie" e
  la sua rotta.
- Modulo della voce: il campo categoria diventa una scelta fra le due (stesso componente o due
  `SegmentedButton`/`ChoiceChip`, a scelta del builder secondo le linee guida).

### Oggi
- Nuova sezione **"Preparazione viaggio"** solo quando la fase è `before`: tutte le voci di
  preparazione non spuntate; ordine: in ritardo (⚠, dalla più vecchia), poi con scadenza
  (crescente), poi senza data (ordine della Checklist). Stessa riga di "Da fare oggi" (cerchio,
  barra con Allega/Annulla, graffetta, tocco → modulo).
- **"Da fare oggi"**: solo voci di "Durante il viaggio" non spuntate con scadenza oggi o
  passata, in ogni fase.
- Durante e dopo il viaggio le voci di preparazione non compaiono in Oggi.
- La pagina vuota (`isEmpty`) tiene conto anche della nuova sezione.

## Lasciato al builder
- Componente per la scelta della categoria nel modulo.
- Nomi dei campi nuovi di `TodayView` e dei testi ARB.

## Test da prevedere
- Migrazione v6→v7 con dati: due viaggi, più categorie, voci attive/fatte/cancellate, documenti
  collegati → due categorie fisse per viaggio, voci in Preparazione nell'ordine giusto, vecchie
  categorie cancellate, voci cancellate invariate.
- `ensureFixedCategories` idempotente; nuovo viaggio con due categorie.
- Checklist: niente menu di categoria; modulo con la scelta fra due.
- `buildTodayView`: preparazione prima della partenza (anche senza data, ordine), sparisce dal
  primo giorno; "Da fare oggi" solo con le voci di Durante.
