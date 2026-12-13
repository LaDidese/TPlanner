import 'dart:async';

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

/// Zoom iniziale della mappa del radar.
const _initialZoom = 6.0;

/// Card del radar della pioggia, centrata sulla tappa.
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

  @override
  void initState() {
    super.initState();
    // Ascolto i fotogrammi per far partire (o correggere) l'animazione
    // quando arrivano, senza effetti collaterali dentro build.
    ref.listenManual<AsyncValue<RadarFrames>>(radarFramesProvider, (_, next) {
      final count = next.value?.frames.length ?? 0;
      if (count == _frameCount) return;
      setState(() {
        _frameCount = count;
        if (_index >= count) _index = 0;
      });
      _schedule();
    }, fireImmediately: true);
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
    if (!_playing || _frameCount < 2) return;
    final last = _index >= _frameCount - 1;
    _timer = Timer(last ? radarLastFramePause : radarFrameDuration, () {
      if (!mounted) return;
      setState(() => _index = last ? 0 : _index + 1);
      _schedule();
    });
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

    return Card.outlined(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppShapes.large),
        side: BorderSide(color: colors.outlineVariant),
      ),
      child: position == null
          ? ListTile(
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
              ),
            ),
          ),
          Positioned(
            left: 8,
            top: 8,
            child: _MapChip(text: label, style: theme.textTheme.labelMedium),
          ),
          if (data != null)
            Positioned(
              right: 8,
              bottom: 8,
              child: _MapChip(
                text: data.attribution,
                style: theme.textTheme.labelSmall,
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(height: widget.mapHeight, child: map),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 12, 0),
          child: Row(
            children: [
              SizedBox.square(
                dimension: 44,
                child: IconButton(
                  padding: EdgeInsets.zero,
                  tooltip: _playing ? l10n.radarPause : l10n.radarPlay,
                  onPressed: frames.length < 2 ? null : _togglePlay,
                  icon: Icon(
                    _playing ? Icons.pause_outlined : Icons.play_arrow_outlined,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    LinearProgressIndicator(
                      value: frames.length < 2
                          ? 0
                          : index / (frames.length - 1),
                      borderRadius: BorderRadius.circular(2),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(l10n.radarPastLabel, style: small),
                        Text(l10n.radarNowLabel, style: small),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: Padding(
            padding: const EdgeInsets.only(right: 4, bottom: 4),
            child: TextButton.icon(
              onPressed: () => ref.read(externalLinkProvider)(
                windyUri(position.lat, position.lng),
              ),
              icon: const Icon(Icons.open_in_new_outlined),
              label: Text(l10n.radarOpenWindy),
            ),
          ),
        ),
      ],
    );
  }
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
        child: Text(text, style: style?.copyWith(color: colors.onSurface)),
      ),
    );
  }
}
