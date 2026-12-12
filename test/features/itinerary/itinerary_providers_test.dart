import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/features/itinerary/data/itinerary_items_table.dart';
import 'package:tplanner/features/itinerary/data/itinerary_providers.dart';
import 'package:tplanner/features/itinerary/data/itinerary_view.dart';
import 'package:tplanner/features/trips/data/trip_providers.dart';

void main() {
  late AppDatabase db;
  late ProviderContainer container;

  setUp(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    db = AppDatabase(NativeDatabase.memory());
    // Un "contenitore" di provider senza interfaccia, con il database
    // in memoria al posto di quello vero.
    container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
    );
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  /// Aspetta che la vista sia pronta (non più "in caricamento").
  Future<ItineraryView?> readView(String tripId) async {
    final sub = container.listen(itineraryViewProvider(tripId), (_, _) {});
    try {
      for (var i = 0; i < 100; i++) {
        final value = sub.read();
        if (!value.isLoading) return value.requireValue;
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      fail('La vista non è mai diventata pronta');
    } finally {
      sub.close();
    }
  }

  test('combina viaggio, tappe e voci nella vista', () async {
    final tripId = await container
        .read(tripRepositoryProvider)
        .createTrip(
          title: 'Toscana',
          destination: 'Firenze',
          startDate: DateTime(2027, 5, 13),
          endDate: DateTime(2027, 5, 15),
          timeZone: 'Europe/Rome',
          baseCurrency: 'EUR',
          defaultCategoryNames: const [],
        );
    final repo = container.read(itineraryRepositoryProvider);
    await repo.createStop(
      tripId: tripId,
      name: 'Firenze',
      arrivalDate: DateTime(2027, 5, 13),
      departureDate: DateTime(2027, 5, 14),
    );
    await repo.createItem(
      tripId: tripId,
      date: DateTime(2027, 5, 14),
      startMinutes: 600,
      kind: ItemKind.activity,
      title: 'Uffizi',
    );

    final view = (await readView(tripId))!;

    expect([for (final s in view.sections) s.stop?.name], ['Firenze', null]);
    expect(view.sections.first.days[1].timed.single.title, 'Uffizi');
  });

  test('viaggio inesistente: la vista è null', () async {
    expect(await readView('non-esiste'), isNull);
  });
}
