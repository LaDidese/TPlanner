import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/app/theme.dart';
import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/core/utils/dates.dart';
import 'package:tplanner/core/widgets/page_title.dart';
import 'package:tplanner/core/widgets/text_validation.dart';
import 'package:tplanner/features/checklist/data/checklist_providers.dart';
import 'package:tplanner/features/checklist/data/checklist_repository.dart';
import 'package:tplanner/features/checklist/ui/checklist_done_bar.dart';
import 'package:tplanner/features/documents/data/document_providers.dart';
import 'package:tplanner/features/documents/ui/add_document_sheet.dart';
import 'package:tplanner/features/documents/ui/item_documents_section.dart';
import 'package:tplanner/features/trips/data/trip_providers.dart';
import 'package:tplanner/l10n/app_localizations.dart';

import '../data/today_providers.dart';
import '../data/today_view.dart';
import 'radar_card.dart';
import 'today_now_card.dart';
import 'today_sections.dart';

/// Altezza della mappa del radar, e quella ridotta per testo grande o
/// schermo molto basso: così Adesso resta visibile senza scorrere.
const _radarHeight = 200.0;
const _radarHeightCompact = 140.0;

/// Altezza dello schermo di un iPhone SE: sotto, il radar si abbassa.
const _compactScreenHeight = 667.0;

/// La scheda "Oggi": la giornata del viaggio in una pagina.
///
/// Dall'alto: riga della data (giorno o conto alla rovescia) e titolo
/// grande con la tappa (vedi [TodayView.titleStop]), radar della pioggia,
/// card Adesso/Prossimo, Dopo, Da fare oggi e (prima della partenza)
/// Preparazione viaggio, queste ultime in blocchi di lista. Si aggiorna da sola a
/// ogni cambio di minuto (todayTickProvider).
class TodayScreen extends ConsumerStatefulWidget {
  const TodayScreen({super.key, required this.tripId});

  final String tripId;

  @override
  ConsumerState<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends ConsumerState<TodayScreen> {
  /// Letto una volta sola: la spunta si salva dopo l'animazione della
  /// casella, quando la pagina potrebbe essere già chiusa.
  late final ChecklistRepository _repo;

  String get _tripId => widget.tripId;
  String get _base => '/trips/$_tripId/today';

  @override
  void initState() {
    super.initState();
    _repo = ref.read(checklistRepositoryProvider);
  }

  /// Spunta una voce di "Da fare oggi" o "Preparazione viaggio"; dopo la
  /// spunta la stessa barra della Checklist ("completata" con Allega e
  /// Annulla).
  ///
  /// La voce spuntata sparisce dall'elenco (e magari tutta la sezione):
  /// la barra la mostra la pagina, che resta.
  Future<void> _setDone(ChecklistItem item, bool done) async {
    try {
      await _repo.setDone(item.id, done);
    } catch (e) {
      if (mounted) showSaveError(context, e);
      return;
    }
    if (!done || !mounted) return;
    showChecklistDoneBar(
      context,
      message: AppLocalizations.of(context)
          .checklistItemCompletedSnack(item.title),
      undo: () => _repo.reopenItem(item.id),
      onAttach: () => _attach(item),
    );
  }

  /// "Allega" dalla barra: Da File / Da Foto, poi il modulo del documento
  /// collegato a [item], sopra la scheda Oggi. Se nel frattempo si è
  /// usciti dalla pagina non si apre niente.
  Future<void> _attach(ChecklistItem item) async {
    if (!mounted) return;
    final picked = await showAddDocumentSheet(context);
    if (picked == null || !mounted) return;
    await context.push(
      '${todayDocumentsPath(_tripId)}/new?checklistItem=${item.id}',
      extra: picked,
    );
  }

  @override
  Widget build(BuildContext context) {
    final view = ref.watch(todayViewProvider(_tripId));
    return switch (view) {
      AsyncValue(:final error?) => Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.page),
          child: Text(error.toString()),
        ),
      ),
      AsyncValue(hasValue: true, :final value) =>
        value == null ? const SizedBox.shrink() : _page(context, value),
      _ => const Center(child: CircularProgressIndicator()),
    };
  }

  Widget _page(BuildContext context, TodayView view) {
    final trip = ref.watch(tripProvider(_tripId)).value;
    final now = ref.watch(todayTickProvider).requireValue;
    final itemDocs = ref.watch(tripItemDocumentsProvider(_tripId));
    final checklistDocs = ref.watch(tripChecklistDocumentsProvider(_tripId));
    final radarStop = view.radarStop;
    final current = view.current;
    final hasLater = view.laterTimed.isNotEmpty || view.untimed.isNotEmpty;

    final l10n = AppLocalizations.of(context);

    void openItem(ItineraryItem item) => context.go('$_base/items/${item.id}');

    // "Da fare oggi" e "Preparazione viaggio": stesse righe, titolo diverso.
    Widget todoSection(String title, List<ChecklistItem> items) =>
        TodayTodosSection(
          title: title,
          tripId: _tripId,
          todos: items,
          now: now,
          documents: checklistDocs,
          onToggle: _setDone,
          onTap: (item) => context.go('$_base/checklist/${item.id}'),
        );

    // Con testo grande o uno schermo più basso di un iPhone SE il radar si
    // abbassa, così la card Adesso non finisce sotto il bordo.
    final compact =
        MediaQuery.textScalerOf(context).scale(1) > 1.3 ||
        MediaQuery.sizeOf(context).height < _compactScreenHeight;
    // Radar e Adesso sono card: 12 ai lati come i blocchi di lista.
    Widget card(Widget child) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.block),
      child: child,
    );
    final sections = <Widget>[
      _Header(
        view: view,
        now: now,
        title: view.titleStop?.name ?? trip?.title ?? '',
      ),
      if (view.isEmpty)
        _EmptyToday(
          onAdd: view.phase == TodayPhase.during
              ? () => _addItem(context, now)
              : null,
        ),
      if (radarStop != null)
        card(
          RadarCard(
            stop: radarStop,
            mapHeight: compact ? _radarHeightCompact : _radarHeight,
            onAddPosition: () => context.go('$_base/stops/${radarStop.id}'),
          ),
        ),
      if (current != null)
        card(
          TodayNowCard(
            tripId: _tripId,
            current: current,
            documents: itemDocs[current.item.id],
            onTap: () => openItem(current.item),
          ),
        ),
      if (hasLater)
        TodayLaterBox(
          tripId: _tripId,
          timed: view.laterTimed,
          untimed: view.untimed,
          documents: itemDocs,
          onItemTap: openItem,
        ),
      if (view.phase == TodayPhase.during && !view.hasDayItems && !view.isEmpty)
        TodayNothingPlanned(onAdd: () => _addItem(context, now)),
      if (view.todos.isNotEmpty) todoSection(l10n.todayTodos, view.todos),
      if (view.preparation.isNotEmpty)
        todoSection(l10n.checklistCategoryPreparation, view.preparation),
    ];
    // La pagina è corta: niente lista "pigra", così il radar non viene
    // smontato (e la sua animazione ripartita) scorrendo.
    return SingleChildScrollView(
      // Ogni blocco ha i suoi margini ai lati (20 i titoli, 12 card e
      // blocchi di lista); tra i blocchi solo 8: su un iPhone SE radar e
      // Adesso devono entrare senza scorrere.
      padding: const EdgeInsets.only(bottom: AppSpacing.page),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: sections,
      ),
    );
  }

  void _addItem(BuildContext context, DateTime now) =>
      context.go('$_base/items/new?date=${formatDayParam(now)}');
}

/// Intestazione: la riga "mer 18 mar · Giorno 4 di 14" (o il conto alla
/// rovescia, o "Viaggio concluso"), 12 peso 600 `primary`, e sotto il
/// titolo grande ([PageTitle]): la tappa del giorno o, se oggi non c'è
/// nessuna tappa da mostrare (viaggio senza tappe o giorno senza tappa), il
/// nome del viaggio.
class _Header extends StatelessWidget {
  const _Header({required this.view, required this.now, required this.title});

  final TodayView view;
  final DateTime now;
  final String title;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).toString();
    final status = switch (view.phase) {
      TodayPhase.before => l10n.todayDaysLeft(view.daysUntilStart),
      TodayPhase.after => l10n.todayTripOver,
      // Durante il viaggio il giorno c'è sempre.
      TodayPhase.during => l10n.itineraryDayOf(view.dayNumber!, view.totalDays),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
          child: Text(
            l10n.todayHeaderLine(DateFormat.MMMEd(locale).format(now), status),
            // 12 e non 14 come nel mock: su un iPhone SE la riga deve
            // stare su una sola riga anche con testo un po' più largo,
            // altrimenti Adesso finisce sotto il bordo.
            style: theme.textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w600,
              letterSpacing: 0,
              color: theme.colorScheme.primary,
            ),
          ),
        ),
        // Sotto il titolo bastano 4: poi c'è lo stacco tra i blocchi.
        PageTitle(title, padding: const EdgeInsets.fromLTRB(20, 0, 20, 4)),
      ],
    );
  }
}

/// Niente da mostrare oggi: icona grande e una frase, come gli altri
/// stati vuoti. Durante il viaggio anche "Aggiungi una voce".
class _EmptyToday extends StatelessWidget {
  const _EmptyToday({required this.onAdd});

  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32),
      child: Column(
        children: [
          Icon(
            Icons.wb_sunny_outlined,
            size: 64,
            color: theme.colorScheme.primary,
          ),
          const SizedBox(height: 16),
          Text(
            l10n.todayEmpty,
            style: theme.textTheme.bodyLarge,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            l10n.todayEmptyHint,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
          if (onAdd != null) ...[
            const SizedBox(height: 16),
            FilledButton(onPressed: onAdd, child: Text(l10n.todayAddItem)),
          ],
        ],
      ),
    );
  }
}
