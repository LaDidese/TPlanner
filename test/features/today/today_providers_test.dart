import 'dart:async';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/core/utils/clock.dart';
import 'package:tplanner/features/itinerary/data/itinerary_items_table.dart';
import 'package:tplanner/features/itinerary/data/itinerary_providers.dart';
import 'package:tplanner/features/today/data/today_providers.dart';
import 'package:tplanner/features/today/data/today_view.dart';
import 'package:tplanner/features/trips/data/trip_providers.dart';

void main() {
  late AppDatabase db;
  late ProviderContainer container;
  late DateTime fakeNow;
  late StreamController<DateTime> ticks;

  setUp(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    db = AppDatabase(NativeDatabase.memory());
    fakeNow = DateTime(2027, 5, 14, 11);
    ticks = StreamController<DateTime>();
    container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        clockProvider.overrideWithValue(() => fakeNow),
        todayTickProvider.overrideWith((ref) => ticks.stream),
      ],
    );
  });

  tearDown(() async {
    container.dispose();
    // Senza ascoltatori close() non termina mai: non lo si aspetta.
    unawaited(ticks.close());
    await db.close();
  });

  Future<TodayView?> readView(String tripId) async {
    final sub = container.listen(todayViewProvider(tripId), (_, _) {});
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

  Future<String> seed() async {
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
    for (final (day, minutes, title) in [
      (14, 600, 'Uffizi'),
      (15, 540, 'Treno'),
    ]) {
      await repo.createItem(
        tripId: tripId,
        date: DateTime(2027, 5, day),
        startMinutes: minutes,
        kind: ItemKind.activity,
        title: title,
      );
    }
    return tripId;
  }

  test('mostra l\'Adesso giusto', () async {
    final tripId = await seed();
    ticks.add(fakeNow);
    final view = await readView(tripId);
    expect(view!.phase, TodayPhase.during);
    expect(view.dayNumber, 2);
    expect(view.current!.item.title, 'Uffizi');
    expect(view.current!.isNext, isFalse);
  });

  test('un tick dopo mezzanotte passa al giorno successivo', () async {
    final tripId = await seed();
    final sub = container.listen(todayViewProvider(tripId), (_, _) {});
    addTearDown(sub.close);
    ticks.add(fakeNow);
    await readView(tripId);

    fakeNow = DateTime(2027, 5, 15, 0, 1);
    ticks.add(fakeNow);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    final view = sub.read().requireValue!;
    expect(view.dayNumber, 3);
    expect(view.current!.item.title, 'Treno');
    expect(view.current!.isNext, isTrue);
  });

  test('viaggio inesistente: data(null)', () async {
    ticks.add(fakeNow);
    expect(await readView('non-esiste'), isNull);
  });

  test('todayTickProvider emette subito l\'ora del clock', () async {
    final c = ProviderContainer(
      overrides: [clockProvider.overrideWithValue(() => fakeNow)],
    );
    addTearDown(c.dispose);
    final sub = c.listen(todayTickProvider, (_, _) {});
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(sub.read().requireValue, fakeNow);
  });

  testWidgets('al ritorno nell\'app todayTickProvider emette subito l\'ora', (
    tester,
  ) async {
    var now = DateTime(2027, 5, 14, 23, 0, 30);
    final c = ProviderContainer(
      overrides: [clockProvider.overrideWithValue(() => now)],
    );
    addTearDown(c.dispose);
    final sub = c.listen(todayTickProvider, (_, _) {});
    await tester.pump();
    expect(sub.read().requireValue, now);

    // Telefono in tasca tutta la notte, poi si riapre l'app (gli stati
    // passano uno alla volta, come sul telefono).
    void go(AppLifecycleState state) =>
        tester.binding.handleAppLifecycleStateChanged(state);
    go(AppLifecycleState.inactive);
    go(AppLifecycleState.hidden);
    go(AppLifecycleState.paused);
    now = DateTime(2027, 5, 15, 7, 12, 5);
    go(AppLifecycleState.hidden);
    go(AppLifecycleState.inactive);
    go(AppLifecycleState.resumed);
    await tester.pump();
    expect(sub.read().requireValue, now, reason: 'niente attesa del minuto');
  });
}
