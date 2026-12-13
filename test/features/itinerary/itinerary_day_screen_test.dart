import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:tplanner/features/itinerary/data/itinerary_providers.dart';
import 'package:tplanner/features/documents/data/document_providers.dart';
import 'package:tplanner/features/itinerary/ui/itinerary_day_screen.dart';

import '../../helpers/localized_app.dart';

void main() {
  testWidgets('se la lettura fallisce mostra l\'errore, non "Viaggio non '
      'trovato"', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          itineraryViewProvider.overrideWith(
            (ref, tripId) =>
                AsyncValue.error(Exception('database rotto'), StackTrace.empty),
          ),
          // Niente database vero: i documenti delle voci restano vuoti.
          tripItemDocumentsProvider.overrideWith((ref, tripId) => const {}),
        ],
        child: localizedApp(const ItineraryDayScreen(tripId: 't')),
      ),
    );
    await tester.pump();

    expect(find.textContaining('database rotto'), findsOneWidget);
    expect(find.text('Viaggio non trovato'), findsNothing);
  });
}
