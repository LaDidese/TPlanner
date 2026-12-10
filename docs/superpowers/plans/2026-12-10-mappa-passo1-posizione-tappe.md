# Mappa, passo 1: posizione delle tappe — piano di implementazione

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** ogni tappa può avere una posizione: la si trova scrivendo il nome (suggerimenti
Photon) o toccando una mappa OpenFreeMap Liberty; le tappe senza posizione lo dicono.

**Architecture:** la ricerca passa da un'interfaccia `PlaceSearch` (implementazione
Photon con `http`), con un `PlaceSuggester` che fa debounce, limite di frequenza e
scarta le risposte vecchie. La mappa è un widget `AppMap` fornito da un provider
Riverpod: nell'app usa `maplibre_gl`, nei test un segnaposto finto. Le coordinate vanno
nelle colonne `lat`/`lng` già presenti in `Stops` (nessuna migrazione).

**Tech Stack:** Flutter, Riverpod 3, Drift, `maplibre_gl` 0.28.x, `http` 1.6.x.

**Spec:** `docs/superpowers/specs/2026-12-10-mappa-design.md` (sezioni "Servizi esterni
e regole" e "Passo 1").

## Global Constraints
- Regole di `CLAUDE.md`: spiegazioni in italiano, `flutter analyze` e `dart format .`
  puliti a fine task, testi solo in `lib/l10n/app_it.arb`.
- Pacchetti nuovi approvati: solo `maplibre_gl` e `http`. Nessun altro.
- Stile mappa: `https://tiles.openfreemap.org/styles/liberty`. Attribuzione di MapLibre
  lasciata visibile.
- Photon (suggerimenti): `https://photon.komoot.io/api/`, `limit=5`,
  `lang=<lingua del telefono se en|de|fr, altrimenti en>` (il server pubblico non
  supporta `it` — risponde 400 — e `default` dà nomi in scrittura locale, es. 仙台市),
  `layer=city&layer=locality&layer=district&layer=county&layer=state`.
  Coordinate GeoJSON in ordine `[lon, lat]`.
- Nominatim (solo al tocco di "Cerca «…»"): `https://nominatim.openstreetmap.org/search`,
  `format=jsonv2`, `limit=5`, `addressdetails=1`, `accept-language=<lingua del telefono>`.
  Mai mentre si scrive; al massimo una richiesta al secondo.
- Lingua del telefono: `deviceLanguageProvider` (codice ISO a due lettere, es. `it`),
  letto da `PlatformDispatcher.instance.locale.languageCode`; nei test si sovrascrive.
- User-Agent di ogni richiesta: `TPlanner/0.1 (app di viaggio)` (costante, allineata a
  `version` di `pubspec.yaml`).
- Ricerca: almeno 3 caratteri, 500 ms dopo l'ultimo tasto, al massimo 1 richiesta al
  secondo, solo i risultati del testo attuale.
- `lat` e `lng` sempre entrambe presenti o entrambe null.
- Salvare una tappa non dipende mai dalla rete.

## Review Focus
1. **Risposta lenta che arriva dopo una più recente** ("Sen" lenta, "Sendai" veloce):
   devono restare i risultati di "Sendai". → test in Task 3.
2. **Si sceglie un suggerimento e poi si corregge il nome**: la posizione resta.
   → test in Task 5.
3. **Senza rete / errore HTTP / JSON inatteso**: riga "Ricerca non disponibile…", il
   modulo si salva lo stesso, senza posizione. → test in Task 2 e Task 5.
4. **Si cancella il testo sotto i 3 caratteri mentre una ricerca è in corso**: i
   suggerimenti spariscono e la risposta in ritardo viene ignorata. → test in Task 3.
5. **Tappa in modifica con posizione, si chiude "Scegli sulla mappa" con la X**: la
   posizione non cambia. → test in Task 4.

---

### Task 1: coordinate nel repository delle tappe

**Files:**
- Create: `lib/core/map/geo_point.dart`
- Modify: `lib/features/itinerary/data/itinerary_repository.dart` (`createStop`, `updateStop`)
- Test: `test/features/itinerary/itinerary_repository_test.dart`

**Interfaces:**
- Produces: `class GeoPoint { const GeoPoint(this.lat, this.lng); final double lat; final double lng; }`
  con `==`/`hashCode` per valore e un getter `GeoPoint? get position` come extension su
  `Stop` (`StopPosition` in `geo_point.dart`: null se `lat` o `lng` è null).
- Produces: `createStop({..., GeoPoint? position})` e
  `updateStop(id, {..., required GeoPoint? position})` (in update è `required` perché
  null significa "togli la posizione").

- [ ] **Step 1: Test che falliscono** in `itinerary_repository_test.dart`:
  - `'createStop salva la posizione'`: crea con `position: GeoPoint(38.2677554, 140.8691498)`;
    `stop.lat == 38.2677554`, `stop.lng == 140.8691498`, `stop.position == GeoPoint(38.2677554, 140.8691498)`.
  - `'createStop senza posizione: lat e lng null'`.
  - `'updateStop cambia e poi toglie la posizione'`: update con un punto → salvato;
    update con `position: null` → `lat` e `lng` null, `updatedAt` aumentato.
  - Aggiorna le chiamate esistenti a `updateStop` nei test e nel codice con `position: stop.position`
    (o `null` dove non c'era).
- [ ] **Step 2:** `flutter test test/features/itinerary/itinerary_repository_test.dart` → FAIL (parametro `position` inesistente).
- [ ] **Step 3:** implementa `GeoPoint`, l'extension e il parametro `position` (scrive `lat`/`lng` insieme con `Value(...)`). `StopFormScreen` per ora passa `position: null` in creazione e la posizione attuale della tappa in modifica (letta in `_fillOnce`), così il modulo non cancella nulla.
- [ ] **Step 4:** `flutter test` → tutti PASS; `flutter analyze` pulito.
- [ ] **Step 5:** commit `Tappe: coordinate nel repository`.

### Task 2: ricerca dei luoghi con Photon

**Files:**
- Modify: `pubspec.yaml` (`flutter pub add http`)
- Create: `lib/core/app_info.dart` (`const appUserAgent = 'TPlanner/0.1 (app di viaggio)';`)
- Create: `lib/core/places/place_search.dart` (`Place`, `PlaceSearch`, `PlaceSearchException`, `placeSearchProvider`)
- Create: `lib/core/places/photon_place_search.dart`
- Test: `test/core/places/photon_place_search_test.dart`, fixture già salvata `test/fixtures/photon_sendai.json` (risposta vera di Photon per "Sendai", 5 risultati)

**Interfaces:**
- Produces:
  ```dart
  final deviceLanguageProvider = Provider<String>((ref) => PlatformDispatcher.instance.locale.languageCode);
  class Place { const Place({required this.name, required this.detail, required this.position});
    final String name;      // "Sendai"
    final String detail;    // "Miyagi Prefecture, Japan" (state, country non vuoti, uniti da ", ")
    final GeoPoint position; }
  abstract interface class PlaceSearch { Future<List<Place>> search(String text); }
  class PlaceSearchException implements Exception { ... }   // rete, HTTP ≠ 200, JSON inatteso
  final placeSearchProvider = Provider<PlaceSearch>((ref) =>
      PhotonPlaceSearch(http.Client(), language: ref.watch(deviceLanguageProvider)));
  class PhotonPlaceSearch implements PlaceSearch {
    PhotonPlaceSearch(http.Client client, {required String language}); }  // lang = language se en|de|fr, altrimenti en
  ```

- [ ] **Step 1: Test che falliscono** (con `MockClient` di `package:http/testing.dart`):
  - `'legge la risposta di Photon'`: il client risponde con la fixture → 5 `Place`; il primo è `name: 'Sendai'`, `detail: 'Miyagi Prefecture, Japan'`, `position: GeoPoint(38.2677554, 140.8691498)` (attenzione all'ordine `[lon, lat]`); l'ultimo ha `detail: 'Auvergne-Rhône-Alpes, France'`.
  - `'manda la richiesta giusta'`: con `language: 'it'` l'URL ricevuto ha host `photon.komoot.io`, path `/api/`, `q=Send`, `limit=5`, `lang=en`, i cinque `layer` dei Global Constraints; header `User-Agent == appUserAgent`.
  - `'usa la lingua del telefono se Photon la supporta'`: `language: 'de'` → `lang=de`.
  - `'HTTP 500 → PlaceSearchException'`, `'eccezione di rete → PlaceSearchException'`, `'JSON senza features → PlaceSearchException'`.
  - `'risultato senza nome viene scartato'`.
- [ ] **Step 2:** `flutter test test/core/places` → FAIL.
- [ ] **Step 3:** implementa. Ogni errore (`ClientException`, `SocketException`, `FormatException`, tipi inattesi) diventa `PlaceSearchException`.
- [ ] **Step 4:** `flutter test test/core/places` → PASS.
- [ ] **Step 5:** commit `Ricerca luoghi: Photon dietro l'interfaccia PlaceSearch`.

### Task 2b: ricerca con un tocco su Nominatim

**Files:**
- Create: `lib/core/places/nominatim_place_search.dart`
- Modify: `lib/core/places/place_search.dart` (`explicitPlaceSearchProvider`)
- Test: `test/core/places/nominatim_place_search_test.dart`, fixture già salvata `test/fixtures/nominatim_monaco.json` (risposta vera per "Monaco di Baviera", `accept-language=it`, 1 risultato)

**Interfaces:**
- Consumes: `Place`, `PlaceSearch`, `PlaceSearchException`, `deviceLanguageProvider`, `appUserAgent` (Task 2).
- Produces:
  ```dart
  class NominatimPlaceSearch implements PlaceSearch {
    NominatimPlaceSearch(http.Client client, {required String language}); }
  final explicitPlaceSearchProvider = Provider<PlaceSearch>((ref) =>
      NominatimPlaceSearch(http.Client(), language: ref.watch(deviceLanguageProvider)));
  ```
  `Place.name` = `name` (se vuoto, la prima parte di `display_name`); `detail` =
  `address.state` e `address.country` non vuoti uniti da ", "; `position` da `lat`/`lon`
  (stringhe nel JSON).

- [ ] **Step 1: Test che falliscono** (con `MockClient`):
  - `'legge la risposta di Nominatim'`: fixture → un `Place(name: 'Monaco di Baviera', detail: 'Baviera, Germania', position: GeoPoint(48.1371079, 11.5753822))`.
  - `'manda la richiesta giusta'`: host `nominatim.openstreetmap.org`, path `/search`, `q=Monaco di Baviera`, `format=jsonv2`, `limit=5`, `addressdetails=1`, `accept-language=it`; header `User-Agent == appUserAgent`.
  - `'HTTP 429 → PlaceSearchException'`, `'eccezione di rete → PlaceSearchException'`, `'JSON non lista → PlaceSearchException'`.
- [ ] **Step 2:** `flutter test test/core/places/nominatim_place_search_test.dart` → FAIL.
- [ ] **Step 3:** implementa.
- [ ] **Step 4:** → PASS.
- [ ] **Step 5:** commit `Ricerca luoghi: ricerca con un tocco su Nominatim nella lingua del telefono`.

### Task 3: suggerimenti con debounce e limite di frequenza

**Files:**
- Create: `lib/core/places/place_suggester.dart`
- Test: `test/core/places/place_suggester_test.dart`

**Interfaces:**
- Consumes: `PlaceSearch`, `Place`, `PlaceSearchException` (Task 2).
- Produces:
  ```dart
  sealed class Suggestions {}                // stato mostrato sotto il campo
  class SuggestionsIdle extends Suggestions {}          // < 3 caratteri: niente
  class SuggestionsLoading extends Suggestions {}
  class SuggestionsFound extends Suggestions { final List<Place> places; }  // può essere vuota
  class SuggestionsUnavailable extends Suggestions {}   // PlaceSearchException
  class PlaceSuggester extends ValueNotifier<Suggestions> {
    PlaceSuggester(PlaceSearch search, {Duration debounce = const Duration(milliseconds: 500),
      Duration minInterval = const Duration(seconds: 1), DateTime Function() now = DateTime.now});
    void query(String text);   // chiamata a ogni modifica del campo
    void clear();              // torna a Idle e ignora le risposte in corso
  }
  ```
  Algoritmo: `query` cancella il timer; testo `trim()` < 3 → `clear()`. Altrimenti
  timer di `debounce`, poi se dall'ultima richiesta è passato meno di `minInterval`
  aspetta il resto; prima della richiesta stato `Loading`. Ogni richiesta ha un numero
  progressivo: si applica la risposta solo se è ancora l'ultima.

- [ ] **Step 1: Test che falliscono** (dentro `testWidgets`, il tempo si avanza con `tester.pump(Duration)`; `PlaceSearch` finto che registra i testi e risponde con un `Completer` controllato dal test):
  - `'sotto i 3 caratteri nessuna richiesta'`.
  - `'una sola richiesta 500 ms dopo l\'ultimo tasto'`: query "Sen", "Send", "Senda" a 100 ms l'una dall'altra; prima di 500 ms dall'ultima nessuna richiesta; dopo, una sola con "Senda".
  - `'al massimo una richiesta al secondo'`: due ricerche distinte a 600 ms → la seconda parte solo 1 s dopo la prima.
  - `'la risposta vecchia non sovrascrive la nuova'` (Review Focus 1).
  - `'cancellando il testo la risposta in ritardo è ignorata'` (Review Focus 4): stato finale `Idle`.
  - `'errore → Unavailable'`, `'lista vuota → Found([])'`.
- [ ] **Step 2:** `flutter test test/core/places/place_suggester_test.dart` → FAIL.
- [ ] **Step 3:** implementa; `dispose()` cancella il timer.
- [ ] **Step 4:** → PASS.
- [ ] **Step 5:** commit `Ricerca luoghi: suggerimenti con attesa e limite di frequenza`.

### Task 4: mappa e pagina "Scegli sulla mappa"

**Files:**
- Modify: `pubspec.yaml` (`flutter pub add maplibre_gl`); `ios/` se `pod install` richiede una versione minima (oggi 15.0)
- Create: `lib/core/map/app_map.dart` (`AppMap`, `appMapProvider`, implementazione MapLibre)
- Create: `lib/features/itinerary/data/stop_location.dart` (`initialPickerCamera`)
- Create: `lib/features/itinerary/ui/map_picker_screen.dart`
- Modify: `lib/l10n/app_it.arb`
- Test: `test/features/itinerary/stop_location_test.dart`, `test/features/itinerary/map_picker_screen_test.dart`, `test/helpers/fake_map.dart`

**Interfaces:**
- Consumes: `GeoPoint`, `StopPosition` (Task 1).
- Produces:
  ```dart
  const openFreeMapStyle = 'https://tiles.openfreemap.org/styles/liberty';
  /// Parametri della mappa: tutto ciò che serve a disegnarla, niente tipi MapLibre.
  class AppMapSpec { const AppMapSpec({required this.center, required this.zoom,
      this.marker, this.onTap, this.interactive = true});
    final GeoPoint center; final double zoom; final GeoPoint? marker;
    final ValueChanged<GeoPoint>? onTap; final bool interactive; }
  typedef AppMapBuilder = Widget Function(BuildContext context, AppMapSpec spec);
  final appMapProvider = Provider<AppMapBuilder>((ref) => _maplibreMap);   // nei test: override
  /// Inquadratura iniziale di "Scegli sulla mappa".
  ({GeoPoint center, double zoom}) initialPickerCamera({GeoPoint? current,
      DateTime? arrival, required List<Stop> stops});
  class MapPickerScreen extends ConsumerStatefulWidget {
    const MapPickerScreen({super.key, this.current, this.arrival, required this.tripId});
  }  // si apre con Navigator.push<GeoPoint>(fullscreenDialog: true); pop(GeoPoint) o pop(null)
  ```
  - `initialPickerCamera`: `current` → zoom 12; altrimenti la tappa con posizione la cui
    `arrivalDate` è più vicina ad `arrival` (o la prima con posizione se `arrival` è
    null) → zoom 10; altrimenti `GeoPoint(20, 0)` zoom 1.
  - Implementazione MapLibre: `MapLibreMap(styleString: openFreeMapStyle, …)`, segnaposto
    come cerchio (`controller.addCircle`, colore primario, raggio 8, bordo bianco 2),
    `onMapClick` → `spec.onTap`. Con `interactive: false` niente gesti. Se lo stile non
    è caricato entro 8 secondi si sovrappone `mapUnavailableOffline`.
  - `test/helpers/fake_map.dart`: un builder finto che disegna un `Container` con
    `Key('fake-map')`, mostra il marker come testo `"lat,lng"` e ha un pulsante
    `Key('fake-map-tap')` che chiama `onTap(GeoPoint(38.0, 140.0))`.
- Testi nuovi (`app_it.arb`): `mapPickerTitle` "Scegli sulla mappa",
  `mapPickerHint` "Tocca la mappa per mettere il segnaposto", `mapPickerConfirm`
  "Usa questo punto", `mapUnavailableOffline` "Mappa non disponibile offline".

- [ ] **Step 1: Test che falliscono:**
  - `stop_location_test.dart`: `'posizione attuale: zoom 12'`, `'tappa più vicina nel tempo: zoom 10'` (tre tappe, una senza posizione, `arrival` vicina alla terza), `'nessuna posizione: mondo, zoom 1'`.
  - `map_picker_screen_test.dart` (con `appMapProvider` sovrascritto dal finto):
    `'Usa questo punto disattivato finché non si tocca la mappa'`;
    `'toccando la mappa e confermando restituisce il punto'` → `pop` con `GeoPoint(38.0, 140.0)`;
    `'la X restituisce null e non cambia nulla'` (Review Focus 5, con `current` impostato).
- [ ] **Step 2:** `flutter test test/features/itinerary/stop_location_test.dart test/features/itinerary/map_picker_screen_test.dart` → FAIL.
- [ ] **Step 3:** aggiungi `maplibre_gl`, implementa, `flutter gen-l10n`.
- [ ] **Step 4:** → PASS; `flutter build ios --simulator --debug` compila (verifica che il pod di MapLibre si installi).
- [ ] **Step 5:** commit `Mappa: widget OpenFreeMap e pagina Scegli sulla mappa`.

### Task 5: nome con suggerimenti e anteprima nel modulo della tappa

**Files:**
- Create: `lib/features/itinerary/ui/stop_location_field.dart`
- Modify: `lib/features/itinerary/ui/stop_form_screen.dart`, `lib/l10n/app_it.arb`
- Test: `test/features/itinerary/stop_form_screen_test.dart`

**Interfaces:**
- Consumes: `PlaceSuggester`, `Suggestions*`, `placeSearchProvider`, `explicitPlaceSearchProvider` (Task 2, 2b, 3); `appMapProvider`, `AppMapSpec`, `MapPickerScreen` (Task 4); `GeoPoint`, `createStop/updateStop(position:)` (Task 1).
- Produces:
  ```dart
  class StopLocationField extends ConsumerStatefulWidget {
    const StopLocationField({super.key, required this.nameController,
      required this.position, required this.onPositionChanged,
      required this.tripId, this.arrival});
    final TextEditingController nameController; final GeoPoint? position;
    final ValueChanged<GeoPoint?> onPositionChanged; final String tripId; final DateTime? arrival;
  }
  ```
  Contiene il `TextFormField` del nome (stessa etichetta, `maxLength: 100`,
  `textValidator(context, max: 100)`), i suggerimenti **sotto** il campo (non in un
  overlay), l'anteprima e i comandi. Il modulo tiene `GeoPoint? _position` e lo passa a
  `createStop`/`updateStop`.
  - Suggerimento: `ListTile` con icona segnaposto, `name` in grassetto, `detail` sotto.
    Toccandolo: `nameController.text = place.name`, `onPositionChanged(place.position)`,
    `suggester.clear()`. Impostare il testo dal codice **non** deve far ripartire la
    ricerca (ignora la modifica che coincide con il nome appena scelto).
  - In fondo ai suggerimenti (stati `Loading`, `Found` e `Unavailable`) sempre le righe
    **"Cerca «testo»"** (icona lente) e "Scegli sulla mappa". "Cerca «testo»" fa **una**
    chiamata a `explicitPlaceSearchProvider.search(testo)`; mentre aspetta, la riga è
    disattivata con un indicatore; i risultati sostituiscono i suggerimenti e si
    scelgono come quelli di Photon; errore → `placeSearchUnavailable`; lista vuota →
    `placeSearchNoResults`. Un nuovo tasto nel campo torna ai suggerimenti Photon.
  - Anteprima con posizione: `AppMapSpec(center: position, zoom: 11, marker: position,
    interactive: false)` alta 140, toccabile → picker; accanto "Rimuovi posizione".
    Senza posizione: riga "Posizione da aggiungere" + "Scegli sulla mappa".
- Testi nuovi: `stopLocationMissing` "Posizione da aggiungere", `stopLocationPickOnMap`
  "Scegli sulla mappa", `stopLocationRemove` "Rimuovi posizione",
  `placeSearchUnavailable` "Ricerca non disponibile: puoi salvare la tappa e aggiungere
  la posizione più tardi", `placeSearchNoResults` "Nessun luogo trovato",
  `placeSearchExplicit` "Cerca «{text}»" (placeholder `text` String).

- [ ] **Step 1: Test che falliscono** (`placeSearchProvider` con un finto che risponde
  "Sendai / Miyagi Prefecture, Japan / GeoPoint(38.2677554, 140.8691498)"; `appMapProvider`
  finto; tempo avanzato con `tester.pump(const Duration(milliseconds: 600))`):
  - `'scrivendo compaiono i suggerimenti e sceglierne uno imposta nome e posizione'` → salvata con `lat 38.2677554`, `lng 140.8691498`, nome "Sendai".
  - `'correggere il nome dopo la scelta non toglie la posizione'` (Review Focus 2): scelgo, scrivo "Sendai centro", salvo → nome "Sendai centro", posizione presente.
  - `'senza rete: messaggio discreto e salvataggio senza posizione'` (Review Focus 3): ricerca finta che lancia `PlaceSearchException` → testo `placeSearchUnavailable`; salvo → `lat`/`lng` null, modulo chiuso.
  - `'nessun risultato'` → "Nessun luogo trovato", "Cerca «Londra»" e "Scegli sulla mappa".
  - `'Cerca «…» usa Nominatim e il risultato si sceglie'`: Photon finto trova "Londra, Brazil"; tocco "Cerca «Londra»" → `explicitPlaceSearchProvider` finto chiamato **una volta** con "Londra" e risponde "Londra / Inghilterra, Regno Unito / GeoPoint(51.5074, -0.1278)"; lo scelgo e salvo → posizione `51.5074, -0.1278`.
  - `'Scegli sulla mappa imposta la posizione'`: apre il picker, `fake-map-tap`, "Usa questo punto" → l'anteprima mostra `38.0,140.0`; salvo → posizione salvata.
  - `'in modifica: anteprima della posizione e Rimuovi posizione'` → dopo il salvataggio `lat`/`lng` null.
  - I test esistenti del modulo restano verdi (overlap, nome vuoto, emoji, errori).
- [ ] **Step 2:** `flutter test test/features/itinerary/stop_form_screen_test.dart` → FAIL.
- [ ] **Step 3:** implementa `StopLocationField` e collegalo al modulo.
- [ ] **Step 4:** `flutter test` → tutto PASS; `flutter analyze`, `dart format .` puliti.
- [ ] **Step 5:** commit `Tappe: posizione dal nome con suggerimenti o dalla mappa`.

### Task 6: segno "Posizione da aggiungere" nell'elenco Tappe + prova sul simulatore

**Files:**
- Modify: `lib/features/itinerary/ui/stops_screen.dart` (`_StopRow`)
- Test: `test/features/itinerary/stops_screen_test.dart`

**Interfaces:**
- Consumes: `StopPosition` (Task 1), testo `stopLocationMissing` (Task 5).

- [ ] **Step 1: Test che fallisce:** `'una tappa senza posizione lo dice'`: due tappe, una con posizione → "Posizione da aggiungere" compare una volta, sulla riga della tappa senza.
- [ ] **Step 2:** `flutter test test/features/itinerary/stops_screen_test.dart` → FAIL.
- [ ] **Step 3:** nel sottotitolo di `_StopRow`, sotto date e notti, una seconda riga con
  `Icons.location_off_outlined` (16) e `stopLocationMissing` in `onSurfaceVariant`,
  solo se `stop.position == null`.
- [ ] **Step 4:** `flutter test` → PASS; `flutter analyze`, `dart format .` puliti.
- [ ] **Step 5:** prova sul simulatore (iPhone 18 Pro): "Monaco di Baviera" → "Cerca «Monaco di Baviera»" → risultato in italiano; nuova tappa scrivendo "Sendai" → suggerimenti in inglese, scelta, anteprima Liberty con il segnaposto; "Scegli sulla mappa" con tocco e conferma; modalità aereo → riga "Ricerca non disponibile…" e salvataggio riuscito; elenco Tappe con "Posizione da aggiungere".
- [ ] **Step 6:** commit `Tappe: segno Posizione da aggiungere`.
