import 'package:material_ui/material_ui.dart';

import 'package:flutter_test/flutter_test.dart';

import 'package:tplanner/core/widgets/list_block.dart';
import 'package:tplanner/core/widgets/page_title.dart';
import 'package:tplanner/features/trips/ui/trip_more_screen.dart';

import '../../helpers/themed_app.dart';

void main() {
  testWidgets(
    'Altro: titolo grande e voci in un blocco, a 320 px con testo 1,5x',
    (tester) async {
      tester.view.physicalSize = const Size(320 * 3, 640 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        themedApp(
          MediaQuery.withClampedTextScaling(
            minScaleFactor: 1.5,
            maxScaleFactor: 1.5,
            child: const TripMoreScreen(tripId: 't1'),
          ),
        ),
      );

      expect(find.widgetWithText(PageTitle, 'Altro'), findsOneWidget);
      expect(find.byType(ListBlock), findsOneWidget);
      expect(find.text('Documenti'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
