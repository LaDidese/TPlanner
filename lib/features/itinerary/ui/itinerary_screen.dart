import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/app/theme.dart';
import 'package:tplanner/core/utils/clock.dart';
import 'package:tplanner/core/utils/date_input.dart';
import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/core/utils/dates.dart';
import 'package:tplanner/features/itinerary/data/itinerary_providers.dart';
import 'package:tplanner/features/itinerary/data/itinerary_view.dart';
import 'package:tplanner/features/itinerary/ui/itinerary_item_tile.dart';
import 'package:tplanner/features/trips/data/trip_timing.dart';
import 'package:tplanner/features/trips/ui/trip_dates_text.dart';
import 'package:tplanner/l10n/app_localizations.dart';

/// La scheda Itinerario: tutti i giorni del viaggio in un unico elenco,
/// raggruppati per tappa.
///
/// È "Stateful" perché ricorda una cosa: se ha già fatto lo scorrimento
/// automatico fino a oggi (va fatto una volta sola, all'apertura).
class ItineraryScreen extends ConsumerStatefulWidget {
  const ItineraryScreen({super.key, required this.tripId});

  final String tripId;

  @override
  ConsumerState<ItineraryScreen> createState() => _ItineraryScreenState();
}

class _ItineraryScreenState extends ConsumerState<ItineraryScreen> {
  /// Una "chiave" per ogni giorno: permette di trovarne la posizione
  /// sullo schermo per scorrere fin lì (come un indirizzo in memoria).
  final _dayKeys = <DateTime, GlobalKey>{};
  bool _scrolledToToday = false;

  String get _base => '/trips/${widget.tripId}/itinerary';

  GlobalKey _keyFor(DateTime day) => _dayKeys.putIfAbsent(day, GlobalKey.new);

  /// Scorre l'elenco fino al giorno [day], se è nella pagina.
  void _scrollTo(DateTime day) {
    final target = _dayKeys[day]?.currentContext;
    if (target != null) {
      Scrollable.ensureVisible(
        target,
        duration: const Duration(milliseconds: 300),
      );
    }
  }

  /// All'apertura, se oggi (data del telefono) cade nel viaggio,
  /// porta l'elenco su oggi. Solo la prima volta.
  void _scrollToTodayOnce(ItineraryView view) {
    if (_scrolledToToday) return;
    _scrolledToToday = true;
    final today = calendarDateUtc(ref.read(clockProvider)());
    final inTrip = view.sections.any(
      (s) => s.days.any((day) => day.date == today),
    );
    if (!inTrip) return;
    // Dopo il disegno: prima i giorni devono essere sullo schermo.
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollTo(today));
  }

  Future<void> _pickDayToShow(ItineraryView view) async {
    final days = [for (final s in view.sections) ...s.days];
    final first = days.first.date;
    final last = days.last.date;
    final today = calendarDateUtc(ref.read(clockProvider)());
    final initial = today.isBefore(first) || today.isAfter(last)
        ? first
        : today;
    DateTime local(DateTime d) => DateTime(d.year, d.month, d.day);

    final picked = await showDatePicker(
      context: context,
      calendarDelegate: const AppCalendarDelegate(),
      initialDate: local(initial),
      firstDate: local(first),
      lastDate: local(last),
    );
    if (picked != null) _scrollTo(calendarDateUtc(picked));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final viewAsync = ref.watch(itineraryViewProvider(widget.tripId));
    final today = calendarDateUtc(ref.watch(clockProvider)());

    return viewAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => Center(child: Text(error.toString())),
      data: (view) {
        // Viaggio non trovato: lo segnala già la cornice del viaggio.
        if (view == null) return const SizedBox.shrink();
        _scrollToTodayOnce(view);

        // Uno Scaffold interno solo per il pulsante "Nuova voce": la barra
        // in alto con il nome del viaggio è già nella cornice (TripShell).
        return Scaffold(
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => context.go('$_base/items/new'),
            icon: const Icon(Icons.add),
            label: Text(l10n.itineraryNewItem),
          ),
          body: Column(
            children: [
              _Toolbar(
                onGoToDay: () => _pickDayToShow(view),
                onStops: () => context.go('$_base/stops'),
              ),
              const Divider(height: 1),
              Expanded(
                // I giorni di un viaggio sono pochi: li costruisco tutti
                // insieme (Column), così "vai al giorno" li trova sempre.
                child: SingleChildScrollView(
                  padding: const EdgeInsets.only(
                    bottom: AppSpacing.fabClearance,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final section in view.sections) ...[
                        _SectionHeader(
                          stop: section.stop,
                          onTap: section.stop == null
                              ? null
                              : () => context.go(
                                  '$_base/stops/${section.stop!.id}',
                                ),
                        ),
                        for (final day in section.days)
                          _DayBlock(
                            key: _keyFor(day.date),
                            day: day,
                            isToday: day.date == today,
                            onAdd: () => context.go(
                              '$_base/items/new?date=${formatDayParam(day.date)}',
                            ),
                            onOpenItem: _openItem,
                          ),
                      ],
                      if (view.outOfRange.isNotEmpty) ...[
                        _SectionHeader.label(l10n.itineraryOutOfRange),
                        for (final item in view.outOfRange)
                          ItineraryItemTile(
                            item: item,
                            onTap: () => _openItem(item),
                          ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _openItem(ItineraryItem item) => context.go('$_base/items/${item.id}');
}

/// I due pulsanti in cima alla pagina.
class _Toolbar extends StatelessWidget {
  const _Toolbar({required this.onGoToDay, required this.onStops});

  final VoidCallback onGoToDay;
  final VoidCallback onStops;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        children: [
          TextButton.icon(
            onPressed: onGoToDay,
            icon: const Icon(Icons.calendar_month_outlined),
            label: Text(l10n.itineraryGoToDay),
          ),
          const Spacer(),
          TextButton.icon(
            onPressed: onStops,
            icon: const Icon(Icons.place_outlined),
            label: Text(l10n.itineraryStops),
          ),
        ],
      ),
    );
  }
}

/// Intestazione di una sezione: nome e date della tappa, "Senza tappa",
/// oppure un'etichetta qualsiasi.
class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.stop, this.onTap}) : label = null;

  const _SectionHeader.label(String this.label) : stop = null, onTap = null;

  final Stop? stop;
  final String? label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final stop = this.stop;

    return Material(
      color: theme.colorScheme.secondaryContainer,
      child: ListTile(
        onTap: onTap,
        leading: Icon(
          stop == null ? Icons.more_horiz : Icons.place_outlined,
          color: theme.colorScheme.onSecondaryContainer,
        ),
        title: Text(
          label ?? stop?.name ?? l10n.itineraryNoStop,
          style: theme.textTheme.titleMedium?.copyWith(
            color: theme.colorScheme.onSecondaryContainer,
          ),
        ),
        subtitle: stop == null
            ? null
            : Text(
                [
                  formatTripDates(
                    context,
                    stop.arrivalDate,
                    stop.departureDate,
                  ),
                  l10n.nightsCount(
                    nightsBetween(stop.arrivalDate, stop.departureDate),
                  ),
                ].join(' · '),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSecondaryContainer,
                ),
              ),
        trailing: onTap == null
            ? null
            : Icon(
                Icons.edit_outlined,
                color: theme.colorScheme.onSecondaryContainer,
              ),
      ),
    );
  }
}

/// Un giorno: intestazione con il "+", poi le voci.
class _DayBlock extends StatelessWidget {
  const _DayBlock({
    super.key,
    required this.day,
    required this.onAdd,
    required this.onOpenItem,
    this.isToday = false,
  });

  final ItineraryDay day;

  /// Il giorno è oggi (data del telefono): mostra l'etichetta "Oggi".
  final bool isToday;
  final VoidCallback onAdd;
  final void Function(ItineraryItem item) onOpenItem;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final date = MaterialLocalizations.of(context).formatMediumDate(day.date);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 4, 0),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  l10n.itineraryDayHeader(date, day.dayNumber),
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: theme.colorScheme.primary,
                  ),
                ),
              ),
              if (isToday) _TodayLabel(text: l10n.itineraryToday),
              IconButton(
                icon: const Icon(Icons.add),
                tooltip: l10n.itineraryAddToDay,
                onPressed: onAdd,
              ),
            ],
          ),
        ),
        for (final item in day.timed)
          ItineraryItemTile(item: item, onTap: () => onOpenItem(item)),
        if (day.untimed.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Text(
              l10n.itineraryUntimed,
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          for (final item in day.untimed)
            ItineraryItemTile(item: item, onTap: () => onOpenItem(item)),
        ],
        if (day.timed.isEmpty && day.untimed.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(
              l10n.itineraryDayEmpty,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        Divider(height: 1, indent: 16, color: theme.colorScheme.outlineVariant),
      ],
    );
  }
}

/// Etichetta "Oggi" accanto al giorno corrente.
class _TodayLabel extends StatelessWidget {
  const _TodayLabel({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(AppShapes.small),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        child: Text(
          text,
          style: theme.textTheme.labelMedium?.copyWith(
            color: theme.colorScheme.onPrimaryContainer,
          ),
        ),
      ),
    );
  }
}
