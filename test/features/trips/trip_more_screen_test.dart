import 'dart:ui' show Size;

import 'package:flutter_test/flutter_test.dart';

import 'package:tplanner/core/widgets/list_block.dart';
import 'package:tplanner/core/widgets/page_title.dart';
import 'package:tplanner/features/trips/ui/trip_more_screen.dart';

import '../../helpers/themed_app.dart';

void main() {
  testWidgets('Altro: titolo grande e voci in un blocco di lista', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320 * 3, 640 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(themedApp(const TripMoreScreen(tripId: 't1')));

    expect(find.widgetWithText(PageTitle, 'Altro'), findsOneWidget);
    expect(find.byType(ListBlock), findsOneWidget);
    expect(find.text('Documenti'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
