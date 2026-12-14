import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/core/map/app_map.dart';
import 'package:tplanner/core/map/geo_point.dart';
import 'package:tplanner/core/widgets/round_back_button.dart';
import 'package:tplanner/features/itinerary/data/itinerary_providers.dart';
import 'package:tplanner/features/itinerary/data/stop_location.dart';
import 'package:tplanner/l10n/app_localizations.dart';

/// Pagina "Scegli sulla mappa": si tocca la mappa per mettere un segnaposto
/// e si conferma. Restituisce il [GeoPoint] scelto, oppure null se si chiude
/// con la X (con `Navigator.push<GeoPoint>`).
class MapPickerScreen extends ConsumerStatefulWidget {
  const MapPickerScreen({
    super.key,
    this.current,
    this.arrival,
    required this.tripId,
  });

  /// Posizione già scelta per la tappa, se c'è.
  final GeoPoint? current;

  /// Giorno di arrivo della tappa: serve a inquadrare la tappa più vicina.
  final DateTime? arrival;

  final String tripId;

  @override
  ConsumerState<MapPickerScreen> createState() => _MapPickerScreenState();
}

class _MapPickerScreenState extends ConsumerState<MapPickerScreen> {
  /// Punto toccato dall'utente (null finché non tocca la mappa).
  GeoPoint? _picked;

  /// L'inquadratura si calcola una sola volta: le tappe che arrivano dopo
  /// non devono spostare la mappa sotto le dita.
  ({GeoPoint center, double zoom})? _camera;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final stops = ref.watch(stopsProvider(widget.tripId));
    final buildMap = ref.watch(appMapProvider);

    // Aspetto le tappe (la prima volta) per scegliere l'inquadratura.
    final camera =
        _camera ??
        (stops.hasValue || stops.hasError
            ? _camera = initialPickerCamera(
                current: widget.current,
                arrival: widget.arrival,
                stops: stops.value ?? const [],
              )
            : null);

    return Scaffold(
      appBar: AppBar(
        leading: const RoundBackButton.close(),
        title: Text(l10n.mapPickerTitle),
      ),
      body: camera == null
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Expanded(
                  child: buildMap(
                    context,
                    AppMapSpec(
                      center: camera.center,
                      zoom: camera.zoom,
                      marker: _picked ?? widget.current,
                      onTap: (point) => setState(() => _picked = point),
                    ),
                  ),
                ),
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          l10n.mapPickerHint,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                        ),
                        const SizedBox(height: 12),
                        // Pieno, a tutta larghezza, alto 48 (come "Salva").
                        FilledButton(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size.fromHeight(48),
                          ),
                          onPressed: _picked == null
                              ? null
                              : () => Navigator.of(context).pop(_picked),
                          child: Text(l10n.mapPickerConfirm),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
