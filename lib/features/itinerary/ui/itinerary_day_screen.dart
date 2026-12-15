import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/app/theme.dart';
import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/core/utils/clock.dart';
import 'package:tplanner/core/utils/dates.dart';
import 'package:tplanner/core/widgets/list_block.dart';
import 'package:tplanner/core/widgets/page_title.dart';
import 'package:tplanner/core/widgets/round_back_button.dart';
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

    final theme = Theme.of(context);
    final barText = theme.colorScheme.onSurfaceVariant;

    return Scaffold(
      appBar: AppBar(
        leading: const RoundBackButton(),
        // Barra "di contesto", come quella del viaggio: data piccola
        // (titleMedium) e, sotto, giorno e tappa.
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title[0].toUpperCase() + title.substring(1),
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium?.copyWith(color: barText),
            ),
            Text(
              [
                l10n.itineraryDayOf(day.dayNumber, days.length),
                stop?.name ?? l10n.itineraryNoStop,
              ].join(' · '),
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(color: barText),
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

/// La riga sotto la barra: "‹ dom 26", i puntini, "mar 28 ›".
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

  /// Oltre questo numero di giorni si scrive "3/40" invece dei puntini.
  static const maxDots = 15;

  /// Quanti puntini si vedono al massimo: una "finestra" intorno al giorno
  /// attuale. Così il blocco dei puntini resta stretto anche nei viaggi
  /// lunghi e le date dei giorni vicini hanno spazio.
  static const dotWindow = 7;

  /// Primo giorno della finestra di puntini: centrata su [current], ma
  /// senza uscire dal viaggio.
  static int windowStart(int current, int count) {
    if (count <= dotWindow) return 0;
    final start = current - dotWindow ~/ 2;
    return start.clamp(0, count - dotWindow);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final locale = Localizations.localeOf(context).toString();
    // Data breve, come nel mock: giorno della settimana e numero ("mar 17").
    String label(int i) => DateFormat.E(locale).add_d().format(days[i].date);

    // I due lati hanno la stessa larghezza (Expanded) e i puntini stanno
    // in mezzo, larghi quanto servono: così restano al centro anche il
    // primo e l'ultimo giorno, quando un lato è vuoto. Le date si
    // accorciano con "…" solo se non ci stanno (testo molto grande).
    Widget side({
      required String message,
      required VoidCallback? onPressed,
      required String text,
      required bool next,
    }) {
      final chevron = Icon(
        next ? Icons.chevron_right : Icons.chevron_left,
        size: 20,
      );
      final date = Flexible(
        child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis),
      );
      return Expanded(
        child: Align(
          alignment: next ? Alignment.centerRight : Alignment.centerLeft,
          child: Tooltip(
            message: message,
            // TextButton con una riga propria (non TextButton.icon): margini
            // più stretti, così la data ha più spazio.
            child: TextButton(
              onPressed: onPressed,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 4),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 2,
                children: next ? [date, chevron] : [chevron, date],
              ),
            ),
          ),
        ),
      );
    }

    final first = windowStart(current, days.length);
    final last = (first + dotWindow).clamp(0, days.length);

    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 4),
      child: Row(
        children: [
          side(
            message: l10n.itineraryPrevDay,
            onPressed: onPrev,
            text: current > 0 ? label(current - 1) : '',
            next: false,
          ),
          Padding(
            key: const ValueKey('day-pager-dots'),
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: days.length > maxDots
                ? Text(
                    '${current + 1}/${days.length}',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.labelMedium,
                  )
                : ExcludeSemantics(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 3,
                      children: [
                        for (var i = first; i < last; i++)
                          AnimatedContainer(
                            // Chiave = giorno: quando la finestra scorre,
                            // ogni puntino resta legato al suo giorno.
                            key: ValueKey(i),
                            duration: const Duration(milliseconds: 200),
                            width: i == current ? 18 : 6,
                            height: 6,
                            // Puntino a pillola (tutto tondo).
                            decoration: ShapeDecoration(
                              color: i == current
                                  ? colors.primary
                                  : colors.outlineVariant,
                              shape: const StadiumBorder(),
                            ),
                          ),
                      ],
                    ),
                  ),
          ),
          side(
            message: l10n.itineraryNextDay,
            onPressed: onNext,
            text: current < days.length - 1 ? label(current + 1) : '',
            next: true,
          ),
        ],
      ),
    );
  }
}

/// Una pagina: la card della tappa del giorno (raggio 28) e le sue voci
/// in blocchi di lista: prima quelle con orario, poi "Da fare in giornata".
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

    Widget block(List<ItineraryItem> items) => ListBlock(
      children: [
        for (final item in items)
          ItineraryItemTile(
            item: item,
            onTap: () => onOpenItem(item),
            onTicketTap: ticketTap(item),
          ),
      ],
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.block,
        4,
        AppSpacing.block,
        AppSpacing.fabClearance,
      ),
      children: [
        if (stop != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Card(
              color: colors.secondaryContainer,
              shape: const RoundedRectangleBorder(
                borderRadius: BorderRadius.all(
                  Radius.circular(AppShapes.extraLarge),
                ),
              ),
              child: ListTile(
                onTap: () => onOpenStop(stop),
                contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                leading: Icon(
                  Icons.place_outlined,
                  color: colors.onSecondaryContainer,
                ),
                title: Text(
                  stop.name,
                  style: theme.textTheme.titleMedium?.copyWith(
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
                  style: theme.textTheme.bodyMedium?.copyWith(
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
        if (day.timed.isNotEmpty) block(day.timed),
        if (day.untimed.isNotEmpty) ...[
          SectionHeader(
            l10n.itineraryUntimed,
            padding: const EdgeInsetsDirectional.fromSTEB(
              SectionHeader.blockStart,
              8,
              8,
              0,
            ),
          ),
          block(day.untimed),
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
