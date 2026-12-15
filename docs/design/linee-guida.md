# TPlanner — Linee guida di design

Ricavate dal mock Material 3 Expressive, variante **B**
(https://claude.ai/artifact/S5V912ihuqE98Vvg31Lvx8, righe "B · …"; specifica in
`docs/superpowers/specs/2026-12-13-restyling-m3-expressive-design.md`). Valgono
per ogni nuova schermata. Quando il codice e queste linee guida non coincidono, si sistema il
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
widget**: si usa il ruolo, così il tema scuro funziona da solo. Il colore pieno
(`primary`) è per ciò che conta *adesso*.

| Uso | Ruolo M3 |
|---|---|
| Sfondo pagina | `surface` |
| Elementi dei blocchi di lista, card del giorno | `surfaceContainerLowest` (in scuro `surfaceContainer`, vedi sotto) |
| Card del radar, barra in basso, pulsante indietro | `surfaceContainer` |
| Campi dei moduli, segmenti non scelti | `surfaceContainerHigh` |
| **Adesso**, viaggio in evidenza, FAB, scheda attiva, segmento scelto | `primary` / `onPrimary` |
| Giorno di oggi (Itinerario), chip "ADESSO" e "Fra N giorni", pulsanti sulla card Adesso | `primaryContainer` / `onPrimaryContainer` |
| Riquadro data e orario, pulsante del biglietto, contatore "3/8", tappa, gruppo di azioni | `secondaryContainer` / `onSecondaryContainer` |
| Icona di viaggio e di documento | `tertiaryContainer` / `onTertiaryContainer` |
| Testo secondario (luogo, date), icone delle schede non attive | `onSurfaceVariant` |
| In ritardo, Elimina | `error` (sempre con un'icona o un testo, mai solo il colore) |

**Tema scuro.** Stessi ruoli, con un'eccezione: in scuro
`surfaceContainerLowest` è più scuro dello sfondo e i blocchi non si
staccherebbero, quindi blocchi di lista e card del giorno usano
`surfaceContainer`. La scelta sta in `ListBlock.colorOf(context)`: le
schermate usano quello, mai il ruolo direttamente.

## 3. Tipografia

Font **Roboto Flex**, incluso nell'app (`assets/fonts/RobotoFlex.ttf`, licenza
OFL in `assets/fonts/OFL.txt`; nessun pacchetto, funziona offline). È un font
variabile: un solo file con tutti i pesi; `FontWeight.w600`/`w700` bastano, il
motore li traduce nell'asse del peso. Si usa la scala di M3
(`Theme.of(context).textTheme`) con pesi più decisi, senza dimensioni scritte a
mano nelle schermate.

| Elemento | Stile |
|---|---|
| Titolo grande della pagina ("Kyoto", "Checklist", "I miei viaggi") | `displaySmall`: 36/44, peso 700 → widget `PageTitle` |
| Intestazione di sezione ("Dopo", "Da fare oggi", "Preparazione viaggio") | 18/24, peso 700, `onSurface` → widget `SectionHeader` |
| Titolo nella barra in alto | `titleLarge` (peso 700) |
| Nome del viaggio nella barra in alto (dentro un viaggio) | `titleMedium` (16, peso 600), `onSurfaceVariant` |
| Titolo di una riga | `titleMedium` (16, peso 600); è già il titolo dei `ListTile` |
| Testo secondario (luogo, date) | `bodyMedium` (14), `onSurfaceVariant` |
| Etichette di pulsanti e chip | `labelLarge` (14, peso 600); nei gruppi di pulsanti 15; nelle etichette a pillola (`PillLabel`) `labelMedium` (12/16) peso 700, perché la card Adesso deve stare su un iPhone SE |
| Orari e importi | come gli altri, con **cifre tabulari** (`FontFeature.tabularFigures()`), così si allineano in colonna |

Pesi del tema: display e headline 700, `titleLarge` 700, `titleMedium` e
`titleSmall` 600, label 600, body 400.

## 4. Forme e spazi

- **Griglia da 4 px.** Margini laterali della pagina: 16; dei blocchi di lista
  12 (`AppSpacing.block`). Spazio tra card: 12. Spazio tra campi di un modulo:
  24 (16 tra campo e testo d'aiuto).
- **Raggi degli angoli** (`AppShapes` in `theme.dart`):
  - 28 (`extraLarge`): card grandi (radar, Adesso, viaggio in evidenza,
    tappa), finestre di dialogo, fogli dal basso e barra con Annulla (questi
    ultimi dal tema);
  - 22 (`dayCard`): card del giorno (Itinerario);
  - 20/6 (`listOuter`/`listInner`) e 2 px di stacco (`listGap`): blocchi di
    lista, 20 sul lato esterno del primo e dell'ultimo elemento, 6 dentro;
  - 24/8 (`groupOuter`/`groupInner`): gruppo di pulsanti uniti;
  - 20 (`fab`): FAB esteso, alto 64 (dal tema);
  - 20 (`inset`): contenuto dentro una card grande (mappa del radar);
  - 16 (`squareButton`): pulsante quadrato-arrotondato da 56 (▶/⏸ del radar);
  - 16 (`field`): campi dei moduli (dal tema);
  - 14 (`box`) o 12 (`medium`): riquadro data, orario in un riquadro, icone in
    un quadrato;
  - **pillola** (tutto tondo, `StadiumBorder`): pulsanti, chip, campi di
    ricerca, scheda attiva della barra in basso.
- **Righe degli elenchi:** almeno 56 px di altezza; 64–72 se hanno due righe di
  testo.
- **Area di tocco** di ogni elemento cliccabile: almeno 48×48 px (minimo iOS 44).
- Il contenuto che scorre lascia **96 px liberi in fondo**, così il FAB non copre
  l'ultima riga.
- A 320 px di larghezza con il testo grande (1,5×) niente deve uscire dallo
  schermo: i testi vanno a capo o si accorciano con "…".

## 5. Icone

- Icone Material **contornate** (`*_outlined`) di norma. La versione piena solo
  per la scheda attiva della barra in basso.
- Dimensioni: 24 nelle barre (22 nella pillola della scheda attiva), 20 nelle
  righe degli elenchi e nei gruppi di pulsanti, 18 dentro i pulsanti piccoli.
- Ogni tipo di voce ha la sua icona (`itemKindIcon`): attività → `local_activity`,
  trasporto → `directions_transit`, pernottamento → `hotel`.
- Il biglietto è sempre `confirmation_number_outlined`; i documenti allegati a
  una voce della checklist sono `attach_file` (graffetta).
- I pulsanti a icona usano lo stile **M3 Expressive** di `material_ui`
  (`StyleVariant.material3Expressive` nel tema): tondi, con la forma che cambia
  alla pressione.
- Niente emoji nell'interfaccia.

## 6. Componenti

### Componenti comuni (`lib/core/widgets/`)
Le schermate non ripetono colori, raggi o stili: usano questi widget, costruiti
sopra i componenti Material.

| Widget | Cosa fa |
|---|---|
| `ListBlock(children: [...])` | Blocco di lista: raggi 20/6, 2 px di stacco, colore `ListBlock.colorOf`. Per liste "pigre" o riordinabili `ListBlockItem(index:, count:, child:)` |
| `ActionButtonGroup(actions: [ButtonGroupAction(...)])` | Pulsanti uniti con azioni ("Biglietto \| Indicazioni"), tonali o con i colori passati |
| `ChoiceButtonGroup<T>(choices:, selected:, onChanged:)` | Pulsanti uniti a scelta singola, al posto del `SegmentedButton`; per VoiceOver quello scelto è "selezionato" |
| `PageTitle('Checklist')` | Titolo grande della pagina, sotto la barra, scorre con il contenuto |
| `SectionHeader('Dopo', trailing: ...)` | Intestazione di sezione 18/24, peso 700; il testo parte a 20 dal bordo come `PageTitle` (`SectionHeader.inset`). **Dentro un genitore con `AppSpacing.block` ai lati** si usa `SectionHeader.inBlock(...)` (un `padding` a mano parte da `SectionHeader.blockStart`, 8) |
| `PillLabel('Fra 17 giorni', background:, foreground:)` | Etichetta a pillola alta 20: `labelMedium` peso 700, cifre tabulari, 10 ai lati e 2 sopra e sotto, una riga. Stato del viaggio in evidenza, "ADESSO · 10:00", contatore "3/8" |
| `IconSquare(icon, background:, foreground:)` | Icona in un quadrato da 48, raggio 12 (`AppShapes.medium`): viaggi nell'elenco, documenti (`DocumentIconSquare`) |
| `AppTheme.datePickerBuilder` | Da passare come `builder:` a ogni `showDatePicker` / `showDateRangePicker`: i campi da tastiera hanno il bordo (con i campi pieni del tema sparirebbero nella finestra) |
| `AppNavigationBar` | Barra in basso (sotto) |
| `RoundBackButton()` / `RoundBackButton.close()` | Indietro tondo 48 px su `surfaceContainer`; la X dei moduli |

Spunte: la **`Checkbox` quadrata di Material**, non cerchi disegnati a mano.

### Barra in alto (dentro un viaggio)
Pulsante indietro tondo (`RoundBackButton`, riporta a I miei viaggi; c'è
negli stessi casi della freccia automatica di `AppBar`) e **nome del
viaggio** piccolo (`titleMedium`, `onSurfaceVariant`) con sotto la
destinazione (`bodySmall`, `onSurfaceVariant`); è in `trip_shell.dart`
(`_TripTitle`). Unica eccezione: su Oggi, quando il titolo grande è già il
nome del viaggio (nessuna tappa da mostrare oggi: viaggio senza tappe o
giorno senza tappa), la barra non lo ripete. Le pagine aperte sopra il viaggio (dettaglio del giorno,
tappe) hanno lo stesso indietro tondo; mappa, "Scegli sulla mappa" e moduli
la X tonda (`RoundBackButton.close`). Il **titolo grande** (`PageTitle`) sta solo sulle pagine
principali (I miei viaggi, Oggi, Checklist, Altro, Documenti); Itinerario,
dettaglio del giorno, tappe, mappa, visualizzatore e moduli tengono la barra
normale. Nessuna ombra: quando il contenuto scorre sotto, la barra prende il
colore `surfaceContainer` (comportamento predefinito di M3).

### Barra in basso
`AppNavigationBar` (in `trip_shell.dart`) con cinque schede: Oggi · Itinerario ·
Checklist · Spese · Altro. Sfondo `surfaceContainer`, alta 72. La scheda attiva
è una **pillola `primary`** alta 48, più larga, con icona piena ed etichetta
affiancate (14, peso 700); le altre hanno l'icona contornata e sotto
un'etichetta piccola (11, peso 600, `onSurfaceVariant`). Con il testo grande le
etichette si rimpiccioliscono invece di uscire. Per VoiceOver ogni scheda è un
pulsante, quella attiva è "selezionata". È un widget nostro perché
`NavigationBar` non permette l'etichetta accanto all'icona.

### FAB
Sempre **esteso** (icona + testo), `primary`, raggio 20, alto 64, in basso a
destra, 16 px sopra la barra in basso. Tutto dal tema: basta
`FloatingActionButton.extended`.

### Moduli
- Si aprono a tutto schermo, con la **X** a sinistra (`RoundBackButton.close`,
  chiudi senza salvare), il titolo e **"Salva"** a destra nella barra.
- Campi **pieni senza bordo** (`surfaceContainerHigh`, raggio 16, dal tema),
  con l'etichetta sempre presente; con il fuoco compare un bordo `primary`.
- Le scelte (es. tipo di voce: Attività | Trasporto | Pernottamento) sono un
  `ChoiceButtonGroup`, senza icone (a 320 px con il testo grande le
  etichette hanno più spazio); sopra, l'etichetta "Tipo" in `labelLarge`
  `onSurfaceVariant`.
- I campi che aprono un selettore (data, orario, date della tappa) sono un
  `InputDecorator` dentro un `InkWell` con lo stesso raggio del campo
  (`AppShapes.field`).
- Il campo opzionale ha una **X** per svuotarlo (es. orario).
- In fondo c'è un `FilledButton` "Salva" a tutta larghezza alto 48 e, se si sta
  modificando, un `TextButton` "Elimina" in `error`. Prima di eliminare si chiede
  conferma con un `AlertDialog`.
- Nel modulo di una voce già salvata, prima di "Salva", la sezione **Documenti**:
  etichetta `labelLarge`, una riga per documento collegato (icona del tipo nel quadrato,
  titolo; tocco → visualizzatore; a destra `IconButton` "Scollega" con
  `link_off`), le righe in un `ListBlock` con l'icona del tipo nel quadrato
  `tertiaryContainer` come in Altro → Documenti, l'etichetta in `onSurfaceVariant` e il `TextButton` "Allega documento" con la graffetta, che apre il
  foglio "Da File" / "Da Foto" / "Già nel viaggio". Collegare e scollegare valgono
  subito, senza "Salva". Nel modulo di una voce nuova la sezione non c'è.

### Le schermate
Le sezioni qui sotto descrivono il comportamento di ogni schermata. L'aspetto
(barra in alto compresa) passa alla variante B schermata per schermata (passi
del restyling): dove una
sezione nomina card con bordo, cerchi da spuntare, `SegmentedButton` o raggi
diversi da §4, vale la variante B (§2–§6 sopra e la specifica del restyling).

### Pagina iniziale
- Titolo grande "I miei viaggi" (`PageTitle`) sotto la barra di stato; scorre con
  il contenuto, nessuna barra in alto.
- Sezioni **"In arrivo"** (anche i viaggi in corso) e **"Passati"**, con
  `SectionHeader.inBlock` (la lista ha 12 ai lati: il testo resta a 20 come
  il titolo grande).
- Il **primo viaggio in arrivo o in corso** è la **card in evidenza**: `primary`,
  raggio 28, un chip a pillola `primaryContainer` (`PillLabel`) con lo stato
  ("In corso", "Fra 17 giorni", "Domani"), 12 sotto il chip il nome in
  `headlineSmall` (peso 700), poi destinazione, date e durata in `onPrimary`
  (6 tra le righe). Tra la card e il blocco degli altri viaggi 12 (spazio tra
  card).
- Gli altri viaggi stanno in un **`ListBlock`**: riga alta almeno 72, icona in un
  quadrato da 48 px (`IconSquare`, raggio 12, `tertiaryContainer`), nome, "destinazione ·
  date", freccia a destra.
- I viaggi passati usano un quadrato grigio (`surfaceContainerHighest`) e testo
  secondario, in un blocco a parte.
- Pagina "Altro": `PageTitle` e le voci in un `ListBlock`.

### Itinerario: elenco dei giorni
- Barra normale (niente titolo grande): quella del viaggio.
- Un elenco di **card, una per giorno**, distanziate di 8 px, con 12 px ai lati
  (`AppSpacing.block`), raggruppate per tappa. Si sceglie un giorno toccando la
  sua card.
- **Intestazione del gruppo:** pallino da 12 col colore della tappa
  (`stopColor`: `primary`, `secondary`, `tertiary` a rotazione, uguale alla
  barra della copertura), nome in `titleSmall`, sotto "date · N notti" in
  `bodySmall`, a destra la matita in un cerchio `surfaceContainer` (solo un
  segno: si tocca l'intera riga, alta almeno 48, e si modifica la tappa).
  "Senza tappa" ha il pallino grigio e niente matita.
- **Card del giorno** (`DayCard`): piena, senza bordo, raggio 22
  (`AppShapes.dayCard`), colore `ListBlock.colorOf` (`surfaceContainerLowest`
  in chiaro, `surfaceContainer` in scuro). A sinistra il **riquadro data**
  (`DateTile`) largo 52 e alto almeno 60, raggio 14 (`AppShapes.box`),
  `secondaryContainer` (giorno della settimana, numero, mese; con il testo
  grande le scritte si rimpiccioliscono invece di uscire). A destra "Giorno N"
  in `titleMedium`, il conteggio "3 voci" in `labelMedium` `onSurfaceVariant`
  (va sotto se non ci sta), l'**anteprima delle prime 2 voci** (orario in
  `onSurfaceVariant` + titolo `bodyMedium` su una riga) e "+N altre" in
  `primary`. Senza voci: "Nessun programma".
- **Oggi:** card `primaryContainer` (testi `onPrimaryContainer`), riquadro data
  pieno `primary`, etichetta "Oggi" `primary`/`onPrimary` (raggio 8, peso 700).
  All'apertura la pagina scorre fino a oggi.
- **Barra dei comandi** sopra l'elenco: "Vai a oggi" è un **pulsante tonale a
  pillola** (`FilledButton.tonalIcon`, `secondaryContainer`) e compare solo
  durante il viaggio; si accorcia con "…" se manca spazio. Poi il
  **mappamondo** (tooltip "Mappa del viaggio", apre la mappa a schermo intero
  con tutte le tappe) e l'icona calendario **Vai al giorno** (c'è sempre: apre
  un calendario limitato alle date del viaggio e scorre fino al giorno scelto)
  e **Tappe** (`place_outlined`, tooltip "Tappe", apre l'elenco delle tappe):
  pulsanti a icona tondi su `surfaceContainer`, con area di tocco 48×48
  (niente densità compatta). A 320 px con il testo grande è "Vai a oggi" ad
  accorciarsi.
- Le voci fuori dalle date del viaggio stanno in fondo, in un `ListBlock`.
- **Orari:** cifre a larghezza fissa; la colonna è larga quanto "00:00" misurato
  con il carattere e la dimensione del testo del telefono, mai un numero fisso.

### Itinerario: dettaglio del giorno
- Barra in alto: indietro tondo, "Lun 27 dic" piccolo (`titleMedium`,
  `onSurfaceVariant`) e, sotto, "Giorno 3 di 14 · Tokyo" (`bodySmall`); a
  destra l'etichetta "Oggi" (`primaryContainer`, raggio 8) se serve.
- Sotto la barra, la riga per cambiare giorno: "‹ dom 26" (data breve: giorno
  della settimana e numero), i **puntini** (pillole 6×6, distanziate di 3,
  `outlineVariant`; quella attuale lunga 18 e `primary`; se ne vedono al
  massimo 7, una finestra intorno al giorno attuale; oltre 15 giorni diventa
  "3/40"), "mar 28 ›". I due lati sono larghi uguali e i puntini stanno
  sempre al centro (anche il primo e l'ultimo giorno); a 320 px le date si
  leggono intere, con il testo molto grande si accorciano con "…". Si cambia giorno anche
  **trascinando di lato**.
- In cima alla pagina la **card della tappa**: raggio 28, `secondaryContainer`
  (testi `onSecondaryContainer`), tocco → modulo della tappa. Poi le voci con
  orario in un **`ListBlock`**, l'intestazione "Da fare in giornata"
  (`SectionHeader`) con le voci senza orario in un altro blocco e, se il giorno
  è vuoto, lo stato vuoto. Margini ai lati 12 (`AppSpacing.block`).
- "Nuova voce" preseleziona il giorno. Moduli e tappe si aprono **sopra** il
  dettaglio e, chiusi, tornano lì.

### Riga di una voce
`ItineraryItemTile`, un `ListTile` senza sfondo proprio: sta in un `ListBlock`
(dettaglio del giorno, voci fuori dalle date). Colonna orario larga quanto
"00:00" (cifre tabulari, `labelLarge`, `onSurfaceVariant`) oppure cerchietto
vuoto `onSurfaceVariant` per "da fare in giornata", icona del tipo (20) in
`primary`, titolo (`titleMedium`, al massimo 2 righe) e luogo (`bodyMedium`
`onSurfaceVariant`, una riga con "…"). A destra, solo se c'è un biglietto:
**pulsante tonale rotondo** da 40 px (`IconButton.filledTonal`,
`secondaryContainer`) con l'icona del biglietto e il tooltip "Apri il
biglietto". C'è quando la voce ha
almeno un documento collegato: con uno lo apre subito, con più apre un foglio in
basso con i documenti (icona del tipo, titolo, "PDF"/"Immagine") per scegliere.

### Altro → Documenti
- Barra con il solo indietro tondo (`RoundBackButton`) e **titolo grande**
  "Documenti" (`PageTitle`) in cima alla pagina, che scorre con l'elenco.
- Documenti in un **`ListBlock`** (margine laterale `AppSpacing.block`): righe
  (`ListTile`) con l'icona del tipo in un quadrato 48 px `tertiaryContainer`
  (`DocumentIconSquare`, raggio `AppShapes.medium`, icona `onTertiaryContainer`),
  titolo e, se il
  documento è collegato a una voce, sottotitolo "Giorno 2 · Treno" (stesso
  formato nel foglio "Già nel viaggio"). Se non è collegato all'itinerario ma a
  una voce della checklist ancora viva, il sottotitolo è "Checklist · titolo"
  (il collegamento all'itinerario vince).
- FAB **esteso** "Aggiungi documento" in basso a destra (c'è solo se l'elenco
  non è vuoto, con 96 px di spazio in fondo alla lista).
- Stato vuoto: sotto il titolo grande, icona grande, frase in
  `onSurfaceVariant` e `FilledButton` con lo stesso comando.
- Fogli dal basso ("Da File" / "Da Foto" / "Già nel viaggio", scelta del
  biglietto): raggio 28 dal tema; le righe dei documenti hanno lo stesso
  quadrato `tertiaryContainer` dell'elenco.
- Spese (segnaposto): solo il titolo grande "Spese" sopra il segnaposto di
  prima (icona e "In arrivo…", senza ripetere "Spese").

### Modulo del documento
- Come ogni modulo (§ Moduli): X tonda (`RoundBackButton.close`) a sinistra,
  titolo e "Salva" a destra nella barra; in fondo `FilledButton` "Salva" a tutta
  larghezza alto 48, in modifica `OutlinedButton` "Sostituisci file" (alto 48) e
  `TextButton` "Elimina" in `error`.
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
- Barra con l'indietro tondo (`RoundBackButton`) a sinistra e il titolo del
  documento; dei pulsanti cambia solo l'aspetto dato dal tema.
- A tutto schermo: immagine con zoom (`InteractiveViewer`) o PDF a pagine. Nella
  barra, a destra, "Mostra QR" (`qr_code_2`; da attivo l'icona selezionata
  `brightness_high`, luminosità al massimo) e "Modifica" (`edit_outlined`).
  La luminosità torna normale con un secondo tocco, uscendo, in background e
  prima di aprire il modulo o i selettori di file.
- File non apribile (mancante, rovinato o protetto da password): icona
  `broken_image_outlined`, "Impossibile aprire il file", `FilledButton`
  "Sostituisci file" e `TextButton` "Elimina" in `error`; il pulsante QR sparisce.

### Elenco delle tappe
- Barra normale con l'indietro tondo e il titolo "Tappe".
- In cima una card grande (`surfaceContainer`, raggio 28, 12 px ai lati) con
  la **barra della copertura**: un segmento a pillola per tappa, largo quanto
  le sue notti, e i giorni scoperti in grigio; sopra il titolo (`titleMedium`)
  e prima data · durata · ultima data (vanno a capo se il testo è grande).
  Sotto, una frase che dice se tutti i giorni hanno una tappa.
- Poi le tappe in un **`ListBlock`** (12 px ai lati), righe da 72 px:
  **numero** in un cerchio `secondaryContainer`, nome, "date · N notti",
  freccia.

### Mappa del viaggio e "Scegli sulla mappa"
- La mappa resta com'è; cambiano barra, pannelli e pulsanti.
- Barra con la X tonda (`RoundBackButton.close`).
- Mappa del viaggio: i pannelli sopra la mappa (scheda della tappa toccata,
  avviso "N tappe senza posizione", mappa vuota) sono card grandi
  `surfaceContainer`, raggio 28.
- "Scegli sulla mappa": sotto la mappa la frase d'aiuto (`bodyMedium`,
  `onSurfaceVariant`, centrata) e "Usa questo punto", `FilledButton` a tutta
  larghezza alto 48.
- Nel modulo della tappa, l'anteprima della posizione ha raggio 12
  (`AppShapes.medium`); senza posizione, la riga "Posizione da aggiungere" con
  "Scegli sulla mappa" (che va sotto se non ci sta).

### Checklist
- Due categorie **fisse**, sempre in quest'ordine e sempre visibili anche se
  vuote: **"Preparazione viaggio"** e **"Durante il viaggio"** (nome dalle
  traduzioni in base a `kind`, con `checklistCategoryLabel`). Non si creano,
  rinominano, cancellano né riordinano; la Checklist crea quelle che mancano
  all'apertura (una volta per viaggio).
- In cima il **titolo grande** "Checklist" (`PageTitle`, scorre con la
  lista) e a destra il totale "fatte/totali" (`titleMedium`,
  `onSurfaceVariant`, cifre tabulari); se non c'è posto il totale va sotto.
- Una sezione per categoria. **Intestazione**: nome con `SectionHeader`
  (18/24, peso 700) e, a destra, il contatore "fatte/totali" in un **chip a
  pillola `secondaryContainer`** (`PillLabel`: `labelMedium` 700, cifre tabulari) e la freccia
  (▾ aperta, ▸ chiusa, `onSurfaceVariant`); sotto il nome, in
  `labelMedium` `onSurfaceVariant`, il modo di ordinare: "per scadenza" o
  "manuale". A destra di tutto il menu ⋮ (**Aggiungi voce qui**; sotto una
  linea, **Ordina per scadenza** / **Ordine manuale** con la spunta sul modo
  attuale). Un tocco sull'intestazione chiude o apre la categoria (per
  VoiceOver è un'intestazione e un pulsante, con il contatore come valore e
  "Chiudi/Apri la categoria" come suggerimento); da chiusa il contatore
  resta. Una categoria vuota mostra "Nessuna voce", allineato al nome della
  categoria (20, `SectionHeader.inset`).
- Le voci da fare stanno in un **blocco di lista** (`ListBlockItem`, a 12
  dai lati) e l'ultima riga del blocco è sempre **"+ Aggiungi voce"**
  (aggiunta veloce, `primary`). Voce: la **`Checkbox`** di Material a
  sinistra (`ChecklistCheckbox`: area di tocco 48, la spunta si vede per 200
  ms con una vibrazione leggera, poi si salva; per VoiceOver il titolo e
  "selezionata"), titolo (`titleMedium`), sotto "entro 10 gen". Scadenza
  passata: data in `error` con `warning_amber`.
- Le voci fatte: sotto il blocco il **chip tonale "Completate (N)"**
  (`FilledButton.tonalIcon` a pillola, `secondaryContainer`, con ▸/▾; per
  VoiceOver "espanso/compresso"), chiuso all'inizio; aperto, le voci fatte
  in un secondo blocco, con la casella spuntata e il titolo grigio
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
- Nel modulo della voce (vedi Moduli: X tonda, Salva alto 48, Elimina in
  `error`) la categoria si sceglie con un **`ChoiceButtonGroup`** sotto
  l'etichetta "Categoria" (`labelLarge`, `onSurfaceVariant`): a 320 pt con il
  testo grande le etichette vanno su due righe invece di tagliarsi. Le
  scadenze rapide (Oggi, Domani, …) restano `ChoiceChip` a pillola.
  Cambiando categoria la voce va in fondo alla nuova.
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
La barra è **staccata dai bordi** (sopra il FAB) con raggio 28: forma e
posizione vengono dal tema (`snackBarTheme`), non dalla schermata.
Dopo una **spunta** la barra ha due azioni, **Allega** e **Annulla**: sono
`TextButton` nel contenuto della barra (colore `inversePrimary`, come
`SnackBarAction`); Allega chiude la barra e apre Da File / Da Foto, poi il
modulo del documento con la voce già collegata (quella della barra toccata).
Con schermo stretto (< 360) o testo grande (> 1,3×) i pulsanti vanno sotto il
messaggio, allineati a destra, invece di uscire dalla barra.
Togliere la spunta non mostra la barra.

### Oggi
Una sola pagina (`SingleChildScrollView`), dall'alto; titoli a 20 dai lati,
card e blocchi di lista a 12 (`AppSpacing.block`), 8 tra un blocco e l'altro:
- **Intestazione**: riga "mer 18 mar · Giorno 4 di 14" (`labelMedium`, 12 peso
  600, `primary`: più piccola del mock per stare su una riga e lasciare Adesso
  visibile sull'iPhone SE) e sotto il **titolo grande** (`PageTitle`): la tappa del
  giorno; prima del viaggio la prima tappa, dopo l'ultima (la stessa del
  radar: `TodayView.titleStop`). Senza tappa il titolo è il nome del viaggio, e
  allora la barra in alto **non lo ripete** (`todayTitleIsTripProvider`,
  letto da `TripShell` solo con la scheda Oggi attiva). Prima del viaggio
  "Mancano N giorni" / "Manca 1 giorno", dopo "Viaggio concluso", al posto di
  "Giorno N di M".
- **Radar** della pioggia: card `surfaceContainer` raggio 28 con 8 di margine
  interno; mappa con raggio 20 (`AppShapes.inset`), centrata sulla tappa del
  titolo, animata. Sotto: pulsante ▶/⏸ quadrato-arrotondato 56 pieno
  `primary` (`AppShapes.squareButton`), barra di avanzamento spessa 8 con
  "−2 h" e "adesso", e "Apri in Windy" tonale a pillola. La mappa è alta 200
  (su un iPhone SE con testo normale Adesso resta visibile senza scorrere);
  140 con testo grande (scala > 1,3) o con uno schermo più basso di un iPhone
  SE (meno di 667 punti). "Apri in Windy" sta sulla riga di ▶/⏸; con schermo
  stretto (< 360) o testo grande va su una riga sua. Con due dita si muove la
  mappa, con uno si scorre la pagina. Tappa senza posizione: "Aggiungi la
  posizione della tappa" (apre la tappa). Nessuna tappa: niente radar.
- **Card Adesso / Prossimo**: card `primary` raggio 28 (testi `onPrimary`):
  etichetta "ADESSO · 10:00" (o "PROSSIMO · 10:00" prima della prima voce) in
  una pillola `primaryContainer` (`PillLabel`), titolo `headlineSmall`, luogo, e il gruppo di
  pulsanti uniti (`ActionButtonGroup`, `primaryContainer`/`onPrimaryContainer`)
  "Apri il biglietto" (solo se la voce ha documenti; con più documenti si
  sceglie) | "Indicazioni" (solo se c'è un luogo; apre Mappe). Adesso dura al
  massimo **3 ore** dal suo inizio; dopo, se non c'è una voce successiva, la
  card sparisce. Il tocco sulla card apre la voce.
- **Dopo**: intestazione di sezione (`SectionHeader`) e un blocco di lista con
  le voci con orario successive (orario in un riquadro `secondaryContainer`,
  raggio 12), poi "In giornata" (`labelLarge`, `onSurfaceVariant`) con quelle
  senza orario in un secondo blocco; pulsante tonale "Biglietto" se la voce ha
  documenti. Durante il viaggio, se oggi non ci sono voci: "Niente in
  programma oggi" con "Aggiungi una voce".
- **Da fare oggi**: intestazione di sezione e blocco di lista con le voci di
  "Durante il viaggio" non fatte in scadenza oggi o in ritardo (⚠ e `error`),
  ognuna con la **`Checkbox`** di Material (`ChecklistCheckbox`: area di tocco
  48, per VoiceOver il titolo della voce e "selezionata"; la spunta si vede per
  200 ms, poi si salva e compare la barra con Allega e Annulla della
  Checklist), la graffetta se hanno documenti; il tocco sulla riga apre la
  voce. Vale anche prima e dopo il viaggio.
- **Preparazione viaggio** (solo prima della partenza, dal primo giorno
  sparisce): tutte le voci di "Preparazione viaggio" non fatte, anche senza
  data; prima le scadute (⚠, dalla più vecchia), poi quelle con scadenza
  (crescente), poi senza data nell'ordine della Checklist. Stessa intestazione
  e stesse righe di Da fare oggi, subito sotto.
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
| Seme, `ColorScheme`, font, pesi, temi dei componenti (FAB, campi, chip, dialog, fogli, barra in basso con Annulla, pulsanti a icona) | `lib/app/theme.dart` |
| Raggi e spazi come costanti (`AppShapes`, `AppSpacing`) | `lib/app/theme.dart` |
| Font Roboto Flex e licenza | `assets/fonts/` |
| Blocco di lista, gruppi di pulsanti, titoli, barra in basso, pulsante indietro | `lib/core/widgets/` (`list_block.dart`, `button_group.dart`, `page_title.dart`, `app_navigation_bar.dart`, `round_back_button.dart`) |
| Card del giorno, riquadro data, etichetta Oggi | `lib/features/itinerary/ui/itinerary_screen.dart` |
| Colore di una tappa | `lib/features/itinerary/ui/stop_colors.dart` |
| Icona per tipo di voce, riga di voce | `lib/features/itinerary/ui/itinerary_item_tile.dart` |
| Riga della checklist (casella, swipe), sezione richiudibile con intestazione e blocchi | `lib/features/checklist/ui/checklist_item_row.dart`, `checklist_section_view.dart` |
| Casella da spuntare (`Checkbox` con attesa di 200 ms), usata da Checklist e Oggi | `lib/features/checklist/ui/checklist_checkbox.dart` |
| Barra "completata" con Allega e Annulla | `lib/features/checklist/ui/checklist_done_bar.dart` |
| Pagina Oggi, card Adesso, Dopo, Da fare oggi e Preparazione viaggio, radar | `lib/features/today/ui/` |
