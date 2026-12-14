import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/app/theme.dart';
import 'package:tplanner/core/map/app_map.dart';
import 'package:tplanner/core/map/geo_point.dart';
import 'package:tplanner/core/places/place_search.dart';
import 'package:tplanner/core/places/place_suggester.dart';
import 'package:tplanner/core/widgets/text_validation.dart';
import 'package:tplanner/features/itinerary/ui/map_picker_screen.dart';
import 'package:tplanner/l10n/app_localizations.dart';

/// Campo del nome della tappa con i suggerimenti di luoghi, l'anteprima
/// della posizione e i comandi per sceglierla o toglierla.
///
/// La posizione non è "posseduta" da questo widget: la tiene il modulo
/// ([position]) e questo widget la cambia solo chiamando [onPositionChanged]
/// (come una funzione C che riceve un valore e un callback per aggiornarlo).
class StopLocationField extends ConsumerStatefulWidget {
  const StopLocationField({
    super.key,
    required this.nameController,
    required this.position,
    required this.onPositionChanged,
    required this.tripId,
    this.arrival,
  });

  final TextEditingController nameController;
  final GeoPoint? position;
  final ValueChanged<GeoPoint?> onPositionChanged;
  final String tripId;

  /// Giorno di arrivo della tappa: aiuta la pagina della mappa a inquadrare.
  final DateTime? arrival;

  @override
  ConsumerState<StopLocationField> createState() => _StopLocationFieldState();
}

class _StopLocationFieldState extends ConsumerState<StopLocationField> {
  /// Intervallo minimo tra due ricerche esplicite (regola di Nominatim).
  static const _explicitInterval = Duration(seconds: 1);

  late final PlaceSuggester _suggester;

  /// Ultimo testo visto nel campo. Il controller avvisa anche quando cambia
  /// solo il cursore: confrontando il testo reagisco solo ai veri cambi.
  /// Serve anche a non ricercare il nome scritto dal codice (scelta di un
  /// suggerimento, nome caricato in modifica).
  late String _lastText;

  /// Risultato della ricerca esplicita ("Cerca «…»"); se non è null
  /// sostituisce i suggerimenti finché non si preme un altro tasto.
  Suggestions? _explicit;

  /// Richiesta esplicita in volo: la riga "Cerca «…»" è disattivata.
  bool _explicitInFlight = false;

  /// Testo di una ricerca esplicita in attesa che passi il secondo minimo.
  String? _explicitQueued;

  /// Attivo per un secondo dopo l'avvio di ogni ricerca esplicita.
  Timer? _explicitCooldown;

  /// Numero progressivo: una risposta esplicita si mostra solo se nel
  /// frattempo non è cambiato il testo (stessa idea del suggeritore).
  int _explicitGeneration = 0;

  bool get _explicitBusy => _explicitInFlight || _explicitQueued != null;

  @override
  void initState() {
    super.initState();
    _suggester = PlaceSuggester(ref.read(placeSearchProvider));
    _suggester.addListener(_onSuggestions);
    _lastText = widget.nameController.text;
    widget.nameController.addListener(_onTextChanged);
  }

  @override
  void dispose() {
    widget.nameController.removeListener(_onTextChanged);
    _suggester.removeListener(_onSuggestions);
    _suggester.dispose();
    _explicitCooldown?.cancel();
    super.dispose();
  }

  void _onSuggestions() => setState(() {});

  void _onTextChanged() {
    final text = widget.nameController.text;
    if (text == _lastText) return;
    _lastText = text;
    // Un nuovo tasto: si torna ai suggerimenti di Photon e una ricerca
    // esplicita in attesa non ha più senso.
    setState(() {
      _explicit = null;
      _explicitQueued = null;
      _explicitGeneration++;
    });
    _suggester.query(text);
  }

  /// Toccato un luogo (da Photon o da Nominatim): nome e posizione.
  void _choose(Place place) {
    // Aggiorno prima _lastText: così il listener vede "nessun cambio" e
    // non fa partire una nuova ricerca per il nome appena scelto.
    _lastText = place.name;
    widget.nameController.text = place.name;
    widget.onPositionChanged(place.position);
    _closeSuggestions();
    FocusScope.of(context).unfocus();
  }

  void _closeSuggestions() {
    _suggester.clear();
    setState(() {
      _explicit = null;
      _explicitQueued = null;
      _explicitGeneration++;
    });
  }

  /// Tocco su "Cerca «…»": una sola richiesta a Nominatim, mai due entro
  /// un secondo (se il secondo non è passato, la richiesta aspetta).
  void _searchExplicit(String text) {
    if (_explicitBusy) return;
    if (_explicitCooldown?.isActive ?? false) {
      setState(() => _explicitQueued = text);
    } else {
      _runExplicit(text);
    }
  }

  void _onCooldownEnd() {
    final queued = _explicitQueued;
    if (queued == null || !mounted) return;
    _explicitQueued = null;
    _runExplicit(queued);
  }

  Future<void> _runExplicit(String text) async {
    final mine = ++_explicitGeneration;
    final search = ref.read(explicitPlaceSearchProvider);
    _explicitCooldown = Timer(_explicitInterval, _onCooldownEnd);
    setState(() => _explicitInFlight = true);
    Suggestions result;
    try {
      result = SuggestionsFound(await search.search(text));
    } catch (_) {
      // Ogni errore diventa "ricerca non disponibile", come per Photon.
      result = const SuggestionsUnavailable();
    }
    if (!mounted) return;
    setState(() {
      _explicitInFlight = false;
      if (mine == _explicitGeneration) _explicit = result;
    });
  }

  /// Apre "Scegli sulla mappa"; null (chiusa con la X) non cambia niente.
  Future<void> _pickOnMap() async {
    final picked = await Navigator.of(context).push<GeoPoint>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => MapPickerScreen(
          tripId: widget.tripId,
          current: widget.position,
          arrival: widget.arrival,
        ),
      ),
    );
    if (picked == null || !mounted) return;
    widget.onPositionChanged(picked);
    _closeSuggestions();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // I risultati espliciti (arrivati) hanno la precedenza sui suggerimenti.
    final shown = _explicit ?? _suggester.value;
    final panelOpen = shown is! SuggestionsIdle;
    final position = widget.position;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextFormField(
          controller: widget.nameController,
          decoration: InputDecoration(
            labelText: l10n.stopFormName,
            hintText: l10n.stopFormNameHint,
          ),
          textCapitalization: TextCapitalization.words,
          maxLength: 100,
          validator: textValidator(context, max: 100),
        ),
        if (panelOpen) _buildPanel(context, shown),
        if (position != null)
          _buildPreview(context, position)
        // Senza posizione: la riga "da aggiungere" (non quando i
        // suggerimenti sono aperti, che offrono già "Scegli sulla mappa").
        else if (!panelOpen)
          _buildMissing(context),
      ],
    );
  }

  /// I suggerimenti sotto il campo, con in fondo "Cerca «…»" e
  /// "Scegli sulla mappa".
  Widget _buildPanel(BuildContext context, Suggestions shown) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final text = widget.nameController.text.trim();

    Widget message(String text) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Text(
        text,
        style: theme.textTheme.bodyMedium?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );

    return Column(
      // Chiave fissa: senza, Flutter potrebbe scambiare pannello e anteprima
      // e ricreare la mappa ogni volta che il pannello si apre o si chiude.
      key: const ValueKey('stop-location-panel'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // `switch` su una classe sealed: il compilatore controlla che
        // tutti i casi siano coperti.
        ...switch (shown) {
          SuggestionsIdle() => const <Widget>[],
          SuggestionsLoading() => const [LinearProgressIndicator()],
          SuggestionsUnavailable() => [message(l10n.placeSearchUnavailable)],
          SuggestionsFound(places: final places) when places.isEmpty => [
            message(l10n.placeSearchNoResults),
          ],
          SuggestionsFound(places: final places) => [
            for (final place in places)
              ListTile(
                leading: const Icon(Icons.place_outlined),
                // Il titolo è già titleMedium (16, peso 600) dal tema.
                title: Text(place.name),
                subtitle: place.detail.isEmpty ? null : Text(place.detail),
                onTap: () => _choose(place),
              ),
          ],
        },
        ListTile(
          leading: _explicitBusy
              ? const SizedBox.square(
                  dimension: 24,
                  child: Padding(
                    padding: EdgeInsets.all(2),
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              : const Icon(Icons.search),
          title: Text(l10n.placeSearchExplicit(text)),
          enabled: !_explicitBusy,
          onTap: () => _searchExplicit(text),
        ),
        ListTile(
          leading: const Icon(Icons.map_outlined),
          title: Text(l10n.stopLocationPickOnMap),
          onTap: _pickOnMap,
        ),
      ],
    );
  }

  /// Anteprima della posizione: una mappa ferma, toccabile per cambiarla.
  Widget _buildPreview(BuildContext context, GeoPoint position) {
    final l10n = AppLocalizations.of(context);
    final buildMap = ref.watch(appMapProvider);
    return Column(
      key: const ValueKey('stop-location-preview'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 140,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppShapes.medium),
            child: Stack(
              fit: StackFit.expand,
              children: [
                buildMap(
                  context,
                  AppMapSpec(
                    center: position,
                    zoom: 11,
                    marker: position,
                    interactive: false,
                  ),
                ),
                // Strato trasparente sopra la mappa: prende il tocco e
                // apre la pagina "Scegli sulla mappa".
                Material(
                  type: MaterialType.transparency,
                  child: InkWell(onTap: _pickOnMap),
                ),
              ],
            ),
          ),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: () => widget.onPositionChanged(null),
            icon: const Icon(Icons.location_off_outlined),
            label: Text(l10n.stopLocationRemove),
          ),
        ),
      ],
    );
  }

  /// Riga mostrata quando la tappa non ha ancora una posizione.
  Widget _buildMissing(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    // Wrap: con il testo grande "Scegli sulla mappa" va sotto invece di
    // schiacciare la frase o sforare.
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      alignment: WrapAlignment.spaceBetween,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 8,
          children: [
            Icon(
              Icons.location_off_outlined,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            Flexible(
              child: Text(
                l10n.stopLocationMissing,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
        TextButton.icon(
          onPressed: _pickOnMap,
          icon: const Icon(Icons.map_outlined),
          label: Text(l10n.stopLocationPickOnMap),
        ),
      ],
    );
  }
}
