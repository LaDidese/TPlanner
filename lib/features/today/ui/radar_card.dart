import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/app/theme.dart';
import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/core/map/geo_point.dart';
import 'package:tplanner/core/map/radar_map.dart';
import 'package:tplanner/core/utils/external_links.dart';
import 'package:tplanner/l10n/app_localizations.dart';

import '../data/radar_source.dart';

/// Durata di un fotogramma dell'animazione.
const radarFrameDuration = Duration(milliseconds: 500);

/// Pausa sull'ultimo fotogramma prima di ricominciare.
const radarLastFramePause = Duration(milliseconds: 1500);

/// Durata di un fotogramma durante il "riscaldamento": il primo giro dopo
/// un nuovo elenco di fotogrammi o dopo uno spostamento della mappa.
/// MapLibre non scarica le tessere dei layer trasparenti finché non
/// diventano visibili: un giro più lento evita fotogrammi vuoti.
const radarWarmUpFrameDuration = Duration(seconds: 1);

/// Zoom iniziale della mappa del radar.
const _initialZoom = 6.0;

/// Spessore della barra di avanzamento.
const _progressThickness = 8.0;

/// Lato del pulsante ▶/⏸.
const _playSize = 56.0;

/// Card del radar della pioggia, centrata sulla tappa: card
/// `surfaceContainer` raggio 28 con la mappa (raggio 20), il pulsante ▶/⏸
/// da 56 `primary`, la barra di avanzamento spessa 8 e "Apri in Windy".
///
/// Con la tappa senza coordinate mostra solo l'invito ad aggiungerle.
class RadarCard extends ConsumerStatefulWidget {
  const RadarCard({
    super.key,
    required this.stop,
    required this.onAddPosition,
    this.mapHeight = 200,
  });

  /// Tappa su cui centrare il radar (il chiamante non mette la card se manca).
  final Stop? stop;

  /// Chiamata da "Aggiungi la posizione della tappa".
  final VoidCallback onAddPosition;

  final double mapHeight;

  @override
  ConsumerState<RadarCard> createState() => _RadarCardState();
}

class _RadarCardState extends ConsumerState<RadarCard> {
  int _index = 0;
  bool _playing = true;
  int _frameCount = 0;
  Timer? _timer;

  /// Passi dell'animazione ancora da fare a passo lento (riscaldamento).
  int _warmSteps = 0;

  /// Orari dei fotogrammi attuali, per riconoscere un elenco nuovo.
  List<DateTime> _frameTimes = const [];

  /// Falso quando la pagina non si vede (TickerMode spento: Oggi nascosta
  /// nell'IndexedStack o coperta da un form): l'animazione si ferma.
  bool _ticking = true;

  /// Ascolto dei fotogrammi, attivo solo se la tappa ha una posizione.
  ProviderSubscription<AsyncValue<RadarFrames>>? _framesSub;

  @override
  void initState() {
    super.initState();
    _syncFramesSubscription();
  }

  @override
  void didUpdateWidget(RadarCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncFramesSubscription();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final ticking = TickerMode.valuesOf(context).enabled;
    if (ticking == _ticking) return;
    _ticking = ticking;
    // Spento: _schedule annulla il timer; acceso: riprende il giro.
    _schedule();
  }

  /// Si iscrive ai fotogrammi solo con la posizione della tappa: senza,
  /// la card mostra solo l'invito e il radar non si scarica.
  void _syncFramesSubscription() {
    final wanted = widget.stop?.position != null;
    if (wanted && _framesSub == null) {
      // Ascolto i fotogrammi per far partire (o correggere) l'animazione
      // quando arrivano, senza effetti collaterali dentro build.
      _framesSub = ref.listenManual<AsyncValue<RadarFrames>>(
        radarFramesProvider,
        (_, next) => _onFrames(next),
        fireImmediately: true,
      );
    } else if (!wanted && _framesSub != null) {
      _framesSub!.close();
      _framesSub = null;
      _timer?.cancel();
      _timer = null;
      _frameTimes = const [];
      _frameCount = 0;
      _index = 0;
    }
  }

  void _onFrames(AsyncValue<RadarFrames> next) {
    final frames = next.value?.frames ?? const <RadarFrame>[];
    final times = [for (final f in frames) f.time];
    if (listEquals(times, _frameTimes)) return;
    _frameTimes = times;
    // Elenco nuovo: un giro intero a passo lento.
    _warmSteps = frames.length;
    final count = frames.length;
    if (count == _frameCount) return;
    setState(() {
      _frameCount = count;
      if (_index >= count) _index = 0;
    });
    _schedule();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  /// Programma il prossimo passo dell'animazione (un timer alla volta).
  void _schedule() {
    _timer?.cancel();
    _timer = null;
    if (!_playing || !_ticking || _frameCount < 2) return;
    final last = _index >= _frameCount - 1;
    final delay = last
        ? radarLastFramePause
        : _warmSteps > 0
        ? radarWarmUpFrameDuration
        : radarFrameDuration;
    _timer = Timer(delay, () {
      if (!mounted) return;
      if (_warmSteps > 0) _warmSteps--;
      setState(() => _index = last ? 0 : _index + 1);
      _schedule();
    });
  }

  /// Tessere da riscaldare (zona nuova o stile ricaricato): un giro a
  /// passo lento, a partire dal fotogramma attuale.
  void _onNeedsWarmUp() {
    _warmSteps = _frameCount;
    _schedule();
  }

  void _togglePlay() {
    setState(() => _playing = !_playing);
    _schedule();
  }

  @override
  Widget build(BuildContext context) {
    final stop = widget.stop;
    if (stop == null) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final position = stop.position;

    // Card grande surfaceContainer, raggio 28, senza bordo.
    return Card(
      color: colors.surfaceContainer,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(AppShapes.extraLarge)),
      ),
      child: position == null
          ? ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 20),
              leading: const Icon(Icons.add_location_alt_outlined),
              title: Text(l10n.radarAddPosition),
              onTap: widget.onAddPosition,
            )
          : _withPosition(context, position),
    );
  }

  Widget _withPosition(BuildContext context, GeoPoint position) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final async = ref.watch(radarFramesProvider);
    final data = async.value;
    final frames = data?.frames ?? const <RadarFrame>[];
    final index = frames.isEmpty ? 0 : _index.clamp(0, frames.length - 1);
    final failed = async.hasError && data == null;

    final Widget map;
    if (failed) {
      map = RadarUnavailableNotice(text: l10n.radarUnavailable);
    } else {
      final buildMap = ref.watch(radarMapProvider);
      final label = frames.isEmpty
          ? l10n.radarTitle
          : l10n.radarTitleAt(
              DateFormat('HH:mm').format(frames[index].time.toLocal()),
            );
      map = Stack(
        fit: StackFit.expand,
        children: [
          // La mappa è decorativa per VoiceOver.
          ExcludeSemantics(
            child: buildMap(
              context,
              RadarMapSpec(
                center: position,
                zoom: _initialZoom,
                maxZoom: (data?.maxZoom ?? 7).toDouble(),
                frames: frames,
                frameIndex: index,
                onNeedsWarmUp: _onNeedsWarmUp,
              ),
            ),
          ),
          Positioned(
            left: 8,
            top: 8,
            child: _MapChip(text: label, style: theme.textTheme.labelMedium),
          ),
          // Crediti del radar e della mappa: sempre visibili, su due righe
          // se lo spazio non basta (mai troncati).
          Positioned(
            left: 8,
            right: 8,
            bottom: 8,
            child: Align(
              alignment: Alignment.bottomRight,
              child: _MapChip(
                text: [
                  if (data != null) data.attribution,
                  l10n.radarMapCredits,
                ].join(' · '),
                style: theme.textTheme.labelSmall,
              ),
            ),
          ),
          if (data == null)
            const Center(
              child: SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
        ],
      );
    }

    final small = theme.textTheme.labelSmall?.copyWith(
      color: colors.onSurfaceVariant,
    );
    final controls = Row(
      children: [
        // ▶/⏸ quadrato-arrotondato da 56, pieno primary.
        IconButton.filled(
          style: IconButton.styleFrom(
            fixedSize: const Size.square(_playSize),
            backgroundColor: colors.primary,
            foregroundColor: colors.onPrimary,
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.all(
                Radius.circular(AppShapes.squareButton),
              ),
            ),
          ),
          tooltip: _playing ? l10n.radarPause : l10n.radarPlay,
          onPressed: frames.length < 2 ? null : _togglePlay,
          icon: Icon(
            _playing ? Icons.pause_outlined : Icons.play_arrow_outlined,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LinearProgressIndicator(
                value: frames.length < 2 ? 0 : index / (frames.length - 1),
                minHeight: _progressThickness,
                // Estremi tondi: metà dello spessore.
                borderRadius: BorderRadius.circular(_progressThickness / 2),
              ),
              const SizedBox(height: 6),
              // Flexible: se lo spazio è poco le etichette sfumano invece
              // di far sforare la riga.
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(child: _ProgressLabel(l10n.radarPastLabel, small)),
                  Flexible(child: _ProgressLabel(l10n.radarNowLabel, small)),
                ],
              ),
            ],
          ),
        ),
      ],
    );
    final windy = FilledButton.tonalIcon(
      onPressed: () =>
          ref.read(externalLinkProvider)(windyUri(position.lat, position.lng)),
      icon: const Icon(Icons.open_in_new_outlined),
      label: Text(l10n.radarOpenWindy),
    );
    // Con spazio a sufficienza "Apri in Windy" sta sulla riga dei
    // controlli (la card resta bassa e Adesso entra nello schermo di un
    // iPhone SE); con schermo stretto o testo grande va sotto.
    final inline =
        MediaQuery.textScalerOf(context).scale(1) <= 1.3 &&
        MediaQuery.sizeOf(context).width >= 360;

    // Dentro la card: 8 di margine, mappa con raggio 20, sotto i
    // controlli (e "Apri in Windy" sulla stessa riga o sotto).
    return Padding(
      padding: const EdgeInsets.all(8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(AppShapes.inset),
            child: SizedBox(height: widget.mapHeight, child: map),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
            child: inline
                ? Row(
                    children: [
                      Expanded(child: controls),
                      const SizedBox(width: 8),
                      windy,
                    ],
                  )
                : controls,
          ),
          if (!inline)
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.only(top: 8, right: 4),
                child: windy,
              ),
            ),
        ],
      ),
    );
  }
}

/// Etichetta sotto la barra di avanzamento, su una riga sola.
class _ProgressLabel extends StatelessWidget {
  const _ProgressLabel(this.text, this.style);

  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: style,
    maxLines: 1,
    softWrap: false,
    overflow: TextOverflow.fade,
  );
}

/// Etichetta leggibile sopra la mappa.
class _MapChip extends StatelessWidget {
  const _MapChip({required this.text, this.style});

  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(AppShapes.small),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Text(
          text,
          textAlign: TextAlign.end,
          style: style?.copyWith(color: colors.onSurface),
        ),
      ),
    );
  }
}
