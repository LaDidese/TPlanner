import 'package:material_ui/material_ui.dart';

import 'package:tplanner/core/map/app_map.dart';
import 'package:tplanner/core/map/geo_point.dart';
import 'package:tplanner/core/map/trip_map.dart';

/// Mappa finta per i test: MapLibre non si può disegnare nei test dei widget.
///
/// Mostra il segnaposto come testo "lat,lng" e ha un pulsante che simula
/// un tocco sulla mappa nel punto (38.0, 140.0).
Widget fakeMapBuilder(BuildContext context, AppMapSpec spec) {
  final marker = spec.marker;
  return Container(
    key: const Key('fake-map'),
    color: const Color(0xFFCCDDEE),
    child: Column(
      children: [
        if (marker != null) Text('${marker.lat},${marker.lng}'),
        TextButton(
          key: const Key('fake-map-tap'),
          onPressed: spec.onTap == null
              ? null
              : () => spec.onTap!(const GeoPoint(38.0, 140.0)),
          child: const Text('tocca'),
        ),
      ],
    ),
  );
}

/// Mappa del viaggio finta: un pulsante per tappa (col suo numero), uno per
/// il tocco sulla mappa e il testo "fit N" con l'ultima richiesta di inquadratura.
Widget fakeTripMapBuilder(BuildContext context, TripMapSpec spec) {
  return Container(
    key: const Key('fake-trip-map'),
    color: const Color(0xFFCCDDEE),
    child: Column(
      children: [
        for (final s in spec.stops)
          TextButton(
            key: Key('fake-stop-${s.id}'),
            onPressed: () => spec.onStopTap?.call(s.id),
            child: Text('${s.number}'),
          ),
        TextButton(
          key: const Key('fake-trip-map-tap'),
          onPressed: () => spec.onMapTap?.call(),
          child: const Text('tocca mappa'),
        ),
        Text('fit ${spec.fitRequest}'),
      ],
    ),
  );
}
