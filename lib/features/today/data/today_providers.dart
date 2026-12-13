import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/clock.dart';
import '../../checklist/data/checklist_providers.dart';
import '../../itinerary/data/itinerary_providers.dart';
import '../../trips/data/trip_providers.dart';
import 'today_view.dart';

/// "Adesso", aggiornato a ogni cambio di minuto: emette subito l'ora
/// corrente, poi riparte con un timer allineato al minuto successivo.
final todayTickProvider = StreamProvider<DateTime>((ref) {
  final clock = ref.watch(clockProvider);
  final controller = StreamController<DateTime>();
  Timer? timer;

  void schedule() {
    final now = clock();
    final untilNextMinute =
        Duration(minutes: 1) -
        Duration(seconds: now.second, milliseconds: now.millisecond);
    timer = Timer(untilNextMinute, () {
      if (controller.isClosed) return;
      controller.add(clock());
      schedule();
    });
  }

  controller.add(clock());
  schedule();
  ref.onDispose(() {
    timer?.cancel();
    controller.close();
  });
  return controller.stream;
});

/// La vista di Oggi di un viaggio (parametro: tripId).
/// Restituisce data(null) se il viaggio non esiste.
final todayViewProvider = Provider.family<AsyncValue<TodayView?>, String>((
  ref,
  tripId,
) {
  final trip = ref.watch(tripProvider(tripId));
  final stops = ref.watch(stopsProvider(tripId));
  final items = ref.watch(itineraryItemsProvider(tripId));
  final categories = ref.watch(checklistCategoriesProvider(tripId));
  final checklistItems = ref.watch(checklistItemsProvider(tripId));
  final now = ref.watch(todayTickProvider);

  for (final source in [trip, stops, items, categories, checklistItems, now]) {
    if (source.hasError) {
      return AsyncValue.error(source.error!, source.stackTrace!);
    }
  }
  if (!trip.hasValue ||
      !stops.hasValue ||
      !items.hasValue ||
      !categories.hasValue ||
      !checklistItems.hasValue ||
      !now.hasValue) {
    return const AsyncValue.loading();
  }

  final tripValue = trip.requireValue;
  if (tripValue == null) return const AsyncValue.data(null);
  return AsyncValue.data(
    buildTodayView(
      trip: tripValue,
      stops: stops.requireValue,
      items: items.requireValue,
      categories: categories.requireValue,
      checklistItems: checklistItems.requireValue,
      nowLocal: now.requireValue,
    ),
  );
});
