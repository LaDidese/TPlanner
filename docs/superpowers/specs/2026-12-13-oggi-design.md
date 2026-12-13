# Schermata "Oggi" — design

Data: 13 dicembre 2026. Stato: approvato da Davide il 13 dicembre 2026.

## Perché
"Oggi" è la prima scheda del viaggio ed è la vista del **durante**: una sola pagina con le cose
essenziali per condurre la giornata al meglio. Davide la vuole per tre cose:
1. **capire come si muove la perturbazione**, con un radar animato "tipo Windy";
2. **le cose da fare oggi**: le voci dell'itinerario del giorno e le voci della checklist con
   scadenza oggi (nella checklist mette sia cose da fare prima della partenza sia cose da fare
   durante il viaggio, con la data);
3. **i documenti da usare** (biglietti, QR, prenotazioni) collegati a quelle voci, a un tocco.

Oggi `lib/features/today/ui/today_screen.dart` è un segnaposto.

## Obiettivi
- In alto un radar della pioggia **animato** centrato sulla tappa del giorno, con "Apri in Windy".
- Card **Adesso** (o **Prossimo**) con "Apri il biglietto" e "Indicazioni".
- Riquadro **Dopo** con le voci successive del giorno e i loro documenti.
- **Da fare oggi**: voci della checklist che scadono oggi o sono in ritardo, spuntabili qui.
- Funziona anche **prima** e **dopo** il viaggio (la checklist con date serve già prima).

## Non obiettivi
- Previsioni ora per ora, temperature, avvisi meteo.
- Posizione GPS del telefono (niente permesso di localizzazione per ora).
- Radar offline.
- Fuso orario del viaggio: come nel resto dell'app "oggi" e "adesso" vengono dall'orologio del
  telefono (`clockProvider`); il campo `timeZone` resta non usato (problema già noto).
- Notifiche.

## Anti-obiettivi
- Una pagina affollata da scorrere per trovare il biglietto: Adesso e il suo documento devono
  restare visibili senza scorrere su un iPhone normale.
- Usare Windy dentro l'app: le sue regole non permettono di incorporarlo in un'altra app.

Riferimento per "senza scorrere" (scelta di Claude): iPhone SE, 375×667 punti, con la barra in
basso e il testo a grandezza normale. Intestazione (~90) + radar (~270) + Adesso (~160) stanno
in ~520 punti, quindi entrano. Se lo spazio non basta (testo grande), il radar scende a 140 px
di altezza invece di spingere Adesso fuori dallo schermo; la pagina scorre comunque.

## Approcci considerati

### Fonte del radar
| | Cosa | Pro | Contro |
|---|---|---|---|
| **A. RainViewer** | Tile radar gratuite (`api.rainviewer.com/public/weather-maps.json`) | Gratis, nessuna chiave, mondiale | Dal 1/1/2026 solo uso personale o di studio; zoom massimo 7; solo ultime ~2 h (niente previsione); un solo schema di colori; 100 richieste/minuto per IP |
| B. Rainbow.ai | Tile radar con previsione a breve | Pensato per le app | Account e chiave; quota gratuita ~30.000 tile/mese |
| **C. "Apri in Windy"** | Link a windy.com sulle coordinate | Gratis, permesso, animazione completa | Si esce dall'app |
| (scartato) Windy dentro l'app | Widget o API | Il "vero" Windy | Widget vietato nelle app; API ~990 €/anno |

**Scelta di Davide: A più C.** Il radar va costruito dietro un'interfaccia (`RadarSource`) così da
sostituire RainViewer (per esempio con Rainbow.ai) prima della pubblicazione sull'App Store,
quando l'uso non sarà più personale.

### Disposizione della pagina
Tre bozze (https://claude.ai/artifact/U56ZoLNvhDLLhNvRVhT4hv): A meteo in alto, B Adesso in alto
con radar in miniatura, C due schede Giornata | Meteo. **Scelta di Davide: A.**

## Il design

Dall'alto in basso (bozza A):

### 1. Intestazione
- Riga piccola: data breve e "Giorno N di M" (`bodyMedium`, `onSurfaceVariant`).
- Titolo: nome della tappa del giorno (`headlineSmall`); senza tappa, il titolo del viaggio.
- Prima del viaggio: "Mancano N giorni" (1 giorno: "Manca 1 giorno"); dopo: "Viaggio concluso".

### 2. Radar
- Card con bordo, raggio 16, mappa MapLibre (stile OpenFreeMap già usato) alta ~200 px, non
  interattiva al tocco singolo (si può trascinare e zoomare con due dita, zoom limitato al
  massimo della fonte, 7 per RainViewer).
- Centro: la **tappa del giorno** se ha `lat`/`lng`; prima del viaggio la prima tappa; dopo il
  viaggio l'ultima. Un pallino segna la tappa.
- Senza posizione: al posto della mappa la frase "Aggiungi la posizione della tappa" che apre
  il modulo della tappa. Nessuna tappa: il riquadro del radar non c'è.
- Animazione: i fotogrammi "past" della fonte (circa 13, ogni 10 minuti, ultime ~2 h) in ciclo,
  ~0,5 s a fotogramma con una pausa di ~1,5 s sull'ultimo. Parte da sola; il pulsante ▶/⏸
  (44 px, `tooltip`) la ferma e la fa ripartire. Sotto, una barra di avanzamento con "−2 h" e
  "adesso" e, sulla mappa, l'ora del fotogramma ("Radar pioggia · 10:40").
- Aggiornamento: l'elenco dei fotogrammi si scarica all'apertura e poi ogni 10 minuti mentre la
  pagina è visibile.
- Senza rete o se la fonte non risponde: "Radar non disponibile offline" (o "Radar non
  disponibile") al posto della mappa; il resto della pagina funziona.
- Attribuzione sempre visibile: "© RainViewer" più quella della mappa.
- **Apri in Windy**: apre `https://www.windy.com/?radar,<lat>,<lng>,7` con `url_launcher`
  (su iOS apre l'app Windy se installata, altrimenti Safari).
- Con VoiceOver: la mappa è decorativa; il pulsante e il link hanno etichette.

### 3. Card Adesso / Prossimo
- Le voci hanno solo l'orario d'inizio. **Adesso** = l'ultima voce con orario già iniziata
  (inizio ≤ ora), finché non inizia la successiva **e per al massimo 3 ore** dal suo inizio
  (scelta di Davide): passate 3 ore senza una voce successiva la card non c'è più e restano
  Dopo e Da fare oggi. Le 3 ore sono una costante nel codice, facile da cambiare.
  Prima della prima voce con orario:
  **Prossimo** = la prima voce con orario. Etichetta "ADESSO · 10:00" o "PROSSIMO · 10:00".
- Contenuto: titolo (`titleLarge`), luogo, pulsanti **Apri il biglietto** (pieno, solo se la voce
  ha documenti; con più documenti si sceglie quale, come la graffetta della checklist) e
  **Indicazioni** (con bordo, solo se la voce ha un luogo: apre Mappe di Apple con
  `https://maps.apple.com/?daddr=<luogo>`).
- La pagina si aggiorna da sola al cambio di minuto rilevante (al più ogni minuto), così Adesso
  avanza (e scade dopo 3 ore) senza riaprire la scheda.
- Nessuna voce con orario oggi: la card non c'è.
- Toccare la card apre la voce nell'itinerario (modulo della voce).

### 4. Dopo
- Riquadro `surfaceContainerLow`, titolo "Dopo": le voci con orario successive ad Adesso, poi
  "In giornata" con le voci senza orario (pernottamento compreso), nell'ordine dell'Itinerario.
- Ogni riga: orario (cifre tabulari) o niente, titolo, e un pulsante "Biglietto" se ha documenti
  (stesso comportamento di Apri il biglietto). Toccare la riga apre la voce.
- Se Dopo è vuoto il riquadro non c'è. Nessuna voce oggi (durante il viaggio): una riga
  "Niente in programma oggi" con il link "Aggiungi una voce".

### 5. Da fare oggi
- Voci della checklist **non spuntate** con scadenza **oggi** o **passata** (in ritardo, con
  "⚠" e il colore `error` come nella Checklist), ordinate: prima le più in ritardo, poi per
  categoria e posizione come nella Checklist.
- Il cerchio si spunta qui: stessa barra della Checklist ("completata" con **Allega** e
  **Annulla**). Una voce spuntata sparisce dall'elenco (con Annulla torna).
- La graffetta appare se la voce ha documenti, come nella Checklist.
- Vale anche prima e dopo il viaggio. Se non c'è niente, la sezione non c'è.

### Stati della pagina
| Quando | Cosa si vede |
|---|---|
| Durante il viaggio | intestazione, radar della tappa, Adesso/Prossimo, Dopo, Da fare oggi |
| Prima della partenza | "Mancano N giorni", radar della prima tappa, Da fare oggi |
| Dopo il ritorno | "Viaggio concluso", Da fare oggi (se rimane qualcosa) |
| Nessuna di queste sezioni ha contenuto | intestazione e un messaggio vuoto con icona, come negli altri stati vuoti |

### Pacchetti
- **`url_launcher`** (nuovo, approvato da Davide il 13/12/2026): per "Indicazioni" e "Apri in Windy".
- Il radar usa `maplibre_gl` (già presente) con una sorgente raster per fotogramma e `http`
  (già presente) per l'elenco dei fotogrammi.

## Lasciato al builder
- Come animare in MapLibre (un layer raster per fotogramma con l'opacità che cambia, oppure
  una sola sorgente aggiornata), purché l'animazione sia fluida e senza tile scaricate in loop.
- La struttura dei provider (es. `todayViewProvider(tripId)` puro e testabile come
  `buildItineraryView`), il nome dei file in `lib/features/today/`.
- I testi esatti in `app_it.arb`, nello stile delle linee guida.

## Test da prevedere
- Logica pura di Oggi: Adesso/Prossimo alle varie ore, voci senza orario, nessuna voce, prima e
  dopo il viaggio, tappa del giorno (anche nel giorno di trasferimento), checklist in ritardo.
- Il client RainViewer con risposte finte (successo, rete assente, JSON inatteso).
- La pagina con radar finto: stati offline e senza posizione; spunta con Annulla; Apri il
  biglietto con uno e più documenti; 320 px senza overflow.
