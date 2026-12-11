# Mappa del viaggio — design (passo 2b)

Data: 2026-12-10 · Stato: da approvare (rivista)

## Perché
L'Itinerario oggi è solo un elenco: le tappe hanno un nome ma non un posto nel mondo.
Il passo 2b dà a ogni tappa una **posizione** e mostra il viaggio su una **mappa**, che
deve funzionare anche **offline** (requisito di tutta l'app).

Davide ha deciso:
- stile della mappa: **OpenFreeMap Liberty** (gratuita, senza chiavi);
- la posizione di una tappa si trova **mentre si scrive il nome**, con una ricerca;
- in più si può **toccare il punto sulla mappa** (per correggere o quando la ricerca
  non trova il posto).

## Obiettivi
Il lavoro è diviso in **tre passi**, ognuno provato sul simulatore prima del successivo.

1. **Posizione delle tappe**
   - nel modulo della tappa, scrivendo il nome compaiono dei suggerimenti di luoghi;
     sceglierne uno imposta nome e coordinate;
   - si può scegliere o correggere il punto toccando una mappa;
   - una tappa senza coordinate mostra il segno "posizione da aggiungere".
2. **Mappa del viaggio**
   - pulsante col mappamondo nella barra dell'Itinerario, che apre la mappa a tutto
     schermo;
   - tappe numerate in ordine di arrivo, con il loro colore, collegate da un percorso
     tratteggiato;
   - toccando una tappa compare una scheda con nome, date e notti, e il pulsante
     **Giorni** che torna all'elenco sul primo giorno di quella tappa.
3. **Mappa offline**
   - un comando scarica la mappa della zona intorno a ogni tappa (dettaglio da città)
     e una panoramica di tutto il viaggio (dettaglio basso), con avanzamento visibile.

## Non obiettivi (per ora)
- Posizione dell'utente (GPS) e indicazioni stradali.
- Coordinate sulle **voci** dell'itinerario (restano con il luogo scritto a mano).
- Stile scuro della mappa: si usa Liberty anche con il tema scuro.
- Un server di ricerca o di mappe nostro.
- Ricerca dei luoghi senza Internet.

## Anti-obiettivi
- **Mai impedire di salvare una tappa** perché manca la connessione o la ricerca
  non trova nulla: la posizione è facoltativa e si può aggiungere dopo.
- **Mai una richiesta di ricerca a ogni tasto** premuto (vedi "Ricerca").
- Non usare Nominatim (il server di ricerca di OpenStreetMap) per i suggerimenti
  mentre si scrive: le sue regole lo vietano. Nominatim si usa **solo** quando l'utente
  tocca "Cerca «…»", una richiesta per tocco.
- Non perdere i dati esistenti: le tappe già salvate restano, senza posizione.

## Approcci considerati

### Ricerca dei luoghi
OpenFreeMap fornisce solo la mappa, non la ricerca: serve un *geocoder*.

| | Servizio | Pro | Contro |
|---|---|---|---|
| **A (scelto)** | **Photon** (Komoot), suggerimenti mentre si scrive | Fatto per la ricerca mentre si scrive; dati OpenStreetMap; senza chiavi | Il server pubblico è "per prove e demo", senza garanzie: prima dell'App Store serve un server nostro o un servizio a pagamento |
| B | Nominatim, pulsante "Cerca" | Più stabile | Vieta i suggerimenti mentre si scrive: un passaggio in più |
| **C (scelto, in aggiunta)** | Toccare il punto sulla mappa | Funziona sempre, anche quando la ricerca sbaglia | Più lento della ricerca |

Davide ha scelto **A + C**, poi (10 dicembre) ha aggiunto la **ricerca con un tocco su
Nominatim** per i nomi nella lingua del telefono (vedi "Lingua della ricerca").

### Pacchetto per disegnare la mappa
| | Pacchetto | Pro | Contro |
|---|---|---|---|
| **1 (scelto)** | `maplibre_gl` (ufficiale MapLibre) | Disegna lo stile Liberty fedelmente; download di zone offline già incluso; maturo | Motore nativo (qualche MB in più); la mappa non si disegna nei test automatici |
| 2 | `maplibre` (più recente) | Interfaccia moderna | Più giovane, più rischio di difetti |
| 3 | `flutter_map` + estensione vettoriale | Tutto Dart, facile da testare | Stile Liberty solo in parte; offline solo con file preparati prima |

Davide ha scelto **1**.

## Servizi esterni e regole
- **Mappa:** stile `https://tiles.openfreemap.org/styles/liberty`. Senza chiavi.
  Attribuzione obbligatoria e sempre visibile: "OpenFreeMap © OpenMapTiles · dati
  © OpenStreetMap" (MapLibre la mostra con il suo pulsante "i"; va lasciata).
  Download per l'offline: al massimo **3.000 riquadri e 50 MB per download**,
  al massimo **4 richieste in parallelo**, con uno **User-Agent** proprio dell'app.
- **Ricerca:** Photon, `https://photon.komoot.io/api/`. Uso moderato: al massimo una
  richiesta al secondo, con lo stesso User-Agent dell'app.
- **Ricerca con un tocco:** Nominatim, `https://nominatim.openstreetmap.org/search`,
  `format=jsonv2`, `limit=5`, `addressdetails=1`, `accept-language=<lingua del
  telefono>`. Solo su richiesta esplicita, al massimo una al secondo, stesso User-Agent.
- **User-Agent:** `TPlanner/<versione> (app di viaggio)`, senza dati personali. La
  versione è una costante nel codice, da tenere allineata a `pubspec.yaml` (scelta di
  Claude: evita un pacchetto in più).
- **Le regole dei servizi vanno rispettate, non sono "se possibile"** (scelta di Claude).
  Se nel passo 3 risulta che `maplibre_gl` non permette di limitare le richieste in
  parallelo o di impostare lo User-Agent per i download, si torna da Davide prima di
  scegliere tra un downloader nostro e un'altra soluzione.
- **Da ricontrollare prima dell'uscita sull'App Store** (non blocca questi passi):
  l'uso commerciale di OpenFreeMap e la sostituzione del server pubblico di Photon.
  Per renderla facile, tutta la ricerca passa da **un solo punto del codice**
  (un'interfaccia `PlaceSearch` con l'implementazione Photon).

## Passo 1 — Posizione delle tappe

### Dati
- Si usano le colonne `lat` e `lng` (real, nullable) della tabella `Stops`, che esistono
  già: **nessuna migrazione**.
- `lat` e `lng` sono sempre **entrambe** presenti o **entrambe** null.
- Il repository accetta `lat`/`lng` in `createStop` e `updateStop`; aggiornare la
  posizione aggiorna `updatedAt`, come ogni modifica.

### Ricerca mentre si scrive (campo "Nome della tappa")
```
Nome della tappa
[ Send                         ]
  ┌──────────────────────────────┐
  │ 📍 Sendai                     │
  │    Miyagi, Giappone           │
  │ 📍 Sendai-shi                 │
  │    Kagoshima, Giappone        │
  │ 🔍 Cerca «Send»                │
  │ 🗺 Scegli sulla mappa          │
  └──────────────────────────────┘
```
- La ricerca parte **mezzo secondo dopo l'ultimo tasto** (debounce) e solo con
  **almeno 3 caratteri**. Una nuova ricerca annulla quella vecchia: si mostrano solo i
  risultati del testo attuale.
- Fino a **5 suggerimenti**: nome in grassetto, sotto regione e Paese. In fondo c'è
  sempre **"Scegli sulla mappa"**.
- Si cercano luoghi di tipo città, paese, quartiere o zona (non vie o numeri civici):
  le tappe sono città o zone. Se Photon non permette di filtrare così, si accettano
  tutti i risultati.
- **Lingua della ricerca** (prove del 10 dicembre): il server pubblico di Photon
  supporta solo `default`, `en`, `de`, `fr`. Trova i nomi locali ("Firenze" → Florence)
  ma non i nomi italiani di città straniere ("Londra" → Londra, Brasile). Quindi:
  - suggerimenti Photon nella lingua del telefono se è `en`, `de` o `fr`, altrimenti `en`
    (`default` darebbe nomi in scrittura locale, es. 仙台市);
  - in fondo ai suggerimenti la riga **"Cerca «testo»"**: un tocco fa **una** ricerca
    Nominatim nella lingua del telefono, che conosce i nomi in tutte le lingue
    ("Monaco di Baviera" → Monaco di Baviera, Baviera, Germania). I suoi risultati
    sostituiscono i suggerimenti e si scelgono allo stesso modo.
  - Prima dell'App Store (fuori da questi passi): un server Photon nostro con
    l'italiano, così anche i suggerimenti capiranno i nomi italiani.
- **Scegliendo un suggerimento:** il nome della tappa diventa il nome del luogo
  (modificabile subito dopo) e vengono impostate le coordinate. Modificare il nome
  dopo **non** cancella la posizione.
- **Senza connessione o con errore del servizio:** al posto dei suggerimenti una riga
  discreta "Ricerca non disponibile: puoi salvare la tappa e aggiungere la posizione
  più tardi". Nessun messaggio di errore invadente.
- **Nessun risultato:** "Nessun luogo trovato" + "Cerca «testo»" + "Scegli sulla mappa".

### Anteprima della posizione nel modulo
Sotto il campo del nome:
- **con posizione:** una piccola mappa (alta circa 140) centrata sulla tappa, con il suo
  segnaposto; toccandola si apre "Scegli sulla mappa". Accanto, il comando "Rimuovi
  posizione".
- **senza posizione:** la riga "📍 Posizione da aggiungere" con il comando
  "Scegli sulla mappa".

### Pagina "Scegli sulla mappa"
- Si apre a tutto schermo sopra il modulo, con la X per chiudere senza cambiare nulla.
- Centrata su: la posizione attuale della tappa; altrimenti la tappa più vicina nel
  tempo che ha una posizione; altrimenti il mondo intero.
- Un tocco sulla mappa mette (o sposta) il segnaposto; **"Usa questo punto"** conferma
  e torna al modulo con le nuove coordinate. Il nome della tappa non cambia.
- Senza connessione e senza mappa scaricata la mappa resta vuota: si mostra
  "Mappa non disponibile offline".

### Segno "posizione da aggiungere"
- Nell'elenco **Tappe**, una tappa senza posizione mostra sotto le date
  "Posizione da aggiungere" (colore secondario, con l'icona del segnaposto barrato).

## Passo 2 — Mappa del viaggio

> Cambiato l'11 dicembre 2026 dopo la prova sul simulatore (ramo `prova-mappa-viaggio`):
> al posto dell'interruttore "Elenco | Mappa" c'è un pulsante col mappamondo che apre
> la mappa a tutto schermo. Davide l'ha provata e approvata.

```
 Itinerario            [☀ Vai a oggi]  🌐 📅 [Tappe]
                                       │
                                       ▼
 ✕  Mappa del viaggio               [⌖]
 ┌──────────────────────────────┐
 │        (3)                    │
 │          ╲  ┄┄┄(1)            │
 │            ┄┄┄    ╲           │
 │                    (2)        │
 │  ⚠ 1 tappa senza posizione  › │
 │ ┌──────────────────────────┐  │
 │ │ (1) Sendai               │  │
 │ │ 25–29 dic · 4 notti Giorni│  │
 │ └──────────────────────────┘  │
 └──────────────────────────────┘
```

- **Pulsante:** icona mappamondo (`Icons.public`, descrizione "Mappa del viaggio") nella
  barra dell'Itinerario, prima di "Vai al giorno". Apre la pagina "Mappa del viaggio"
  a tutto schermo; la X la chiude e si torna all'Itinerario com'era.
- **Tappe:** solo quelle con posizione; segnaposto rotondo con il **numero d'ordine di
  arrivo** (la posizione nell'elenco Tappe completo, anche se alcune tappe non hanno
  posizione) e il **colore della tappa** (`stopColorIn`, come in Tappe e Itinerario).
- **Percorso:** linea tratteggiata che unisce le tappe in ordine di arrivo, nel colore
  primario, sotto i segnaposto. Una tappa senza posizione viene saltata (la linea unisce
  la precedente e la successiva che ce l'hanno).
- **Inquadratura iniziale:** tutte le tappe con posizione, con un margine; con una sola
  tappa, zoom da città; con nessuna, il mondo e il messaggio "Aggiungi la posizione
  alle tappe per vederle sulla mappa".
- **Tappe senza posizione:** un avviso "N tappe senza posizione ›" che chiude la mappa e
  apre l'elenco Tappe.
- **Tocco su una tappa:** scheda in basso con numero, nome, "date · N notti" e il
  pulsante **Giorni**, che chiude la mappa e scorre l'Itinerario al primo giorno di
  quella tappa. Toccando la mappa fuori dalle tappe la scheda si chiude.
- Pulsante **Centra sulle tappe** (in alto a destra) per tornare all'inquadratura
  iniziale.
- **Senza rete:** come l'anteprima del passo 1, dopo 8 secondi senza stile compare
  "Mappa non disponibile offline".

## Passo 3 — Mappa offline (rimandato)

> Deciso da Davide l'11 dicembre 2026: per ora l'app si usa con internet, quindi
> questo passo è rimandato. Senza rete resta il messaggio "Mappa non disponibile
> offline". Quello che segue è il progetto per quando lo riprenderemo.

- Comando **"Scarica per l'offline"** nella pagina "Mappa del viaggio" (menu o pulsante).
- Si scarica, per ogni tappa con posizione, un riquadro di circa **10 km per lato**
  intorno alla tappa, dallo zoom basso fino al dettaglio da strada (circa zoom 14), e una
  **panoramica** di tutto il viaggio fino a circa zoom 8. Ogni riquadro è un download
  separato, così ognuno resta sotto i limiti di OpenFreeMap (3.000 riquadri, 50 MB).
- Prima di partire si stima il numero di riquadri; se un download supererebbe il
  limite, si riduce lo zoom massimo di quella zona.
- Si mostra l'avanzamento ("Scaricate 2 zone su 4") e, alla fine, lo spazio occupato.
- Le zone già scaricate non si riscaricano. Il riscaricamento è **manuale** (scelta di
  Claude): per ogni zona si ricorda per quale posizione di tappa è stata scaricata; se
  una tappa viene spostata, aggiunta o cancellata, la pagina "Mappa del viaggio" mostra "Mappe offline
  da aggiornare" e il comando "Scarica per l'offline" scarica solo le zone cambiate
  (e rifà la panoramica), cancellando quelle che non servono più.
- Comando per **eliminare** le mappe offline del viaggio.

## Struttura del codice (indicativa)
```
lib/core/places/            # ricerca luoghi: PlaceSearch (interfaccia), PhotonPlaceSearch, Place
lib/core/map/               # stile, attribuzione, User-Agent, widget mappa comuni
lib/features/itinerary/ui/
  stop_location_field.dart  # nome con suggerimenti + anteprima posizione
  map_picker_screen.dart    # "Scegli sulla mappa"
  trip_map_screen.dart      # pagina "Mappa del viaggio"
lib/features/itinerary/data/
  offline_maps.dart         # calcolo zone e download (passo 3)
```

## Test
- **Logica pura (unit test):** lettura della risposta di Photon (con un esempio
  registrato), debounce e annullamento delle ricerche vecchie, ordine e colori delle
  tappe sulla mappa, percorso che salta le tappe senza posizione, inquadratura (riquadro
  che contiene tutte le tappe), stima dei riquadri e riduzione dello zoom per stare nei
  limiti.
- **Widget test:** suggerimenti con un `PlaceSearch` finto (successo, nessun risultato,
  errore di rete), salvataggio con e senza posizione, "Rimuovi posizione", segno
  "Posizione da aggiungere", pulsante mappamondo e pagina "Mappa del viaggio". Il widget della mappa vera
  è sostituito nei test da un segnaposto (MapLibre non si disegna nei test).
- **Repository:** `lat`/`lng` salvate, aggiornate e cancellate insieme.
- **Simulatore:** aspetto della mappa, tocchi sulla mappa, download offline in modalità
  aereo.

## Pacchetti nuovi (da confermare prima di aggiungerli)
- `maplibre_gl`: disegno della mappa e download offline.
- `http`: le richieste a Photon.
Nessun altro senza chiedere.

## Scelte fatte da Claude (da verificare)
- Versione nello User-Agent come costante nel codice (niente `package_info_plus`).
- Regole di OpenFreeMap e Photon rispettate sempre; se `maplibre_gl` non lo permette, si
  torna da Davide.
- Riscaricamento delle mappe offline manuale, con l'avviso "da aggiornare".
- Oltre al debounce di mezzo secondo, al massimo una richiesta al secondo a Photon.
- Il pulsante "Giorni" non compare per una tappa che non ha giorni dentro il viaggio.

## Lasciato a chi costruisce
- Il formato esatto della richiesta a Photon (parametri per tipo di luogo e lingua).
- Dove sta il comando "Scarica per l'offline" nella pagina "Mappa del viaggio".
- I nomi esatti di file, classi e provider, nel rispetto della struttura del progetto.
- Le versioni minime di iOS e Android richieste da `maplibre_gl`.
