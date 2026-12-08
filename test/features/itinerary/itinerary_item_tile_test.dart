import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/features/itinerary/data/itinerary_items_table.dart';
import 'package:tplanner/features/itinerary/ui/itinerary_item_tile.dart';

import '../../helpers/localized_app.dart';

ItineraryItem sampleItem({int? minutes = 492, String place = 'Roma Termini'}) =>
    ItineraryItem(
      id: 'item-1',
      createdAt: DateTime.utc(2027, 5, 1),
      updatedAt: DateTime.utc(2027, 5, 1),
      tripId: 'trip-1',
      date: DateTime.utc(2027, 5, 14),
      startMinutes: minutes,
      kind: ItemKind.transport,
      title: 'Treno per Firenze',
      place: place,
      notes: '',
    );

Future<void> pumpTile(
  WidgetTester tester,
  ItineraryItem item, {
  VoidCallback? onTap,
  VoidCallback? onTicketTap,
}) {
  return tester.pumpWidget(
    localizedApp(
      Scaffold(
        body: ItineraryItemTile(
          item: item,
          onTap: onTap,
          onTicketTap: onTicketTap,
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('mostra orario, titolo e luogo', (tester) async {
    await pumpTile(tester, sampleItem());

    expect(find.text('08:12'), findsOneWidget);
    expect(find.text('Treno per Firenze'), findsOneWidget);
    expect(find.text('Roma Termini'), findsOneWidget);
    expect(find.byIcon(itemKindIcon(ItemKind.transport)), findsOneWidget);
  });

  testWidgets('senza orario e senza luogo: niente ora e niente sottotitolo', (
    tester,
  ) async {
    await pumpTile(tester, sampleItem(minutes: null, place: ''));

    expect(find.textContaining(':'), findsNothing);
    expect(find.text('Treno per Firenze'), findsOneWidget);
  });

  testWidgets('senza onTicketTap non c\'è l\'iconcina', (tester) async {
    await pumpTile(tester, sampleItem());

    expect(find.byIcon(Icons.confirmation_number_outlined), findsNothing);
  });

  testWidgets(
    'con onTicketTap mostra l\'iconcina e la chiama al tocco, senza chiamare onTap',
    (tester) async {
      var ticketTaps = 0;
      var rowTaps = 0;
      await pumpTile(
        tester,
        sampleItem(),
        onTap: () => rowTaps++,
        onTicketTap: () => ticketTaps++,
      );

      expect(find.byTooltip('Apri il biglietto'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.confirmation_number_outlined));
      expect(ticketTaps, 1);
      expect(rowTaps, 0);

      await tester.tap(find.text('Treno per Firenze'));
      expect(rowTaps, 1);
    },
  );
}
