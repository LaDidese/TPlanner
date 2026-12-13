# Documenti nella Checklist — design

## Perché
Davide prepara il viaggio con la Checklist (es. "Prenotare i biglietti aerei" nella categoria
"Da prenotare"). Quando prenota e **spunta** la voce, ha appena ricevuto il biglietto (PDF per
mail o screenshot) e vuole **caricarlo lì**, senza passare da Altro → Documenti. Dopo, dalla
voce spuntata vuole ritrovare il documento.

Si appoggia su: Checklist con meccaniche ToDo (spec `2026-12-11-checklist-design.md`) e
Documenti offline (spec `2026-12-12-documenti-design.md`, ramo `documenti`).

## Obiettivi
- Dopo la spunta, la barra in basso propone **"Allega"** oltre ad "Annulla".
- Un documento può essere collegato a **una voce della checklist** (oltre che, facoltativamente,
  a una voce dell'itinerario).
- La riga della checklist mostra una **graffetta** se la voce ha documenti: uno → si apre;
  più → si sceglie.
- Il modulo della voce di checklist ha la sezione **"Documenti"** (Allega, Scollega).

## Non obiettivi
- Chiedere con un riquadro bloccante a ogni spunta (scartato: fastidioso con la valigia).
- Interruttore per categoria "chiedi un documento" (scartato per ora).
- Un documento su più voci della checklist.
- Mostrare i documenti nella schermata "Oggi" (arriverà con "Oggi").

## Anti-obiettivi
- Interrompere la spunta veloce della valigia (nessuna domanda che blocca).
- Perdere il collegamento con un Annulla dopo la cancellazione della voce.

## Approcci considerati
### Quando proporre il documento
- A. Domanda a ogni spunta: semplice ma fastidiosa.
- **B. "Allega" nella barra dopo la spunta — scelto da Davide.** Non blocca, sparisce da sola.
- C. Domanda solo nelle categorie con un interruttore: più preciso, più impostazioni e lavoro.

### Come ricordare il legame
- **1. Campo `checklistItemId` nel documento — scelto da Davide.** Stesso schema di `itemId`.
- 2. Tabella ponte molti-a-molti: più flessibile, nessun caso reale che la richieda.

## Dati
- `Documents.checklistItemId?` (testo, nullable). Nuova versione dello schema con migrazione che
  aggiunge solo la colonna (nessun dato da convertire).
- `CLAUDE.md`, modello `Document`: aggiungere `checklistItemId?`.
- Spuntare o togliere la spunta **non** cambia i documenti.
- **Cancellare una voce della checklist** (swipe o modulo): il documento **resta collegato** nel
  database (la voce è solo segnata come cancellata); l'interfaccia tratta come "non collegato"
  un documento che punta a una voce cancellata. Così "Annulla" (ripristino della voce) riporta
  anche il collegamento senza scritture in più. Stesso trattamento quando si cancella la
  categoria (le sue voci sono cancellate).
  - Scelta di Claude: diversa dall'itinerario (dove la cancellazione scollega), perché qui la
    cancellazione ha Annulla.

## Interfaccia
### Barra dopo la spunta
- "«titolo» completata" con due azioni: **Allega** e **Annulla**; dura come oggi (circa 4 s).
- **Allega** → scelta "Da File" / "Da Foto" (lo stesso foglio dei documenti) → modulo del
  documento con la voce di checklist già collegata; lì si può scegliere anche la voce
  dell'itinerario.
- Compare solo quando si **spunta** (non quando si toglie la spunta).

### Riga della checklist
- Graffetta (stessa icona/aspetto del pulsante biglietto dell'itinerario, adattata alla riga) se
  la voce ha almeno un documento non cancellato: uno → visualizzatore; più → foglio di scelta.
- Anche sulle voci completate (nel gruppo "Completate").
- La graffetta non interferisce con swipe, trascinamento e tocco sul cerchio.

### Modulo della voce di checklist (voce già salvata)
- Sezione "Documenti" come nel modulo della voce dell'itinerario: elenco dei collegati (tocco →
  visualizzatore, "Scollega"), "Allega documento" → Da File / Da Foto / Già nel viaggio.
- Nel modulo di una voce nuova la sezione non c'è (come per l'itinerario).

### Modulo e elenco dei documenti
- Modulo: il collegamento alla checklist si vede come testo ("Checklist · Biglietti aerei") con
  la possibilità di toglierlo; non serve un menu per sceglierlo (si collega dalla checklist).
- Altro → Documenti: sottotitolo della voce dell'itinerario se c'è; altrimenti
  "Checklist · titolo" se collegato alla checklist.

### Navigazione
- Visualizzatore e modulo del documento aperti dalla Checklist restano nella scheda Checklist
  (come fatto per l'Itinerario: rotte sotto `checklist/documents/...` sul navigatore principale).

## Lasciato a chi costruisce
- Come costruire la barra con due azioni (SnackBar con contenuto proprio o altro), purché
  accessibile e coerente con le linee guida.
- Il provider per sapere quali voci hanno documenti senza una query per riga.
- Testi esatti in `app_it.arb`.

## Aggiornamento del 13 dicembre 2026 — scegliere la voce della checklist dal documento
Richiesta di Davide dopo la prova: dal modulo del documento si deve poter **collegare il
documento a una voce della checklist già esistente**, oppure a nessuna.
- Nel modulo, sotto "Voce dell'itinerario", un menu **"Voce della checklist"**: "Nessuna" più
  tutte le voci (non cancellate) del viaggio raggruppate per categoria (intestazioni non
  selezionabili, nell'ordine delle categorie e delle voci della pagina Checklist); le voci
  spuntate hanno un segno ✓.
- La scelta vale **al Salva** (come il menu dell'itinerario), sia per i documenti nuovi sia
  per quelli esistenti. Sostituisce la riga "Checklist · titolo" con "Scollega" immediato.
- Documento nuovo da Altro → Documenti: "Nessuna". Da "Allega" nella checklist: la voce già
  scelta.
- Un documento ha al massimo una voce della checklist (invariato).
- Voce collegata poi cancellata: il menu mostra "Nessuna" (la voce non c'è più tra le scelte);
  salvando senza toccare il menu il collegamento nel database resta com'è (così l'Annulla della
  checklist continua a funzionare). Scelta di Claude.
