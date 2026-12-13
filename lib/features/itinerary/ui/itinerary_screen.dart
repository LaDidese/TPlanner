import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/app/theme.dart';
import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/core/utils/clock.dart';
import 'package:tplanner/core/utils/date_input.dart';
import 'package:tplanner/core/utils/dates.dart';
import 'package:tplanner/features/documents/data/document_providers.dart';
import 'package:tplanner/features/documents/ui/item_documents_section.dart';
import 'package:tplanner/features/itinerary/data/itinerary_providers.dart';
import 'package:tplanner/features/itinerary/data/itinerary_view.dart';
import 'package:tplanner/features/itinerary/ui/itinerary_item_tile.dart';
import 'package:tplanner/features/itinerary/ui/stop_colors.dart';
import 'package:tplanner/features/itinerary/ui/trip_map_screen.dart';
import 'package:tplanner/features/trips/data/trip_timing.dart';
import 'package:tplanner/features/trips/ui/trip_dates_text.dart';
import 'package:tplanner/l10n/app_localizations.dart';

/// La scheda Itinerario: un elenco di card, una per giorno, raggruppate
/// per tappa. Toccando una card si apre il dettaglio di quel giorno.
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

  /// "Vai al giorno": un calendario limitato alle date del viaggio
  /// ([days], dal primo all'ultimo); scelto un giorno, l'elenco scorre
  /// fin lì. Il calendario parte da oggi, se è nel viaggio.
  Future<void> _pickDay(List<DateTime> days, DateTime today) async {
    // Il calendario lavora con date locali, il database con la
    // mezzanotte UTC: converto in tutti e due i sensi.
    DateTime local(DateTime utcDay) =>
        DateTime(utcDay.year, utcDay.month, utcDay.day);
    final picked = await showDatePicker(
      context: context,
      calendarDelegate: const AppCalendarDelegate(),
      initialDate: local(days.contains(today) ? today : days.first),
      firstDate: local(days.first),
      lastDate: local(days.last),
    );
    if (picked != null) _scrollTo(calendarDateUtc(picked));
  }

  /// Apre la mappa del viaggio. Al ritorno: "Giorni" di una tappa → scorre
  /// al suo primo giorno; avviso "tappe senza posizione" → elenco Tappe.
  Future<void> _openMap(ItineraryView view) async {
    final result = await Navigator.of(context).push<TripMapResult>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => TripMapScreen(
          tripId: widget.tripId,
          // Solo le tappe con giorni hanno il pulsante "Giorni" nella scheda.
          stopsWithDays: {
            for (final s in view.sections)
              if (s.stop != null && s.days.isNotEmpty) s.stop!.id,
          },
        ),
      ),
    );
    if (!mounted || result == null) return;
    if (result.openStops) {
      context.go('$_base/stops');
      return;
    }
    final section = view.sections
        .where((s) => s.stop?.id == result.stopId && s.days.isNotEmpty)
        .firstOrNull;
    if (section != null) _scrollTo(section.days.first.date);
  }

  /// All'apertura, se oggi cade nel viaggio, porta l'elenco su oggi.
  /// Solo la prima volta.
  void _scrollToTodayOnce(bool todayInTrip, DateTime today) {
    if (_scrolledToToday) return;
    _scrolledToToday = true;
    if (!todayInTrip) return;
    // Dopo il disegno: prima le card devono essere sullo schermo.
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollTo(today));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final viewAsync = ref.watch(itineraryViewProvider(widget.tripId));
    // Una sola query per tutto il viaggio, non una per riga.
    final documentsByItem = ref.watch(tripItemDocumentsProvider(widget.tripId));
    final today = calendarDateUtc(ref.watch(clockProvider)());

    return viewAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => Center(child: Text(error.toString())),
      data: (view) {
        // Viaggio non trovato: lo segnala già la cornice del viaggio.
        if (view == null) return const SizedBox.shrink();
        final todayInTrip = view.days.any((day) => day.date == today);
        _scrollToTodayOnce(todayInTrip, today);
        // Tutte le tappe, anche quelle fuori dalle date: decidono i
        // colori, come nella pagina Tappe.
        final stops = ref.watch(stopsProvider(widget.tripId)).value ?? [];
        final colors = Theme.of(context).colorScheme;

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
                onGoToToday: todayInTrip ? () => _scrollTo(today) : null,
                onGoToDay: view.days.isEmpty
                    ? null
                    : () => _pickDay([
                        for (final day in view.days) day.date,
                      ], today),
                onStops: () => context.go('$_base/stops'),
                onMap: () => _openMap(view),
              ),
              Expanded(
                // I giorni di un viaggio sono pochi: li costruisco tutti
                // insieme (Column), così "vai a oggi" li trova sempre.
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.page,
                    0,
                    AppSpacing.page,
                    AppSpacing.fabClearance,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final section in view.sections) ...[
                        _StopHeader(
                          stop: section.stop,
                          color: stopColorIn(colors, section.stop, stops),
                          // push e non go: il modulo si apre sopra
                          // l'Itinerario, e chiudendolo si torna qui
                          // (con go si passerebbe dall'elenco Tappe).
                          onTap: section.stop == null
                              ? null
                              : () => context.push(
                                  '$_base/stops/${section.stop!.id}',
                                ),
                        ),
                        for (final day in section.days)
                          Padding(
                            key: _keyFor(day.date),
                            padding: const EdgeInsets.only(bottom: 10),
                            child: DayCard(
                              day: day,
                              isToday: day.date == today,
                              onTap: () => context.go(
                                '$_base/days/${formatDayParam(day.date)}',
                              ),
                            ),
                          ),
                      ],
                      if (view.outOfRange.isNotEmpty) ...[
                        _StopHeader.label(l10n.itineraryOutOfRange),
                        for (final item in view.outOfRange)
                          ItineraryItemTile(
                            item: item,
                            onTap: () => context.go('$_base/items/${item.id}'),
                            onTicketTap: itemTicketTap(
                              context,
                              widget.tripId,
                              documentsByItem[item.id],
                            ),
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
}

/// I pulsanti in cima alla pagina. "Vai a oggi" c'è solo durante il
/// viaggio ([onGoToToday] non null); "Vai al giorno" sempre.
class _Toolbar extends StatelessWidget {
  const _Toolbar({
    required this.onGoToToday,
    required this.onGoToDay,
    required this.onStops,
    required this.onMap,
  });

  final VoidCallback? onGoToToday;
  final VoidCallback? onGoToDay;
  final VoidCallback onStops;
  final VoidCallback onMap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        children: [
          // Expanded + Align: "Vai a oggi" prende lo spazio che resta ai
          // pulsanti a destra e, se non basta, si accorcia con "…" invece
          // di far sforare la riga.
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: onGoToToday == null
                  ? null
                  : TextButton.icon(
                      onPressed: onGoToToday,
                      icon: const Icon(Icons.wb_sunny_outlined),
                      label: Text(
                        l10n.itineraryGoToToday,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
            ),
          ),
          IconButton(
            onPressed: onMap,
            icon: const Icon(Icons.public),
            tooltip: l10n.itineraryMap,
            // Più stretti del normale: con "Vai a oggi" la riga è piena.
            visualDensity: VisualDensity.compact,
          ),
          // Solo l'icona (come nel disegno della specifica): con tre
          // pulsanti di testo la riga non starebbe su un telefono.
          if (onGoToDay != null)
            IconButton(
              onPressed: onGoToDay,
              icon: const Icon(Icons.calendar_month_outlined),
              tooltip: l10n.itineraryGoToDay,
              visualDensity: VisualDensity.compact,
            ),
          TextButton.icon(
            onPressed: onStops,
            icon: const Icon(Icons.place_outlined),
            label: Text(l10n.itineraryStops),
            style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
          ),
        ],
      ),
    );
  }
}

/// Intestazione leggera di un gruppo di giorni: pallino del colore della
/// tappa, nome, date e notti. Oppure "Senza tappa", o un'etichetta.
class _StopHeader extends StatelessWidget {
  const _StopHeader({required this.stop, required this.color, this.onTap})
    : label = null;

  const _StopHeader.label(String this.label)
    : stop = null,
      color = null,
      onTap = null;

  final Stop? stop;
  final Color? color;
  final String? label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final stop = this.stop;
    final details = stop == null
        ? null
        : [
            formatTripDates(context, stop.arrivalDate, stop.departureDate),
            l10n.nightsCount(
              nightsBetween(stop.arrivalDate, stop.departureDate),
            ),
          ].join(' · ');

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppShapes.small),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
        child: Row(
          spacing: 8,
          children: [
            if (color != null)
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label ?? stop?.name ?? l10n.itineraryNoStop,
                    style: theme.textTheme.titleSmall,
                  ),
                  if (details != null)
                    Text(
                      details,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
            if (onTap != null)
              Icon(
                Icons.edit_outlined,
                size: 18,
                color: theme.colorScheme.onSurfaceVariant,
              ),
          ],
        ),
      ),
    );
  }
}

/// La card di un giorno: riquadro con la data, "Giorno N", quante voci,
/// e l'anteprima delle prime due.
class DayCard extends StatelessWidget {
  const DayCard({
    super.key,
    required this.day,
    required this.onTap,
    this.isToday = false,
  });

  final ItineraryDay day;
  final VoidCallback onTap;

  /// Il giorno è oggi: bordo blu, etichetta "Oggi", data piena.
  final bool isToday;

  /// Quante voci si vedono nell'anteprima.
  static const previewCount = 2;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final items = day.items;
    final secondary = theme.textTheme.bodyMedium?.copyWith(
      color: colors.onSurfaceVariant,
    );

    return Card.outlined(
      color: colors.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppShapes.large),
        side: isToday
            ? BorderSide(color: colors.primary, width: 2)
            : BorderSide(color: colors.outlineVariant),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              DateTile(date: day.date, highlighted: isToday),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    // Wrap = una riga che va a capo da sola: se "N voci" non
                    // ci sta accanto a titolo e "Oggi" (telefono stretto o
                    // testo ingrandito), scende sotto invece di sforare.
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 2,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          spacing: 8,
                          children: [
                            Flexible(
                              child: Text(
                                l10n.itineraryDayTitle(day.dayNumber),
                                style: theme.textTheme.titleMedium,
                              ),
                            ),
                            if (isToday) TodayLabel(text: l10n.itineraryToday),
                          ],
                        ),
                        if (items.isNotEmpty)
                          Text(
                            l10n.itineraryItemsCount(items.length),
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                    if (items.isEmpty)
                      Text(l10n.itineraryDayEmpty, style: secondary),
                    for (final item in items.take(previewCount))
                      Row(
                        spacing: 8,
                        children: [
                          SizedBox(
                            width: timeColumnWidth(context),
                            child: Text(
                              item.startMinutes == null
                                  ? '·'
                                  : formatMinutes(item.startMinutes!),
                              style: timeTextStyle(context),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              item.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: secondary,
                            ),
                          ),
                        ],
                      ),
                    if (items.length > previewCount)
                      Text(
                        l10n.itineraryMoreItems(items.length - previewCount),
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: colors.primary,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Riquadro con la data: giorno della settimana, numero, mese.
class DateTile extends StatelessWidget {
  const DateTile({super.key, required this.date, this.highlighted = false});

  final DateTime date;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final locale = Localizations.localeOf(context).toString();
    final fg = highlighted ? colors.onPrimary : colors.onSurface;

    return Container(
      width: 52,
      height: 60,
      decoration: BoxDecoration(
        color: highlighted ? colors.primary : colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(AppShapes.medium),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            DateFormat.E(locale).format(date),
            style: theme.textTheme.labelSmall?.copyWith(color: fg),
          ),
          Text(
            '${date.day}',
            style: theme.textTheme.titleLarge?.copyWith(color: fg, height: 1.1),
          ),
          Text(
            DateFormat.MMM(locale).format(date),
            style: theme.textTheme.labelSmall?.copyWith(color: fg),
          ),
        ],
      ),
    );
  }
}

/// Etichetta "Oggi".
class TodayLabel extends StatelessWidget {
  const TodayLabel({super.key, required this.text});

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
