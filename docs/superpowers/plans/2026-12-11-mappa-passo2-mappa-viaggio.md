# Mappa del viaggio (passo 2) — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Un pulsante col mappamondo nella barra dell'Itinerario apre "Mappa del viaggio": tutte le tappe con posizione, numerate e colorate, unite da una linea tratteggiata in ordine di arrivo.

**Architecture:** Come `AppMap` del passo 1: i tipi di MapLibre restano chiusi in `lib/core/map/trip_map.dart`, che espone tipi nostri (`TripMapStop`, `TripMapSpec`), funzioni pure testabili (riquadro, GeoJSON) e un provider `tripMapProvider` che nei test si sostituisce con una mappa finta. La pagina `TripMapScreen` (feature itinerary) prepara i dati dalle tappe e restituisce un `TripMapResult` all'Itinerario, che apre l'elenco Tappe o scorre al giorno.

**Tech Stack:** Flutter 3.50, Dart 3, Riverpod 3, `maplibre_gl` 0.28.1 (già nel progetto), Drift, l10n ARB.

**Spec:** `docs/superpowers/specs/2026-12-10-mappa-design.md`, sezione "Passo 2 — Mappa del viaggio".

**Riferimento:** la bozza approvata da Davide è sul ramo `prova-mappa-viaggio` (commit 355bea0): `git show 355bea0:<file>`. Si riusa come punto di partenza, ma questo piano decide dove la bozza va cambiata.

## Global Constraints

- Nessun pacchetto nuovo.
- Testi solo in `lib/l10n/app_it.arb`, poi `flutter gen-l10n`; commenti e messaggi di commit in italiano.
- Stile mappa: `openFreeMapStyle` di `lib/core/map/app_map.dart`; attribuzione sempre visibile.
- Colori tappe solo da `stopColorIn(colors, stop, stops)`.
- Ogni chiamata a MapLibre in try/catch e dopo un controllo `mounted`: la mappa può essere già chiusa.
- Prima di chiudere un task: `dart format .`, `flutter analyze` pulito, `flutter test` tutto verde.
- Commit che finiscono con `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.

## Review Focus

1. Tappa intermedia senza posizione: il numero delle tappe dopo resta quello dell'elenco Tappe (1, 3 — non 1, 2) e la linea unisce 1 con 3.
2. "Giorni" su una tappa che non ha giorni dentro il viaggio (date fuori dal viaggio): il pulsante non compare (spec, "Scelte fatte da Claude").
3. Errore nel caricare le tappe: la pagina mostra un messaggio, non una rotellina infinita.
4. Due tappe nello stesso punto (o una sola tappa): niente riquadro di larghezza zero, zoom da città (10).
5. Le tappe cambiano mentre la mappa è aperta (lo stream di Drift emette di nuovo): la mappa si ridisegna senza doppioni.

---

### Task 1: Disegno della mappa del viaggio (`trip_map.dart`)

**Files:**
- Create: `lib/core/map/trip_map.dart`
- Modify: `lib/core/map/app_map.dart` (solo per condividere l'avviso offline)
- Create: `test/core/map/trip_map_test.dart`
- Modify: `test/helpers/fake_map.dart`

**Interfaces:**
- Consumes: `GeoPoint` (`lib/core/map/geo_point.dart`), `openFreeMapStyle`, `AppLocalizations.mapUnavailableOffline`.
- Produces:
  - `class TripMapStop { const TripMapStop({required String id, required int number, required GeoPoint position, required Color color}); }` con uguaglianza per valore (`==`/`hashCode`).
  - `class TripMapSpec { const TripMapSpec({required List<TripMapStop> stops, required Color lineColor, ValueChanged<String>? onStopTap, VoidCallback? onMapTap, int fitRequest = 0}); }` — `stops` già in ordine di arrivo; `fitRequest` cambia valore per chiedere di reinquadrare.
  - `typedef TripMapBuilder = Widget Function(BuildContext, TripMapSpec);` e `final tripMapProvider = Provider<TripMapBuilder>(...)`.
  - `({GeoPoint southWest, GeoPoint northEast})? boundsOf(List<GeoPoint> points)`.
  - `Map<String, dynamic> stopsGeoJson(List<TripMapStop> stops)` — FeatureCollection di punti; ogni feature ha `id` = id della tappa e `properties` `{'id', 'number' (String), 'color' ("#RRGGBB")}`.
  - `Map<String, dynamic> routeGeoJson(List<TripMapStop> stops)` — FeatureCollection con una LineString `[lng, lat]` nell'ordine dato; vuota (nessuna feature) con meno di 2 tappe.
  - `String hexColor(Color c)` — "#rrggbb" (spostato da `app_map.dart`, che lo riusa).
  - `const mapStyleTimeout = Duration(seconds: 8)` e `class MapOfflineNotice extends StatelessWidget` in `app_map.dart`, usati da entrambe le mappe.
  - In `test/helpers/fake_map.dart`: `Widget fakeTripMapBuilder(BuildContext context, TripMapSpec spec)`.

- [ ] **Step 1: Scrivi i test che falliscono** in `test/core/map/trip_map_test.dart`:
  - `boundsOf`: lista vuota → null; tre punti → sud-ovest = (min lat, min lng), nord-est = (max lat, max lng) (es. Sendai 38.27,140.87 / Tokyo 35.68,139.69 / Aomori 40.82,140.74 → SW (35.68,139.69), NE (40.82,140.87)).
  - `stopsGeoJson`: con due tappe numero 1 e 3 → due feature; la prima ha `geometry.coordinates == [140.87, 38.27]`, `properties['number'] == '1'`, `properties['color'] == '#ff0000'` per `Color(0xFFFF0000)`, `id == properties['id'] == 'a'`.
  - `routeGeoJson`: con 3 tappe → una feature LineString con le 3 coordinate `[lng, lat]` in ordine; con 1 tappa e con 0 → `features` vuota.
  - `hexColor(const Color(0xFF0A0B0C)) == '#0a0b0c'`.
  - `TripMapStop` con gli stessi campi sono `==`.

- [ ] **Step 2:** `flutter test test/core/map/trip_map_test.dart` → FAIL (simboli non definiti).

- [ ] **Step 3: Implementa i tipi e le funzioni pure** in `trip_map.dart`; sposta `_hex` di `app_map.dart` in `hexColor` (pubblica, in `trip_map.dart` o in un file `lib/core/map/map_colors.dart` importato da entrambi — a scelta, ma una sola copia).

- [ ] **Step 4: Implementa `_TripMapView`** (privata, creata da `tripMapProvider`). Decisioni:
  - Disegno con **sorgenti GeoJSON e layer**, non con le annotazioni della bozza (che non sanno fare il tratteggio e duplicano cerchi a ogni ridisegno):
    - sorgente `trip-route` + `addLineLayer` con `LineLayerProperties(lineColor: hexColor(lineColor), lineWidth: 3, lineDasharray: [2, 1.5], lineCap: 'round')`, `enableInteraction: false`;
    - sorgente `trip-stops` + `addCircleLayer` (raggio 13, `circleColor: ['get', 'color']`, bordo bianco 3) aggiunto **dopo** la linea, così i segnaposto stanno sopra;
    - `addSymbolLayer` sulla stessa sorgente: `textField: ['get', 'number']`, testo bianco 13, `textFont: ['Noto Sans Bold']`, `textAllowOverlap: true`, `textIgnorePlacement: true`, `enableInteraction: false`.
  - Il primo disegno avviene in `onStyleLoadedCallback` (dopo un ricaricamento dello stile sorgenti e layer vanno ricreati). Quando `spec.stops` cambia (`listEquals`), `didUpdateWidget` chiama solo `setGeoJsonSource` sulle due sorgenti. Le operazioni passano da una coda `_pending` come `_MapLibreView`, una alla volta.
  - Tocco: `controller.onFeatureTapped` → se `layerId` è il layer dei cerchi, `spec.onStopTap(id)`; leggi la spec **al momento del tocco** (`widget.spec`). `onMapClick` → `widget.spec.onMapTap`. Togli il listener in `dispose`.
  - Inquadratura: dopo il primo disegno e quando cambia `fitRequest`. `boundsOf` null → niente; SW == NE → `newLatLngZoom(punto, 10)`; altrimenti `newLatLngBounds` con margini left/top/right 60, bottom 200 (spazio per le schede in basso). Camera iniziale: prima tappa a zoom 6, oppure `GeoPoint(20, 0)` a zoom 1 senza tappe.
  - Offline: stesso comportamento di `_MapLibreView` — dopo `mapStyleTimeout` senza stile mostra `MapOfflineNotice`; estrai timeout e widget in `app_map.dart` e fai usare la stessa coppia a `_MapLibreView`.
  - Attribuzione in alto a destra (`AttributionButtonPosition.topRight`): in basso ci sono le schede, che la coprirebbero.

- [ ] **Step 5:** aggiungi `fakeTripMapBuilder` in `test/helpers/fake_map.dart`: `Container(key: Key('fake-trip-map'))` con, per ogni tappa, un `TextButton(key: Key('fake-stop-<id>'), onPressed: () => spec.onStopTap?.call(id), child: Text('<number>'))`, un `TextButton(key: Key('fake-trip-map-tap'))` che chiama `onMapTap`, e un `Text('fit <fitRequest>')`.

- [ ] **Step 6:** `flutter test` → tutto PASS (anche i test esistenti della mappa del passo 1 dopo lo spostamento di `_hex` e dell'avviso offline). `dart format .`, `flutter analyze` pulito.

- [ ] **Step 7: Commit** — `git add lib/core/map test/core/map test/helpers/fake_map.dart` — messaggio "Mappa del viaggio: disegno delle tappe e del percorso tratteggiato".

---

### Task 2: Pagina "Mappa del viaggio" (`trip_map_screen.dart`)

**Files:**
- Create: `lib/features/itinerary/ui/trip_map_screen.dart`
- Modify: `lib/l10n/app_it.arb` (+ file generati)
- Create: `test/features/itinerary/trip_map_screen_test.dart`

**Interfaces:**
- Consumes: tutto il blocco Produces del Task 1; `stopsProvider(tripId)` (`itinerary_providers.dart`), `Stop.position` (`geo_point.dart`), `stopColorIn`, `formatTripDates`, `nightsBetween`, `l10n.nightsCount`.
- Produces:
  - `class TripMapResult { const TripMapResult.days(String stopId); const TripMapResult.stops(); final String? stopId; final bool openStops; }`
  - `({List<TripMapStop> stops, int missing}) tripMapStopsOf(List<Stop> stops, ColorScheme colors)` — pubblica, pura: numero = indice nell'elenco completo + 1; solo tappe con posizione; `missing` = quante senza.
  - `class TripMapScreen extends ConsumerStatefulWidget { const TripMapScreen({super.key, required String tripId, required Set<String> stopsWithDays}); }` — si apre con `Navigator.push<TripMapResult>`; la X restituisce null.
  - Testi ARB (copia esatta): `itineraryMap` "Mappa del viaggio", `tripMapTitle` "Mappa del viaggio", `tripMapCenter` "Centra sulle tappe", `tripMapDays` "Giorni", `tripMapEmpty` "Aggiungi la posizione alle tappe per vederle sulla mappa", `tripMapMissing` `{count, plural, =1{1 tappa senza posizione} other{{count} tappe senza posizione}}`, `tripMapLoadError` "Impossibile caricare le tappe".

- [ ] **Step 1: Scrivi i test che falliscono** in `trip_map_screen_test.dart`. Monta `TripMapScreen` in un `ProviderScope` con `tripMapProvider` → `fakeTripMapBuilder` e `stopsProvider(tripId)` sovrascritto con uno stream di tappe preparate (stesso modo di `stops_screen_test.dart`). Tappe di prova: A (Sendai, con posizione), B (senza posizione), C (Aomori, con posizione).
  - `tripMapStopsOf`: numeri `[1, 3]`, `missing == 1`, colori uguali a `stopColorIn(colors, stop, stops)`.
  - Avviso: si vede "1 tappa senza posizione"; toccandolo la pagina si chiude con `TripMapResult.stops()` (apri la pagina da un pulsante di prova che salva il risultato del `push`).
  - Nessuna tappa con posizione: si vede `tripMapEmpty` e non l'avviso.
  - Tocco su `fake-stop-<A>`: scheda con "1", "Sendai", date e notti, pulsante "Giorni"; "Giorni" chiude con `TripMapResult.days(A.id)`.
  - `fake-trip-map-tap` con la scheda aperta → la scheda sparisce.
  - Tappa non in `stopsWithDays`: la scheda non ha "Giorni".
  - "Centra sulle tappe" → il testo del finto passa da "fit 0" a "fit 1".
  - Stream in errore → si vede `tripMapLoadError`, nessun `CircularProgressIndicator`.
  - La X chiude con risultato null.

- [ ] **Step 2:** `flutter test test/features/itinerary/trip_map_screen_test.dart` → FAIL.

- [ ] **Step 3: Implementa** partendo da `git show 355bea0:lib/features/itinerary/ui/trip_map_screen.dart`, con queste differenze dalla bozza: `ref.watch(stopsProvider(...)).when(...)` con stato di errore; dati preparati con `tripMapStopsOf`; "Giorni" solo se `stopsWithDays.contains(stop.id)`; se la tappa selezionata sparisce dall'elenco la scheda non si mostra. Aggiungi le stringhe ARB e lancia `flutter gen-l10n`.

- [ ] **Step 4:** `flutter test` → tutto PASS; `dart format .`; `flutter analyze` pulito.

- [ ] **Step 5: Commit** — "Mappa del viaggio: pagina con tappe, avvisi e scheda della tappa".

---

### Task 3: Pulsante mappamondo nell'Itinerario

**Files:**
- Modify: `lib/features/itinerary/ui/itinerary_screen.dart`
- Modify: `test/app/itinerary_flow_test.dart`
- Modify: `docs/design/linee-guida.md` solo se descrive i pulsanti della barra dell'Itinerario

**Interfaces:**
- Consumes: `TripMapScreen`, `TripMapResult` (Task 2); `fakeTripMapBuilder` (Task 1); `ItineraryView.sections` (`ItinerarySection.stop`, `.days`).
- Produces: niente per altri task.

- [ ] **Step 1: Scrivi i test che falliscono** in `itinerary_flow_test.dart` (sovrascrivi `tripMapProvider` con `fakeTripMapBuilder` in `openItinerary`). Il viaggio di prova è 13–15 maggio 2027; crea tappe con posizione nel `prepare`.
  - Pulsante con tooltip "Mappa del viaggio" presente; toccarlo apre la pagina (titolo "Mappa del viaggio").
  - Tocco su una tappa → "Giorni" → la mappa si chiude e il primo giorno di quella tappa è visibile in cima (stesso controllo che usano i test di "Vai al giorno").
  - Una tappa senza posizione → avviso → si apre l'elenco Tappe.
  - X → si torna all'Itinerario.
  - Con "Vai a oggi" visibile (oggi dentro il viaggio) e schermo largo 320 px, la barra non va in overflow (nessuna eccezione di layout).

- [ ] **Step 2:** `flutter test test/app/itinerary_flow_test.dart` → FAIL.

- [ ] **Step 3: Implementa** riprendendo il diff della bozza (`git diff main 355bea0 -- lib/features/itinerary/ui/itinerary_screen.dart`): `IconButton(Icons.public, tooltip: l10n.itineraryMap)` prima di "Vai al giorno"; "Vai a oggi" in `Flexible` con "…"; `VisualDensity.compact` sui pulsanti della barra; `_openMap(view)` con `MaterialPageRoute(fullscreenDialog: true)`, passando `stopsWithDays` = id delle tappe delle sezioni con giorni; al ritorno `openStops` → `context.go('$_base/stops')`, `days` → `_scrollTo(primo giorno della tappa)`.

- [ ] **Step 4:** `flutter test` → tutto PASS; `dart format .`; `flutter analyze` pulito.

- [ ] **Step 5: Commit** — "Itinerario: pulsante mappamondo che apre la mappa del viaggio". Includi la spec aggiornata (`docs/superpowers/specs/2026-12-10-mappa-design.md`) e questo piano se non sono già nel ramo.

---

## Dopo i task (controller con Davide)

Sul simulatore (metodo in `CLAUDE.md`): linea tratteggiata sotto i numeri, tocco sui segnaposto, "Centra sulle tappe", avviso offline in modalità aereo, attribuzione leggibile. Poi merge in `main` solo dopo l'ok di Davide.
