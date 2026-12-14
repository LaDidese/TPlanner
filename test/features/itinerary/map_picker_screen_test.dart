import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/core/widgets/round_back_button.dart';
import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/core/map/app_map.dart';
import 'package:tplanner/core/map/geo_point.dart';
import 'package:tplanner/features/itinerary/ui/map_picker_screen.dart';
import 'package:tplanner/features/trips/data/trip_providers.dart';

import '../../helpers/fake_map.dart';
import '../../helpers/localized_app.dart';
import '../../helpers/settle.dart';

void main() {
  late AppDatabase db;
  // Valore restituito dalla pagina quando si chiude.
  GeoPoint? result;
  var popped = false;

  /// Apre la pagina sopra una pagina vuota, come farà il modulo tappa.
  Future<void> open(WidgetTester tester, {GeoPoint? current}) async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    db = AppDatabase(NativeDatabase.memory());
    result = null;
    popped = false;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          appMapProvider.overrideWithValue(fakeMapBuilder),
        ],
        child: localizedApp(const Scaffold(body: Text('Pagina sotto'))),
      ),
    );
    tester
        .state<NavigatorState>(find.byType(Navigator))
        .push<GeoPoint>(
          MaterialPageRoute<GeoPoint>(
            fullscreenDialog: true,
            builder: (_) => MapPickerScreen(tripId: 'x', current: current),
          ),
        )
        .then((value) {
          result = value;
          popped = true;
        });
    await settle(tester);
  }

  Finder confirmButton() =>
      find.widgetWithText(FilledButton, 'Usa questo punto');

  testWidgets('Usa questo punto disattivato finché non si tocca la mappa', (
    tester,
  ) async {
    await open(tester);

    expect(find.text('Scegli sulla mappa'), findsOneWidget);
    expect(
      find.text('Tocca la mappa per mettere il segnaposto'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('fake-map')), findsOneWidget);
    expect(tester.widget<FilledButton>(confirmButton()).onPressed, isNull);
    await closeDatabase(tester, db.close);
  });

  testWidgets('toccando la mappa e confermando restituisce il punto', (
    tester,
  ) async {
    await open(tester);

    await tester.tap(find.byKey(const Key('fake-map-tap')));
    await settle(tester);
    expect(find.text('38.0,140.0'), findsOneWidget);
    expect(tester.widget<FilledButton>(confirmButton()).onPressed, isNotNull);

    await tester.tap(confirmButton());
    await settle(tester);

    expect(popped, isTrue);
    expect(result, const GeoPoint(38.0, 140.0));
    await closeDatabase(tester, db.close);
  });

  testWidgets('la X restituisce null e non cambia nulla', (tester) async {
    await open(tester, current: const GeoPoint(43.7, 11.2));

    // Il segnaposto parte dalla posizione attuale.
    expect(find.text('43.7,11.2'), findsOneWidget);
    await tester.tap(find.byKey(const Key('fake-map-tap')));
    await settle(tester);
    await tester.tap(find.byType(RoundBackButton));
    await settle(tester);

    expect(popped, isTrue);
    expect(result, isNull);
    await closeDatabase(tester, db.close);
  });
}
