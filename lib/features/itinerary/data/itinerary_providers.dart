import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../trips/data/trip_providers.dart';
import 'itinerary_repository.dart';
import 'itinerary_view.dart';

/// Il repository dell'itinerario, costruito sopra lo stesso database
/// dei viaggi.
final itineraryRepositoryProvider = Provider<ItineraryRepository>((ref) {
  return ItineraryRepository(ref.watch(appDatabaseProvider));
});

/// Tappe di un viaggio (parametro: tripId), aggiornate in tempo reale.
final stopsProvider = StreamProvider.family<List<Stop>, String>((ref, tripId) {
  return ref.watch(itineraryRepositoryProvider).watchStops(tripId);
});

/// Una tappa (parametro: stopId).
final stopProvider = StreamProvider.family<Stop?, String>((ref, stopId) {
  return ref.watch(itineraryRepositoryProvider).watchStop(stopId);
});

/// Voci di un viaggio (parametro: tripId).
final itineraryItemsProvider =
    StreamProvider.family<List<ItineraryItem>, String>((ref, tripId) {
      return ref.watch(itineraryRepositoryProvider).watchItems(tripId);
    });

/// Una voce (parametro: itemId).
final itineraryItemProvider = StreamProvider.family<ItineraryItem?, String>((
  ref,
  itemId,
) {
  return ref.watch(itineraryRepositoryProvider).watchItem(itemId);
});

/// La vista completa dell'itinerario di un viaggio (parametro: tripId).
///
/// Combina tre sorgenti: viaggio, tappe e voci. `AsyncValue` è un valore
/// che può essere "in caricamento", "errore" oppure "dato pronto",
/// un po' come una struct con un campo di stato.
/// Restituisce data(null) se il viaggio non esiste.
final itineraryViewProvider =
    Provider.family<AsyncValue<ItineraryView?>, String>((ref, tripId) {
      final trip = ref.watch(tripProvider(tripId));
      final stops = ref.watch(stopsProvider(tripId));
      final items = ref.watch(itineraryItemsProvider(tripId));

      // Se una delle tre è in errore o in caricamento, lo è anche la vista.
      for (final source in [trip, stops, items]) {
        if (source.hasError) {
          return AsyncValue.error(source.error!, source.stackTrace!);
        }
      }
      if (!trip.hasValue || !stops.hasValue || !items.hasValue) {
        return const AsyncValue.loading();
      }

      final tripValue = trip.requireValue;
      if (tripValue == null) return const AsyncValue.data(null);
      return AsyncValue.data(
        buildItineraryView(
          trip: tripValue,
          stops: stops.requireValue,
          items: items.requireValue,
        ),
      );
    });
