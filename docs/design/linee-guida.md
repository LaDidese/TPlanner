# TPlanner — Linee guida di design

Ricavate dal mock Material Design 3
(https://claude.ai/artifact/M21zAksmWRhxnYkC8KCJyk). Valgono per ogni nuova
schermata. Quando il codice e queste linee guida non coincidono, si sistema il
codice o si aggiorna questo file, mai "a occhio" in una sola schermata.

## 1. Principi

1. **Prima e durante.** Ogni schermata deve servire sia a chi prepara il viaggio
   sia a chi lo sta vivendo con il telefono in una mano. Durante il viaggio conta
   quello che succede *adesso*: va in alto, è grande e si raggiunge con un tocco.
2. **Calma e leggibile.** Sfondi chiari, un solo colore d'accento (blu petrolio),
   niente sfumature né decorazioni. Il colore indica una gerarchia, non decora.
3. **Generica.** Niente riferimenti a un viaggio o a un paese specifico in testi,
   icone o colori.
4. **Un'azione principale per schermata.** È il FAB esteso ("Nuovo viaggio",
   "Nuova voce", "Nuova tappa", "Nuova spesa"). Le altre azioni sono pulsanti di
   testo o icone.

## 2. Colore

Tutti i colori si prendono dal `ColorScheme` di Material 3, generato dal seme
`#2E6B8A` (blu petrolio) in `lib/app/theme.dart`. **Mai colori esadecimali nei
widget**: si usa il ruolo, così il tema scuro funziona da solo.

| Uso | Ruolo M3 | Esempio nel mock |
|---|---|---|
| Sfondo pagina | `surface` | tutte le schermate |
| Card piena, barra in basso | `surfaceContainer` / `surfaceContainerHigh` | card del viaggio, NavigationBar |
| Riquadro "Dopo", copertura tappe | `surfaceContainerLow` | Oggi, Tappe |
| Elemento in evidenza (Adesso, totale spese, FAB) | `primaryContainer` / `onPrimaryContainer` | card "Adesso", FAB |
| Pulsante pieno | `primary` / `onPrimary` | "Apri il biglietto", "Salva" |
| Intestazione tappa, chip selezionato, indicatore della scheda attiva, pulsante biglietto | `secondaryContainer` / `onSecondaryContainer` | "Tokyo", pulsante 🎫 |
| Intestazioni di giorno e di sezione ("In arrivo") | `primary` | "sab 25 dic · Giorno 1" |
| Testo secondario (luogo, date) | `onSurfaceVariant` | "Shinjuku" |
| Bordi delle card con bordo e dei campi | `outlineVariant` / `outline` | card "Toscana" |
| Accento raro (icona di un viaggio, checklist) | `tertiaryContainer` | quadrato viola |
| Saldo negativo, scadenza passata | `error` (soltanto per i soldi in rosso e le scadenze della checklist passate, sempre con un segno o un'icona) | "− € 18,40", "⚠ entro 10 gen" |

## 3. Tipografia

Si usa la scala tipografica di M3 (`Theme.of(context).textTheme`), senza
dimensioni scritte a mano. Su iOS il font è quello di sistema (San Francisco);
sul mock Roboto.

| Elemento | Stile |
|---|---|
| Titolo grande della pagina iniziale ("I miei viaggi") | `headlineMedium` |
| Titolo nella barra in alto | `titleLarge` |
| Nome del viaggio nella card in evidenza | `titleLarge` |
| Nome di tappa, titolo di card | `titleMedium` |
| Intestazione di giorno o di sezione | `titleSmall`, colore `primary` |
| Titolo di una voce | `bodyLarge` |
| Luogo, date, testi secondari | `bodyMedium`, colore `onSurfaceVariant` |
| Etichette piccole ("Da fare in giornata") | `labelMedium`, colore `onSurfaceVariant` |
| Orari e importi | `labelLarge` / `bodyLarge` con **cifre tabulari** (`FontFeature.tabularFigures()`), così si allineano in colonna |

## 4. Forme e spazi

- **Griglia da 4 px.** Margini laterali della pagina: 16. Spazio tra card: 12.
  Spazio tra campi di un modulo: 24 (16 tra campo e testo d'aiuto).
- **Raggi degli angoli** (`AppShapes` in `theme.dart`):
  - 8: chip ed etichette piccole;
  - 12: card normali, riquadri informativi e icone in un quadrato;
  - 16: card in evidenza (Adesso, totale spese) e FAB;
  - 28: finestre di dialogo e fogli dal basso;
  - pillola (metà dell'altezza): pulsanti e indicatore della scheda attiva.
- **Righe degli elenchi:** almeno 56 px di altezza; 72 se hanno due righe di
  testo e un'icona o un numero a sinistra.
- **Area di tocco** di ogni elemento cliccabile: almeno 48×48 px (minimo iOS 44).
- Il contenuto che scorre lascia **96 px liberi in fondo**, così il FAB non copre
  l'ultima riga.

## 5. Icone

- Icone Material **contornate** (`*_outlined`) di norma. La versione piena solo
  per la scheda selezionata della barra in basso.
- Dimensioni: 24 nelle barre, 20 nelle righe degli elenchi, 18 dentro i pulsanti.
- Ogni tipo di voce ha la sua icona (`itemKindIcon`): attività → `local_activity`,
  trasporto → `directions_transit`, pernottamento → `hotel`.
- Il biglietto è sempre `confirmation_number_outlined`; i documenti allegati a
  una voce della checklist sono `attach_file` (graffetta).
- Niente emoji nell'interfaccia.

## 6. Componenti

### Barra in alto (dentro un viaggio)
Freccia indietro verso "I miei viaggi" + **nome del viaggio** (`titleLarge`) con
la **destinazione sotto** (`bodySmall`, `onSurfaceVariant`). Nessuna ombra:
quando il contenuto scorre sotto, la barra prende il colore `surfaceContainer`
(comportamento predefinito di M3).

### Barra in basso
`NavigationBar` con cinque schede: Oggi · Itinerario · Checklist · Spese · Altro.
Etichette sempre visibili.

### Pagina iniziale
- Titolo grande "I miei viaggi" sotto la barra (`SliverAppBar.large`).
- Sezioni **"In arrivo"** (anche i viaggi in corso) e **"Passati"**, con
  intestazione `titleSmall` in `primary`.
- Il **primo viaggio in arrivo o in corso** è una **card in evidenza**: piena
  (`surfaceContainerHighest`), raggio 12, spazio per la copertina in alto
  (`primaryContainer` finché non c'è una foto), nome in `titleLarge`, etichetta a
  destra ("In corso", "Fra 17 giorni", "Domani"), destinazione, date e durata.
- Gli altri viaggi sono **card con bordo**: icona in un quadrato da 56 px
  (raggio 12, `tertiaryContainer`), nome, "destinazione · date", freccia a destra.
- I viaggi passati usano un quadrato grigio (`surfaceContainerHighest`) e testo
  secondario.

### Itinerario: elenco dei giorni
- Un elenco di **card, una per giorno**, distanziate di 10 px, raggruppate per
  tappa. Si sceglie un giorno toccando la sua card.
- **Intestazione del gruppo:** pallino col colore della tappa (`stopColor`:
  `primary`, `secondary`, `tertiary` a rotazione, uguale alla barra della
  copertura), nome in `titleSmall`, sotto "date · N notti" in `bodySmall`, matita
  a destra. Toccandola si modifica la tappa. "Senza tappa" ha il pallino grigio e
  niente matita.
- **Card del giorno** (`DayCard`): con bordo `outlineVariant`, raggio 16, sfondo
  `surfaceContainerLowest`. A sinistra il **riquadro data** 52×60 (giorno della
  settimana, numero, mese). A destra "Giorno N" in `titleMedium`, il conteggio
  "3 voci" in `labelMedium`, l'**anteprima delle prime 2 voci** (orario + titolo
  su una riga) e "+N altre" in `primary`. Senza voci: "Nessun programma".
- **Oggi:** bordo `primary` da 2 px, riquadro data pieno `primary`, etichetta
  "Oggi". All'apertura la pagina scorre fino a oggi; il pulsante "Vai a oggi"
  compare solo durante il viaggio. L'icona calendario **Vai al giorno** c'è
  sempre: apre un calendario limitato alle date del viaggio e scorre fino al
  giorno scelto.
  Il **mappamondo** (tooltip "Mappa del viaggio") apre la mappa a schermo
  intero con tutte le tappe; la barra usa pulsanti compatti e "Vai a oggi" si
  accorcia con "…" se manca spazio.
- **Orari:** cifre a larghezza fissa; la colonna è larga quanto "00:00" misurato
  con il carattere e la dimensione del testo del telefono, mai un numero fisso.

### Itinerario: dettaglio del giorno
- Barra in alto: "Lun 27 dic" e, sotto, "Giorno 3 di 14 · Tokyo"; a destra
  l'etichetta "Oggi" se serve.
- Sotto la barra, la riga per cambiare giorno: "‹ dom 26 dic", i **puntini**
  (uno per giorno, quello attuale allungato; oltre 15 giorni diventa "3/40"),
  "mar 28 dic ›". Si cambia giorno anche **trascinando di lato**.
- In cima alla pagina la card della tappa (`secondaryContainer`), poi le voci
  come **card separate** (`surfaceContainerLow`, raggio 12, 8 px tra l'una e
  l'altra), "Da fare in giornata" e, se il giorno è vuoto, lo stato vuoto.
- "Nuova voce" preseleziona il giorno. Moduli e tappe si aprono **sopra** il
  dettaglio e, chiusi, tornano lì.

### Riga di una voce
Si usa nel dettaglio del giorno. Colonna orario larga 48 (cifre tabulari) oppure cerchietto vuoto per "da fare in
giornata", icona del tipo in `primary`, titolo e luogo. A destra, solo se c'è un
biglietto: **pulsante tonale rotondo** da 40 px (`IconButton.filledTonal`) con
l'icona del biglietto e il tooltip "Apri il biglietto". C'è quando la voce ha
almeno un documento collegato: con uno lo apre subito, con più apre un foglio in
basso con i documenti (icona del tipo, titolo, "PDF"/"Immagine") per scegliere.

### FAB
Sempre **esteso** (icona + testo), `primaryContainer`, raggio 16, in basso a
destra, 16 px sopra la barra in basso.

### Moduli
- Si aprono a tutto schermo, con la **X** a sinistra (chiudi senza salvare) e
  **"Salva"** a destra nella barra.
- Campi **contornati** (`OutlineInputBorder`), con l'etichetta sempre presente.
- Il tipo di voce si sceglie con un `SegmentedButton` a tre segmenti.
- Il campo opzionale ha una **X** per svuotarlo (es. orario).
- In fondo c'è un `FilledButton` "Salva" a tutta larghezza e, se si sta
  modificando, un `TextButton` "Elimina" in `error`. Prima di eliminare si chiede
  conferma con un `AlertDialog`.
- Nel modulo di una voce già salvata, prima di "Salva", la sezione **Documenti**:
  etichetta `labelLarge`, una riga per documento collegato (icona del tipo,
  titolo; tocco → visualizzatore; a destra `IconButton` "Scollega" con
  `link_off`) e il `TextButton` "Allega documento" con la graffetta, che apre il
  foglio "Da File" / "Da Foto" / "Già nel viaggio". Collegare e scollegare valgono
  subito, senza "Salva". Nel modulo di una voce nuova la sezione non c'è.

### Altro → Documenti
- Elenco di righe (`ListTile`): icona del tipo a sinistra, titolo e, se il
  documento è collegato a una voce, sottotitolo "Giorno 2 · Treno" (stesso
  formato nel foglio "Già nel viaggio"). Se non è collegato all'itinerario ma a
  una voce della checklist ancora viva, il sottotitolo è "Checklist · titolo"
  (il collegamento all'itinerario vince).
- FAB **esteso** "Aggiungi documento" in basso a destra (c'è solo se l'elenco
  non è vuoto, con 96 px di spazio in fondo alla lista).
- Stato vuoto: icona grande, frase in `onSurfaceVariant` e `FilledButton` con
  lo stesso comando.

### Modulo del documento
- Titolo, menu "Voce collegata" (voce dell'itinerario) e sotto il menu
  "Voce della checklist", costruito allo stesso modo (`isExpanded`, testi su una
  riga con i puntini): "Nessuna" e poi le voci del viaggio raggruppate per
  categoria, con intestazioni non selezionabili (`titleSmall` in `primary`),
  nell'ordine della pagina Checklist (prima le da fare, poi le fatte). Le voci
  fatte hanno a destra l'icona `done` (18 px, `primary`). Nel campo chiuso
  c'è solo il titolo della voce.
- La scelta vale al Salva, sia per i documenti nuovi sia in modifica. Da
  Altro → Documenti il menu parte da "Nessuna"; da "Allega" nella checklist
  dalla voce di partenza. Una voce collegata e poi cancellata si vede come
  "Nessuna"; se non si tocca il menu, salvando il collegamento nel database
  resta com'è.

### Visualizzatore di documenti
- A tutto schermo: immagine con zoom (`InteractiveViewer`) o PDF a pagine. Nella
  barra, a destra, "Mostra QR" (`qr_code_2`; da attivo l'icona selezionata
  `brightness_high`, luminosità al massimo) e "Modifica" (`edit_outlined`).
  La luminosità torna normale con un secondo tocco, uscendo, in background e
  prima di aprire il modulo o i selettori di file.
- File non apribile (mancante, rovinato o protetto da password): icona
  `broken_image_outlined`, "Impossibile aprire il file", `FilledButton`
  "Sostituisci file" e `TextButton` "Elimina" in `error`; il pulsante QR sparisce.

### Elenco delle tappe
- In cima un riquadro (`surfaceContainerLow`, raggio 16) con la **barra della
  copertura**: un segmento per tappa, largo quanto le sue notti, e i giorni
  scoperti in grigio. Sotto, una frase che dice se tutti i giorni hanno una tappa.
- Poi le tappe in righe da 72 px: **numero** in un cerchio
  `secondaryContainer`, nome, "date · N notti", freccia.

### Checklist
- Due categorie **fisse**, sempre in quest'ordine e sempre visibili anche se
  vuote: **"Preparazione viaggio"** e **"Durante il viaggio"** (nome dalle
  traduzioni in base a `kind`, con `checklistCategoryLabel`). Non si creano,
  rinominano, cancellano né riordinano; la Checklist crea quelle che mancano
  all'apertura (una volta per viaggio).
- In cima una riga alta 48 con "Checklist" e il totale "fatte/totali" (cifre
  tabulari); niente menu.
- Una sezione per categoria: freccia (▾ aperta, ▸ chiusa) e nome in
  `titleSmall` `primary`, "fatte/totali" in `labelMedium` e menu ⋮
  (**Aggiungi voce qui**; sotto una linea, **Ordina per scadenza** /
  **Ordine manuale** con la spunta sul modo attuale). Dopo il nome, in
  piccolo (`labelSmall`, `onSurfaceVariant`), "· per scadenza" o
  "· manuale".
  Un tocco sul nome chiude o apre la categoria; da chiusa i conteggi restano.
  Una categoria vuota mostra "Nessuna voce".
- Voce: **cerchio** a sinistra (`radio_button_unchecked` / `check_circle`, in
  `primary`, breve animazione e vibrazione leggera), titolo, sotto
  "entro 10 gen". Scadenza passata: data in `error` con `warning_amber`.
- Le voci fatte stanno in fondo alla categoria nel gruppo **"Completate (N)"**
  (`labelLarge`, `onSurfaceVariant`), chiuso all'inizio; dentro, titolo grigio
  (`onSurfaceVariant`) e barrato.
- **Swipe** su una voce: verso destra spunta o toglie la spunta (sfondo
  `primary`, icona `onPrimary`), verso sinistra elimina subito (sfondo `error`,
  cestino `onError`). Niente conferma: c'è Annulla.
- **Trascinare:** pressione lunga su una voce da fare (vibrazione leggera); la
  copia segue il dito con ombra (elevazione 6, `surfaceContainerHigh`), al suo
  posto resta la riga sbiadita. Nelle categorie manuali la voce ha a destra la
  maniglia `drag_handle` (`onSurfaceVariant`, solo un segno) e una linea
  `primary` da 2 px indica dove andrà. Lasciata su una categoria (anche
  sull'intestazione, chiusa o vuota) va in fondo: la categoria si colora di
  `primaryContainer` mentre ci si passa sopra. Nelle categorie per scadenza
  non si riordina: si cambia solo categoria. Le voci fatte non si trascinano.
  Vicino al bordo la lista scorre da sola.
- **Graffetta:** una voce con documenti (anche tra le Completate) ha a destra,
  prima dell'eventuale maniglia, lo stesso pulsante tonale rotondo del
  biglietto dell'itinerario con `attach_file` e il tooltip "Documenti
  allegati": un documento → visualizzatore, più → foglio di scelta. Il
  suggerimento non si apre con la pressione lunga, che resta al trascinamento;
  anche lo swipe partito dalla graffetta muove la riga. Le pagine dei documenti
  si aprono sopra la scheda Checklist (indietro si torna lì).
- Nel modulo della voce la categoria si sceglie con due `ChoiceChip` in un
  `Wrap` sotto l'etichetta "Categoria" (`bodySmall`, `onSurfaceVariant`): a
  320 pt con il testo grande vanno a capo invece di tagliare i nomi (un
  `SegmentedButton` li taglierebbe). Cambiando categoria la voce va in fondo
  alla nuova.
- Nel modulo di una voce già salvata c'è la sezione **Documenti** come
  nell'itinerario (Scollega, "Allega documento" → Da File / Da Foto / Già nel
  viaggio).
- Lo stato aperto/chiuso di categorie e "Completate" resta finché l'app è
  aperta (anche uscendo dal viaggio e rientrando), ma non si salva.
- FAB "Nuova voce": apre il modulo su "Preparazione viaggio".

### Barra con Annulla
Dopo un'azione che si può annullare (voce spuntata, voce eliminata) compare in
basso una `SnackBar` "«titolo» completata" / "«titolo» eliminata" con l'azione
**Annulla**, per 4 secondi (`persist: false`: con un'azione altrimenti
resterebbe). Una barra nuova sostituisce la precedente (`hideCurrentSnackBar`).
Dopo una **spunta** la barra ha due azioni, **Allega** e **Annulla**: sono
`TextButton` nel contenuto della barra (colore `inversePrimary`, come
`SnackBarAction`); Allega chiude la barra e apre Da File / Da Foto, poi il
modulo del documento con la voce già collegata (quella della barra toccata).
Togliere la spunta non mostra la barra.

### Oggi
Una sola pagina (`SingleChildScrollView`, margini 16 ai lati, 8 in alto e tra i blocchi), dall'alto:
- **Intestazione**: riga piccola "mer 18 mar · Giorno 4 di 14" (`bodyMedium`,
  `onSurfaceVariant`) e, sotto, la tappa di oggi o il titolo del viaggio
  (`headlineSmall`). Prima del viaggio "Mancano N giorni" / "Manca 1 giorno",
  dopo "Viaggio concluso", al posto di "Giorno N di M".
- **Radar** della pioggia (card con bordo, raggio 16) centrato sulla tappa del
  giorno (prima del viaggio la prima, dopo l'ultima), animato, con "Apri in
  Windy". La mappa è alta 200 (su un iPhone SE con testo normale Adesso resta
  visibile senza scorrere); 140 con testo grande (scala > 1,3) o con uno
  schermo più basso di un iPhone SE (meno di 667 punti).
  "Apri in Windy" sta sulla riga di ▶/⏸ e della barra di avanzamento; con
  schermo stretto (< 360) o testo grande va su una riga sua. Margini tra i
  blocchi di Oggi: 8 (16 ai lati), card Adesso con 12 sopra e sotto.
  Tappa senza posizione: "Aggiungi la posizione della tappa" (apre la tappa).
  Nessuna tappa: niente radar.
- **Card Adesso / Prossimo**: card in evidenza `primaryContainer`, raggio 16:
  etichetta "ADESSO · 10:00" (o "PROSSIMO · 10:00" prima della prima voce),
  titolo `titleLarge`, luogo, pulsanti "Apri il biglietto" (pieno, solo se la
  voce ha documenti; con più documenti si sceglie) e "Indicazioni" (con bordo,
  solo se c'è un luogo; apre Mappe). Adesso dura al massimo **3 ore** dal suo
  inizio; dopo, se non c'è una voce successiva, la card sparisce. Il tocco
  apre la voce.
- **Dopo**: riquadro `surfaceContainerLow`, raggio 16: le voci con orario
  successive, poi "In giornata" con quelle senza orario; pulsante tonale
  "Biglietto" se la voce ha documenti. Durante il viaggio, se oggi non ci sono
  voci: "Niente in programma oggi" con "Aggiungi una voce".
- **Da fare oggi**: voci di "Durante il viaggio" non fatte in scadenza oggi
  o in ritardo (⚠ e `error`), con il cerchio da spuntare (la barra con Allega
  e Annulla della Checklist), la graffetta se hanno documenti; il tocco apre
  la voce. Vale anche prima e dopo il viaggio.
- **Preparazione viaggio** (solo prima della partenza, dal primo giorno
  sparisce): tutte le voci di "Preparazione viaggio" non fatte, anche senza
  data; prima le scadute (⚠, dalla più vecchia), poi quelle con scadenza
  (crescente), poi senza data nell'ordine della Checklist. Stesso titolo
  (`titleMedium`) e stesse righe di Da fare oggi, subito sotto.
- **Stato vuoto** (nessuna tappa, voce o cosa da fare): intestazione, icona
  `wb_sunny_outlined` e "Niente per oggi"; durante il viaggio anche
  "Aggiungi una voce".

Le pagine aperte da Oggi (voce, tappa, documenti, anche i documenti aperti
dal modulo di una voce) stanno sotto `/trips/:id/today/...`: indietro si
torna a Oggi. La pagina non è una lista "pigra" (`SingleChildScrollView`):
scorrendo il radar non viene smontato. La pagina si aggiorna da
sola a ogni cambio di minuto.

### Stati vuoti
Icona grande (64) in `primary`, una frase in `bodyLarge` che dice cosa fare
("Aggiungi la prima tappa con il pulsante qui sotto"), centrata.

## 7. Testi

- In italiano, con la **maiuscola solo all'inizio** ("Nuova voce", non "Nuova
  Voce").
- Date brevi con il giorno della settimana: "sab 25 dic"; intervalli
  "25 dic – 1 gen" (trattino lungo con spazi). L'anno si mostra solo se diverso
  da quello in corso.
- Durate: "1 notte", "7 notti", "14 giorni".
- I pulsanti dicono l'azione con un verbo ("Salva", "Apri il biglietto",
  "Vai al giorno").
- Tutti i testi stanno in `lib/l10n/app_it.arb`, mai scritti nel codice.

## 8. Accessibilità e tema scuro

- Contrasto del testo almeno 4.5:1: lo garantiscono i ruoli M3, purché si usino
  le coppie giuste (`onX` sopra `X`).
- Ogni pulsante fatto solo di un'icona ha un `tooltip`, che è anche l'etichetta
  letta da VoiceOver.
- Nessuna informazione affidata solo al colore: per esempio il saldo negativo ha
  anche il segno "−".
- Il tema scuro deriva dallo stesso seme. Ogni schermata nuova si controlla in
  entrambi i temi.

## 9. Dove sta nel codice

| Cosa | File |
|---|---|
| Seme, `ColorScheme`, temi dei componenti (card, FAB, campi, barre) | `lib/app/theme.dart` |
| Raggi e spazi come costanti (`AppShapes`, `AppSpacing`) | `lib/app/theme.dart` |
| Card del giorno, riquadro data, etichetta Oggi | `lib/features/itinerary/ui/itinerary_screen.dart` |
| Colore di una tappa | `lib/features/itinerary/ui/stop_colors.dart` |
| Icona per tipo di voce, riga di voce | `lib/features/itinerary/ui/itinerary_item_tile.dart` |
| Riga della checklist (cerchio, swipe), sezione richiudibile | `lib/features/checklist/ui/checklist_item_row.dart`, `checklist_section_view.dart` |
| Barra "completata" con Allega e Annulla | `lib/features/checklist/ui/checklist_done_bar.dart` |
| Pagina Oggi, card Adesso, Dopo, Da fare oggi e Preparazione viaggio, radar | `lib/features/today/ui/` |
