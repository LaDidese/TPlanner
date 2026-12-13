import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/app/theme.dart';
import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/core/utils/clock.dart';
import 'package:tplanner/core/utils/dates.dart';
import 'package:tplanner/features/documents/data/document_providers.dart';
import 'package:tplanner/features/documents/ui/item_documents_section.dart';
import 'package:tplanner/features/itinerary/data/itinerary_providers.dart';
import 'package:tplanner/features/itinerary/data/itinerary_view.dart';
import 'package:tplanner/features/itinerary/ui/itinerary_item_tile.dart';
import 'package:tplanner/features/itinerary/ui/itinerary_screen.dart';
import 'package:tplanner/features/trips/data/trip_timing.dart';
import 'package:tplanner/features/trips/ui/trip_dates_text.dart';
import 'package:tplanner/l10n/app_localizations.dart';

/// Dettaglio di un giorno dell'itinerario.
///
/// Si passa al giorno vicino con le frecce oppure trascinando di lato:
/// i giorni sono "pagine" di un [PageView], come i fogli di un quaderno.
class ItineraryDayScreen extends ConsumerStatefulWidget {
  const ItineraryDayScreen({super.key, required this.tripId, this.date});

  final String tripId;

  /// Il giorno da aprire (mezzanotte UTC). Se manca o è fuori dal
  /// viaggio, si apre il primo giorno.
  final DateTime? date;

  @override
  ConsumerState<ItineraryDayScreen> createState() => _ItineraryDayScreenState();
}

class _ItineraryDayScreenState extends ConsumerState<ItineraryDayScreen> {
  /// Il "telecomando" del PageView: si crea quando conosciamo i giorni.
  PageController? _pages;
  int _current = 0;

  String get _base => '/trips/${widget.tripId}/itinerary';

  @override
  void dispose() {
    _pages?.dispose();
    super.dispose();
  }

  void _goTo(int index) => _pages?.animateToPage(
    index,
    duration: const Duration(milliseconds: 250),
    curve: Curves.easeOut,
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final viewAsync = ref.watch(itineraryViewProvider(widget.tripId));
    // Una sola query per tutto il viaggio, non una per riga.
    final documentsByItem = ref.watch(tripItemDocumentsProvider(widget.tripId));
    final today = calendarDateUtc(ref.watch(clockProvider)());

    final view = viewAsync.value;
    if (view == null) {
      return Scaffold(
        appBar: AppBar(),
        // Tre casi diversi: si sta ancora leggendo, la lettura è fallita
        // (mostro l'errore, come la pagina Itinerario), oppure il viaggio
        // non c'è davvero.
        body: viewAsync.hasError
            ? Center(child: Text(viewAsync.error.toString()))
            : viewAsync.isLoading
            ? const Center(child: CircularProgressIndicator())
            : Center(child: Text(l10n.tripNotFound)),
      );
    }

    final days = view.days;
    if (_pages == null) {
      final start = days.indexWhere((day) => day.date == widget.date);
      _current = start < 0 ? 0 : start;
      _pages = PageController(initialPage: _current);
    }
    // Se il viaggio è stato accorciato mentre la pagina era aperta.
    if (_current >= days.length) _current = days.length - 1;
    final day = days[_current];
    final stop = view.stopOf(day.date);
    final material = MaterialLocalizations.of(context);
    final title = material.formatMediumDate(day.date);

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title[0].toUpperCase() + title.substring(1)),
            Text(
              [
                l10n.itineraryDayOf(day.dayNumber, days.length),
                stop?.name ?? l10n.itineraryNoStop,
              ].join(' · '),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        actions: [
          if (day.date == today)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: TodayLabel(text: l10n.itineraryToday),
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        // push: il modulo si apre sopra questa pagina e, chiuso, torna qui.
        onPressed: () =>
            context.push('$_base/items/new?date=${formatDayParam(day.date)}'),
        icon: const Icon(Icons.add),
        label: Text(l10n.itineraryNewItem),
      ),
      body: Column(
        children: [
          _DayPager(
            days: days,
            current: _current,
            onPrev: _current > 0 ? () => _goTo(_current - 1) : null,
            onNext: _current < days.length - 1
                ? () => _goTo(_current + 1)
                : null,
          ),
          Expanded(
            child: PageView.builder(
              controller: _pages,
              itemCount: days.length,
              onPageChanged: (i) => setState(() => _current = i),
              itemBuilder: (context, i) => _DayPage(
                day: days[i],
                stop: view.stopOf(days[i].date),
                onOpenItem: (item) => context.push('$_base/items/${item.id}'),
                ticketTap: (item) => itemTicketTap(
                  context,
                  widget.tripId,
                  documentsByItem[item.id],
                ),
                onOpenStop: (stop) => context.push('$_base/stops/${stop.id}'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// La riga sotto la barra: "‹ dom 26 dic", i puntini, "mar 28 dic ›".
class _DayPager extends StatelessWidget {
  const _DayPager({
    required this.days,
    required this.current,
    required this.onPrev,
    required this.onNext,
  });

  final List<ItineraryDay> days;
  final int current;
  final VoidCallback? onPrev;
  final VoidCallback? onNext;

  /// Oltre questo numero di giorni i puntini non stanno: si scrive "3/40".
  static const maxDots = 15;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final material = MaterialLocalizations.of(context);
    String label(int i) => material.formatMediumDate(days[i].date);

    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 4),
      child: Row(
        children: [
          Tooltip(
            message: l10n.itineraryPrevDay,
            child: TextButton.icon(
              onPressed: onPrev,
              icon: const Icon(Icons.chevron_left),
              label: Text(current > 0 ? label(current - 1) : ''),
            ),
          ),
          Expanded(
            child: days.length > maxDots
                ? Text(
                    '${current + 1}/${days.length}',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.labelMedium,
                  )
                : ExcludeSemantics(
                    child: Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 3,
                      children: [
                        for (var i = 0; i < days.length; i++)
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            width: i == current ? 14 : 5,
                            height: 6,
                            decoration: BoxDecoration(
                              color: i == current
                                  ? colors.primary
                                  : colors.outlineVariant,
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                      ],
                    ),
                  ),
          ),
          Tooltip(
            message: l10n.itineraryNextDay,
            child: TextButton.icon(
              onPressed: onNext,
              iconAlignment: IconAlignment.end,
              icon: const Icon(Icons.chevron_right),
              label: Text(current < days.length - 1 ? label(current + 1) : ''),
            ),
          ),
        ],
      ),
    );
  }
}

/// Una pagina: la tappa del giorno e le sue voci, come card separate.
class _DayPage extends StatelessWidget {
  const _DayPage({
    required this.day,
    required this.stop,
    required this.onOpenItem,
    required this.ticketTap,
    required this.onOpenStop,
  });

  final ItineraryDay day;
  final Stop? stop;
  final void Function(ItineraryItem item) onOpenItem;

  /// Il tocco del pulsante biglietto di una voce (null: niente pulsante).
  final VoidCallback? Function(ItineraryItem item) ticketTap;
  final void Function(Stop stop) onOpenStop;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final stop = this.stop;

    Widget itemCard(ItineraryItem item) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Card(
        color: colors.surfaceContainerLow,
        child: ItineraryItemTile(
          item: item,
          onTap: () => onOpenItem(item),
          onTicketTap: ticketTap(item),
        ),
      ),
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.page,
        4,
        AppSpacing.page,
        AppSpacing.fabClearance,
      ),
      children: [
        if (stop != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Card(
              color: colors.secondaryContainer,
              child: ListTile(
                onTap: () => onOpenStop(stop),
                leading: Icon(
                  Icons.place_outlined,
                  color: colors.onSecondaryContainer,
                ),
                title: Text(
                  stop.name,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: colors.onSecondaryContainer,
                  ),
                ),
                subtitle: Text(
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
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSecondaryContainer,
                  ),
                ),
                trailing: Icon(
                  Icons.chevron_right,
                  color: colors.onSecondaryContainer,
                ),
              ),
            ),
          ),
        for (final item in day.timed) itemCard(item),
        if (day.untimed.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
            child: Text(
              l10n.itineraryUntimed,
              style: theme.textTheme.labelMedium?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ),
          for (final item in day.untimed) itemCard(item),
        ],
        if (day.items.isEmpty) const _EmptyDay(),
      ],
    );
  }
}

/// Il giorno senza voci.
class _EmptyDay extends StatelessWidget {
  const _EmptyDay();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 16),
      child: Column(
        spacing: 8,
        children: [
          Icon(
            Icons.event_available_outlined,
            size: 48,
            color: theme.colorScheme.primary,
          ),
          Text(l10n.itineraryDayEmpty, style: theme.textTheme.titleMedium),
          Text(
            l10n.itineraryDayEmptyHint,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
