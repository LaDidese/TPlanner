import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/features/itinerary/ui/stop_colors.dart';

void main() {
  final colors = ColorScheme.fromSeed(seedColor: Colors.teal);
  final now = DateTime.utc(2027);

  Stop stop(String id, int arrival) => Stop(
    id: id,
    tripId: 't',
    name: id,
    arrivalDate: DateTime.utc(2027, 5, arrival),
    departureDate: DateTime.utc(2027, 5, arrival + 1),
    notes: '',
    createdAt: now,
    updatedAt: now,
  );

  test('il colore dipende dalla posizione nell\'elenco completo', () {
    // Pisa può essere fuori dalle date del viaggio: conta lo stesso,
    // così Firenze ha lo stesso colore in Tappe e in Itinerario.
    final stops = [stop('Pisa', 10), stop('Firenze', 13)];
    expect(stopColorIn(colors, stops[0], stops), colors.primary);
    expect(stopColorIn(colors, stops[1], stops), colors.secondary);
  });

  test('senza tappa: grigio', () {
    expect(stopColorIn(colors, null, const []), colors.outline);
  });
}
