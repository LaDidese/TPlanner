import 'package:material_ui/material_ui.dart';

import 'package:tplanner/core/map/app_map.dart';
import 'package:tplanner/core/map/geo_point.dart';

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
