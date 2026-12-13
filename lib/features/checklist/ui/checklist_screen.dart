import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/app/theme.dart';
import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/core/utils/clock.dart';
import 'package:tplanner/core/widgets/text_validation.dart';
import 'package:tplanner/features/checklist/data/checklist_providers.dart';
import 'package:tplanner/features/checklist/data/checklist_repository.dart';
import 'package:tplanner/features/checklist/data/checklist_tables.dart';
import 'package:tplanner/features/checklist/data/checklist_view.dart';
import 'package:tplanner/features/checklist/ui/checklist_done_bar.dart';
import 'package:tplanner/features/checklist/ui/checklist_drag.dart';
import 'package:tplanner/features/checklist/ui/checklist_item_row.dart';
import 'package:tplanner/features/checklist/ui/checklist_section_view.dart';
import 'package:tplanner/features/checklist/ui/quick_add_row.dart';
import 'package:tplanner/features/documents/data/document_providers.dart';
import 'package:tplanner/features/documents/ui/add_document_sheet.dart';
import 'package:tplanner/features/documents/ui/item_documents_section.dart';
import 'package:tplanner/l10n/app_localizations.dart';

/// La scheda Checklist: le due categorie fisse ("Preparazione viaggio" e
/// "Durante il viaggio"), sempre visibili anche se vuote, ognuna con le
/// sue voci da spuntare. In cima il totale "fatte/totali".
///
/// All'apertura crea le categorie fisse che mancano
/// (`checklistFixedCategoriesProvider`, una volta per viaggio).
///
/// Una voce da fare si trascina tenendola premuta: dentro una categoria
/// manuale cambia posizione, su un'altra categoria ci si sposta (nel punto
/// se è manuale, al suo posto per scadenza se no).
///
/// Quali categorie sono chiuse e quali gruppi "Completate" sono aperti
/// vale finché l'app resta aperta, anche uscendo dal viaggio e rientrando
/// (`checklistFoldsProvider`): non si salva nel database.
class ChecklistScreen extends ConsumerStatefulWidget {
  const ChecklistScreen({super.key, required this.tripId});

  final String tripId;

  @override
  ConsumerState<ChecklistScreen> createState() => _ChecklistScreenState();
}

class _ChecklistScreenState extends ConsumerState<ChecklistScreen> {
  /// Il repository, letto una volta sola: le scritture che finiscono dopo
  /// che la pagina è stata chiusa (es. la spunta dopo l'animazione del
  /// cerchio) non devono più usare `ref`.
  late final ChecklistRepository _repo;

  /// Voci appena eliminate con lo swipe: le nascondo subito, perché la
  /// riga (Dismissible) deve sparire prima che il database risponda.
  final _hidden = <String>{};

  /// Fa scorrere la lista quando, trascinando una voce, il dito arriva al
  /// bordo; c'è solo durante un trascinamento.
  EdgeDraggingAutoScroller? _autoScroller;

  String get _tripId => widget.tripId;

  @override
  void initState() {
    super.initState();
    _repo = ref.read(checklistRepositoryProvider);
    // Rete di sicurezza: le due categorie fisse ci devono essere. Il
    // provider resta in memoria, quindi si scrive una volta per viaggio.
    ref.read(checklistFixedCategoriesProvider(_tripId));
  }

  @override
  void didUpdateWidget(ChecklistScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Stessa pagina riusata per un altro viaggio (es. da un indirizzo
    // diretto): anche lì le categorie fisse ci devono essere.
    if (oldWidget.tripId != widget.tripId) {
      ref.read(checklistFixedCategoriesProvider(_tripId));
    }
  }

  @override
  void dispose() {
    _autoScroller?.stopAutoScroll();
    super.dispose();
  }

  String get _base => '/trips/$_tripId/checklist';

  /// Esegue una scrittura sul database; se non riesce lo dice in basso.
  Future<void> _write(Future<void> Function() action) =>
      action().catchError((Object e) {
        if (mounted) showSaveError(context, e);
      });

  /// "Allega" dalla barra di [item]: Da File / Da Foto, poi il modulo del
  /// documento con la voce già collegata. [item] è quello della barra
  /// toccata, non l'ultima voce spuntata.
  ///
  /// La barra sta nel ScaffoldMessenger dell'app e può restare qualche
  /// secondo dopo che si è usciti dalla Checklist: allora non si apre
  /// niente (il context della pagina non c'è più).
  Future<void> _attach(ChecklistItem item) async {
    if (!mounted) return;
    final picked = await showAddDocumentSheet(context);
    if (picked == null || !mounted) return;
    // Il percorso passa come `extra`, mai nell'indirizzo; la voce sì.
    await context.push(
      '${checklistDocumentsPath(_tripId)}/new?checklistItem=${item.id}',
      extra: picked,
    );
  }

  /// Spunta o toglie la spunta; dopo una spunta, la barra con Annulla.
  ///
  /// Si arriva qui anche dopo l'animazione del cerchio, quando la pagina
  /// potrebbe essere già chiusa: prima si salva, poi (solo se la pagina
  /// c'è ancora) si usa il context.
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
      // Annulla rimette la voce dov'era, senza mandarla in fondo.
      undo: () => _repo.reopenItem(item.id),
      onAttach: () => _attach(item),
    );
  }

  /// Elimina subito (niente conferma) e offre Annulla.
  Future<void> _delete(ChecklistItem item) async {
    final repo = _repo;
    final l10n = AppLocalizations.of(context);
    setState(() => _hidden.add(item.id));
    try {
      await repo.deleteItem(item.id);
    } catch (e) {
      if (mounted) {
        setState(() => _hidden.remove(item.id));
        showSaveError(context, e);
      }
      return;
    }
    if (!mounted) return;
    showChecklistDoneBar(
      context,
      message: l10n.checklistItemDeletedSnack(item.title),
      undo: () async {
        await repo.restoreItem(item.id);
        if (mounted) setState(() => _hidden.remove(item.id));
      },
    );
  }

  bool _isManual(ChecklistCategory c) =>
      c.sortModeValue == ChecklistSortMode.manual;

  /// La voce [dragged] lasciata nella categoria di [target]: prima di
  /// [at] (dopo, se [after]) o, senza [at], in fondo.
  ///
  /// `moveItem` vuole l'indice tra le voci attive come si vedono, senza
  /// quella spostata. Se non cambierebbe nulla non scrive.
  Future<void> _drop(
    ChecklistItem dragged,
    ChecklistSection target, {
    ChecklistItem? at,
    bool after = false,
  }) async {
    final category = target.category;
    final sameCategory = dragged.categoryId == category.id;
    final repo = _repo;
    if (!_isManual(category)) {
      // Per scadenza il posto è automatico: nella stessa categoria non
      // c'è niente da cambiare.
      if (sameCategory) return;
      await _write(
        () => repo.moveItem(dragged.id, toCategoryId: category.id, toIndex: 0),
      );
      return;
    }
    if (at?.id == dragged.id) return; // lasciata su sé stessa
    final others = [
      for (final i in target.active)
        if (i.id != dragged.id) i,
    ];
    var toIndex = at == null ? -1 : others.indexWhere((i) => i.id == at.id);
    if (toIndex < 0) {
      toIndex = others.length;
    } else if (after) {
      toIndex++;
    }
    if (sameCategory &&
        target.active.indexWhere((i) => i.id == dragged.id) == toIndex) {
      return;
    }
    await _write(
      () => repo.moveItem(
        dragged.id,
        toCategoryId: category.id,
        toIndex: toIndex,
      ),
    );
  }

  void _onDragStarted(BuildContext rowContext) {
    final scrollable = Scrollable.maybeOf(rowContext);
    _autoScroller?.stopAutoScroll();
    _autoScroller = scrollable == null
        ? null
        : EdgeDraggingAutoScroller(scrollable, velocityScalar: 50);
  }

  /// Il dito si muove: vicino al bordo della lista, la lista scorre.
  /// Si ascolta il puntatore e non la riga, perché la riga può uscire
  /// dallo schermo (e smettere di ricevere notizie) durante lo scorrimento.
  void _onPointerMove(PointerMoveEvent event) {
    _autoScroller?.startAutoScrollIfNecessary(
      Rect.fromCenter(center: event.position, width: 1, height: 64),
    );
  }

  void _stopAutoScroll([PointerEvent? _]) {
    _autoScroller?.stopAutoScroll();
    _autoScroller = null;
  }

  Future<void> _onCategoryAction(
    ChecklistSection section,
    ChecklistCategoryAction action,
  ) async {
    final category = section.category;
    final repo = _repo;
    switch (action) {
      case ChecklistCategoryAction.addItem:
        context.go('$_base/items/new?category=${category.id}');
      case ChecklistCategoryAction.sortByDue:
        await _write(
          () => repo.setSortMode(category.id, ChecklistSortMode.due),
        );
      case ChecklistCategoryAction.sortManual:
        await _write(
          () => repo.setSortMode(category.id, ChecklistSortMode.manual),
        );
    }
  }

  /// La sezione senza le voci appena eliminate con lo swipe.
  ChecklistSection _visible(ChecklistSection section) {
    if (_hidden.isEmpty) return section;
    bool shown(ChecklistItem i) => !_hidden.contains(i.id);
    return ChecklistSection(
      category: section.category,
      active: section.active.where(shown).toList(),
      completed: section.completed.where(shown).toList(),
    );
  }

  /// Una categoria con le sue righe; tutta la categoria (anche chiusa o
  /// vuota) accetta le voci trascinate, che vanno in fondo.
  Widget _buildSection(
    ChecklistSection section,
    DateTime now,
    ChecklistFolds folds,
    Map<String, List<Document>> documents,
  ) {
    final category = section.category;
    final foldsNotifier = ref.read(checklistFoldsProvider(_tripId).notifier);
    final manual = _isManual(category);
    return ChecklistSectionDropTarget(
      key: ValueKey(category.id),
      // Per scadenza, nella stessa categoria non si riordina.
      canAccept: (dragged) => manual || dragged.categoryId != category.id,
      onDrop: (dragged) => _drop(dragged, section),
      child: ChecklistSectionView(
        section: section,
        collapsed: folds.collapsed.contains(category.id),
        completedOpen: folds.completedOpen.contains(category.id),
        onToggleCollapsed: () {
          // Prima tolgo il focus: l'aggiunta veloce salva il testo valido
          // (quello non valido resta nel campo, nascosto con la categoria).
          FocusManager.instance.primaryFocus?.unfocus();
          foldsNotifier.toggleCollapsed(category.id);
        },
        onToggleCompleted: () => foldsNotifier.toggleCompleted(category.id),
        onAction: (a) => _onCategoryAction(section, a),
        activeFooter: QuickAddRow(
          // Con la chiave il campo (e quanto scritto) sopravvive quando
          // cambiano le righe intorno, es. compare "Completate".
          key: ValueKey('quick-add-${category.id}'),
          tripId: widget.tripId,
          categoryId: category.id,
        ),
        itemBuilder: (item) {
          final row = ChecklistItemRow(
            item: item,
            overdue: isOverdue(item, now),
            showHandle: manual && !item.done,
            onToggle: (done) => _setDone(item, done),
            onDelete: () => _delete(item),
            onTap: () => context.go('$_base/items/${item.id}'),
            onDocumentsTap: documentsTap(
              context,
              checklistDocumentsPath(_tripId),
              documents[item.id],
            ),
          );
          // Le voci fatte non si trascinano.
          if (item.done) return row;
          return ChecklistDraggableItem(
            key: ValueKey(item.id),
            item: item,
            onDragStarted: _onDragStarted,
            onDropOnItem: manual
                ? (dragged, {required after}) =>
                      _drop(dragged, section, at: item, after: after)
                : null,
            child: row,
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final viewAsync = ref.watch(checklistViewProvider(_tripId));
    // "Adesso" serve per le scadenze passate; la vista non lo conosce.
    final now = ref.watch(clockProvider)();
    final view = viewAsync.value;
    final folds = ref.watch(checklistFoldsProvider(_tripId));
    // Una sola query per tutte le righe: voce → documenti collegati.
    final documents = ref.watch(tripChecklistDocumentsProvider(_tripId));

    // Uno Scaffold interno solo per il pulsante +: la barra in alto con il
    // nome del viaggio è già nella cornice (TripShell).
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        // Finché la vista non è caricata non so se esistono categorie:
        // meglio non fare nulla che aprire il modulo sbagliato.
        onPressed: view == null ? null : () => context.go('$_base/items/new'),
        icon: const Icon(Icons.add),
        label: Text(l10n.checklistItemNew),
      ),
      body: viewAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(child: Text(error.toString())),
        data: (view) => Column(
          children: [
            _Toolbar(done: view.doneCount, total: view.totalCount),
            Expanded(
              // Senza categorie: le sta creando
              // `checklistFixedCategoriesProvider`, arrivano a momenti.
              child: view.sections.isEmpty
                  ? const Center(child: CircularProgressIndicator())
                  : Listener(
                      onPointerMove: _onPointerMove,
                      onPointerUp: _stopAutoScroll,
                      onPointerCancel: _stopAutoScroll,
                      child: ListView(
                        padding: const EdgeInsets.only(
                          bottom: AppSpacing.fabClearance,
                        ),
                        children: [
                          for (final section in view.sections)
                            _buildSection(
                              _visible(section),
                              now,
                              folds,
                              documents,
                            ),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Riga in cima: titolo della scheda e totale "fatte/totali".
class _Toolbar extends StatelessWidget {
  const _Toolbar({required this.done, required this.total});

  final int done;
  final int total;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(
        left: AppSpacing.page,
        right: AppSpacing.page,
        top: 4,
      ),
      // Alta come prima, quando c'era il menu ⋮ (48).
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(
          children: [
            Expanded(
              child: Text(
                l10n.tabChecklist,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium,
              ),
            ),
            Text(
              l10n.checklistProgress(done, total),
              style: theme.textTheme.labelLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
