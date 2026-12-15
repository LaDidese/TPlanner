import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/app/theme.dart';
import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/core/utils/clock.dart';
import 'package:tplanner/core/utils/date_input.dart';
import 'package:tplanner/core/utils/dates.dart';
import 'package:tplanner/core/widgets/button_group.dart';
import 'package:tplanner/core/widgets/round_back_button.dart';
import 'package:tplanner/core/widgets/text_validation.dart';
import 'package:tplanner/features/checklist/data/checklist_providers.dart';
import 'package:tplanner/features/checklist/ui/checklist_category_label.dart';
import 'package:tplanner/features/documents/ui/item_documents_section.dart';
import 'package:tplanner/l10n/app_localizations.dart';

/// Modulo per creare o modificare una voce della checklist.
///
/// - [itemId] null: nuova voce, nella categoria [categoryId] se indicata,
///   altrimenti nella prima (Preparazione viaggio);
/// - [itemId] presente: modifica di quella voce, con il pulsante Elimina.
///
/// La categoria si sceglie fra le due fisse con un gruppo di pulsanti
/// uniti ([ChoiceButtonGroup]): con il testo grande le etichette vanno su
/// due righe invece di tagliarsi. Cambiando categoria la voce va in fondo
/// alla nuova (lo fa `updateItem`).
class ChecklistItemFormScreen extends ConsumerStatefulWidget {
  const ChecklistItemFormScreen({
    super.key,
    required this.tripId,
    this.itemId,
    this.categoryId,
    this.documentsPath,
  });

  final String tripId;
  final String? itemId;
  final String? categoryId;

  /// Indirizzo dei documenti della scheda da cui si è aperto il modulo
  /// (es. Oggi); null = quello predefinito della voce.
  final String? documentsPath;

  @override
  ConsumerState<ChecklistItemFormScreen> createState() =>
      _ChecklistItemFormScreenState();
}

class _ChecklistItemFormScreenState
    extends ConsumerState<ChecklistItemFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();

  /// Le categorie del viaggio, lette una volta all'apertura. Null finché
  /// non sono caricate.
  List<ChecklistCategory>? _categories;
  String? _categoryId;
  DateTime? _dueDate;
  bool _saving = false;

  bool get _isEdit => widget.itemId != null;

  @override
  void initState() {
    super.initState();
    // Ascolto categorie e voce: quando arrivano dal database riempio i
    // campi (un semplice ref.read non riceverebbe i dati dello Stream).
    ref.listenManual(
      checklistCategoriesProvider(widget.tripId),
      (_, _) => _fillOnce(),
      fireImmediately: true,
    );
    if (_isEdit) {
      ref.listenManual(
        checklistItemProvider(widget.itemId!),
        (_, _) => _fillOnce(),
        fireImmediately: true,
      );
    }
  }

  /// Riempie i campi la prima volta che i dati sono disponibili. Le volte
  /// successive non tocca niente, per non cancellare ciò che l'utente
  /// sta scrivendo.
  void _fillOnce() {
    if (_categories != null) return;
    final categories = ref
        .read(checklistCategoriesProvider(widget.tripId))
        .value;
    // Vuote solo per un attimo, mentre la Checklist crea quelle fisse.
    if (categories == null || categories.isEmpty) return;
    ChecklistItem? item;
    if (_isEdit) {
      item = ref.read(checklistItemProvider(widget.itemId!)).value;
      if (item == null) return;
    }

    final wanted = item?.categoryId ?? widget.categoryId;
    setState(() {
      _categories = categories;
      if (categories.any((c) => c.id == wanted)) {
        _categoryId = wanted;
      } else if (categories.isNotEmpty) {
        _categoryId = categories.first.id;
      }
      if (item != null) {
        _titleController.text = item.title;
        _dueDate = item.dueDate;
      }
    });
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  /// Il calendario lavora con date locali: converto da e verso la
  /// mezzanotte UTC che salviamo nel database.
  static DateTime _local(DateTime utcDay) =>
      DateTime(utcDay.year, utcDay.month, utcDay.day);

  Future<void> _pickDate() async {
    final today = calendarDateUtc(ref.read(clockProvider)());
    final initial = _dueDate ?? today;
    // La scadenza può stare anche fuori dal viaggio; il calendario include
    // sempre la data attuale, altrimenti non si potrebbe aprire.
    final first = initial.isBefore(DateTime.utc(2000))
        ? initial
        : DateTime.utc(2000);
    final last = initial.isAfter(DateTime.utc(2100))
        ? initial
        : DateTime.utc(2100);
    final picked = await showDatePicker(
      context: context,
      calendarDelegate: const AppCalendarDelegate(),
      builder: AppTheme.datePickerBuilder,
      initialDate: _local(initial),
      firstDate: _local(first),
      lastDate: _local(last),
    );
    if (picked != null) setState(() => _dueDate = calendarDateUtc(picked));
  }

  /// Fila di scelte rapide sotto il campo Scadenza. Selezionata quella che
  /// corrisponde alla scadenza attuale; "Scegli…" quando la data non è
  /// oggi, domani o fra una settimana.
  Widget _quickDates(AppLocalizations l10n, DateTime? dueDate) {
    final today = calendarDateUtc(ref.read(clockProvider)());
    // Giorni di calendario, non durate di 24 ore: DateTime.utc normalizza
    // il giorno oltre fine mese.
    final tomorrow = DateTime.utc(today.year, today.month, today.day + 1);
    final nextWeek = DateTime.utc(today.year, today.month, today.day + 7);
    final isQuick =
        dueDate == today || dueDate == tomorrow || dueDate == nextWeek;

    Widget chip(String label, bool selected, VoidCallback onTap) => ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
    );

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        chip(
          l10n.checklistDueToday,
          dueDate == today,
          () => setState(() => _dueDate = today),
        ),
        chip(
          l10n.checklistDueTomorrow,
          dueDate == tomorrow,
          () => setState(() => _dueDate = tomorrow),
        ),
        chip(
          l10n.checklistDueNextWeek,
          dueDate == nextWeek,
          () => setState(() => _dueDate = nextWeek),
        ),
        chip(l10n.checklistDuePick, dueDate != null && !isQuick, _pickDate),
        chip(
          l10n.checklistDueNone,
          dueDate == null,
          () => setState(() => _dueDate = null),
        ),
      ],
    );
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final categoryId = _categoryId;
    if (categoryId == null) return;

    setState(() => _saving = true);
    final repo = ref.read(checklistRepositoryProvider);
    try {
      if (_isEdit) {
        await repo.updateItem(
          widget.itemId!,
          categoryId: categoryId,
          title: _titleController.text,
          dueDate: _dueDate,
        );
      } else {
        await repo.createItem(
          tripId: widget.tripId,
          categoryId: categoryId,
          title: _titleController.text,
          dueDate: _dueDate,
        );
      }
      // Navigator.pop funziona sia con go_router sia nei test.
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      _failed(e);
    }
  }

  /// Un salvataggio o un'eliminazione non è riuscito: riattivo i pulsanti
  /// e lo dico all'utente, invece di restare bloccato.
  void _failed(Object error) {
    if (!mounted) return;
    setState(() => _saving = false);
    showSaveError(context, error);
  }

  Future<void> _delete() async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(l10n.itemDeleteConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.formCancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.formDelete),
          ),
        ],
      ),
    );
    // Durante il dialogo la pagina potrebbe essere stata chiusa.
    if (confirmed != true || !mounted) return;

    setState(() => _saving = true);
    // Una barra "completata" di questa voce, ancora aperta sotto, non deve
    // offrire Allega/Annulla su una voce che non c'è più.
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(checklistRepositoryProvider).deleteItem(widget.itemId!);
      messenger.hideCurrentSnackBar();
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      _failed(e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final localizations = MaterialLocalizations.of(context);
    final categories = _categories;
    final dueDate = _dueDate;
    // In modifica, se la voce non c'è più (cancellata altrove) e il modulo
    // non è mai stato riempito, non resta che dirlo.
    final itemMissing =
        _isEdit &&
        categories == null &&
        ref.watch(checklistItemProvider(widget.itemId!))
            is AsyncData<ChecklistItem?> &&
        ref.watch(checklistItemProvider(widget.itemId!)).value == null;

    return Scaffold(
      appBar: AppBar(
        // Una X tonda invece della freccia: si chiude senza salvare.
        leading: const RoundBackButton.close(),
        title: Text(_isEdit ? l10n.checklistItemEdit : l10n.checklistItemNew),
        actions: [
          TextButton(
            onPressed: _saving || _categoryId == null ? null : _save,
            child: Text(l10n.formSave),
          ),
        ],
      ),
      body: itemMissing
          ? Center(child: Text(l10n.checklistItemNotFound))
          : categories == null
          ? const Center(child: CircularProgressIndicator())
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  TextFormField(
                    controller: _titleController,
                    decoration: InputDecoration(
                      labelText: l10n.checklistItemTitle,
                    ),
                    textCapitalization: TextCapitalization.sentences,
                    maxLength: 200,
                    validator: textValidator(context, max: 200),
                  ),
                  const SizedBox(height: 8),
                  _CategoryPicker(
                    categories: categories,
                    selectedId: _categoryId ?? categories.first.id,
                    onSelected: (id) => setState(() => _categoryId = id),
                  ),
                  const SizedBox(height: 24),
                  InkWell(
                    onTap: _pickDate,
                    borderRadius: BorderRadius.circular(AppShapes.field),
                    child: InputDecorator(
                      decoration: InputDecoration(
                        labelText: l10n.checklistItemDueDate,
                        suffixIcon: const Icon(Icons.event),
                      ),
                      child: Text(
                        dueDate == null
                            ? l10n.checklistItemNoDueDate
                            : localizations.formatFullDate(_local(dueDate)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  _quickDates(l10n, dueDate),
                  // Solo per le voci già salvate, come nell'itinerario: a
                  // una voce nuova si allega dopo averla salvata.
                  if (_isEdit) ...[
                    const SizedBox(height: 24),
                    ItemDocumentsSection(
                      tripId: widget.tripId,
                      itemId: widget.itemId!,
                      documentsPath: widget.documentsPath,
                      target: DocumentLinkTarget.checklist,
                    ),
                  ],
                  const SizedBox(height: 32),
                  // "Salva" pieno a tutta larghezza, alto 48.
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                    ),
                    onPressed: _saving || _categoryId == null ? null : _save,
                    icon: const Icon(Icons.check),
                    label: Text(l10n.formSave),
                  ),
                  if (_isEdit) ...[
                    const SizedBox(height: 12),
                    // Azione distruttiva: testo rosso (colore "error").
                    TextButton.icon(
                      onPressed: _saving ? null : _delete,
                      style: TextButton.styleFrom(
                        foregroundColor: Theme.of(context).colorScheme.error,
                      ),
                      icon: const Icon(Icons.delete_outline),
                      label: Text(l10n.checklistItemDelete),
                    ),
                  ],
                ],
              ),
            ),
    );
  }
}

/// "Categoria" e, sotto, le due categorie fisse in un gruppo di pulsanti
/// uniti a scelta singola ([ChoiceButtonGroup]); scelta quella attuale.
/// Con il testo grande le etichette vanno su due righe invece di tagliarsi.
class _CategoryPicker extends StatelessWidget {
  const _CategoryPicker({
    required this.categories,
    required this.selectedId,
    required this.onSelected,
  });

  final List<ChecklistCategory> categories;
  final String selectedId;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        Text(
          l10n.checklistItemCategory,
          style: theme.textTheme.labelLarge?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        ChoiceButtonGroup<String>(
          choices: [
            for (final c in categories)
              ButtonGroupChoice(
                value: c.id,
                label: checklistCategoryLabel(l10n, c),
              ),
          ],
          selected: selectedId,
          onChanged: onSelected,
        ),
      ],
    );
  }
}
