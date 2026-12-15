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
import 'package:tplanner/features/documents/ui/item_documents_section.dart';
import 'package:tplanner/features/itinerary/data/itinerary_items_table.dart';
import 'package:tplanner/features/itinerary/data/itinerary_providers.dart';
import 'package:tplanner/features/trips/data/trip_providers.dart';
import 'package:tplanner/l10n/app_localizations.dart';

/// Modulo per creare o modificare una voce dell'itinerario.
///
/// - [itemId] null: nuova voce, sul giorno [initialDate] se indicato;
/// - [itemId] presente: modifica di quella voce, con il pulsante Elimina.
class ItemFormScreen extends ConsumerStatefulWidget {
  const ItemFormScreen({
    super.key,
    required this.tripId,
    this.itemId,
    this.initialDate,
    this.documentsPath,
  });

  final String tripId;
  final String? itemId;
  final DateTime? initialDate;

  /// Indirizzo dei documenti della scheda da cui si è aperto il modulo
  /// (es. Oggi); null = quello predefinito della voce.
  final String? documentsPath;

  @override
  ConsumerState<ItemFormScreen> createState() => _ItemFormScreenState();
}

class _ItemFormScreenState extends ConsumerState<ItemFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _placeController = TextEditingController();
  final _notesController = TextEditingController();

  /// Il viaggio, letto una volta all'apertura (serve per i limiti del
  /// calendario). Null finché non è caricato.
  Trip? _trip;
  ItemKind _kind = ItemKind.activity;
  DateTime _date = DateTime.utc(2000);
  int? _minutes;
  bool _saving = false;

  bool get _isEdit => widget.itemId != null;

  @override
  void initState() {
    super.initState();
    // "Ascolto" viaggio e voce: quando arrivano dal database riempio i
    // campi. Un semplice ref.read non basterebbe: senza ascoltatori,
    // il provider non riceve i dati dello Stream.
    ref.listenManual(
      tripProvider(widget.tripId),
      (_, _) => _fillOnce(),
      fireImmediately: true,
    );
    if (_isEdit) {
      ref.listenManual(
        itineraryItemProvider(widget.itemId!),
        (_, _) => _fillOnce(),
        fireImmediately: true,
      );
    }
  }

  /// Riempie i campi la prima volta che viaggio e (in modifica) voce sono
  /// disponibili. Le volte successive non tocca niente, per non
  /// cancellare quello che l'utente sta scrivendo.
  void _fillOnce() {
    if (_trip != null) return;
    final trip = ref.read(tripProvider(widget.tripId)).value;
    if (trip == null) return;
    ItineraryItem? item;
    if (_isEdit) {
      item = ref.read(itineraryItemProvider(widget.itemId!)).value;
      if (item == null) return;
    }

    setState(() {
      _trip = trip;
      if (item != null) {
        _titleController.text = item.title;
        _placeController.text = item.place;
        _notesController.text = item.notes;
        _kind = item.kind;
        _date = item.date;
        _minutes = item.startMinutes;
      } else {
        _date = widget.initialDate ?? _defaultDay(trip);
      }
    });
  }

  /// Giorno proposto per una nuova voce: oggi (orologio dell'app, cioè la
  /// data del telefono) se cade nel viaggio, altrimenti il primo giorno.
  DateTime _defaultDay(Trip trip) {
    final today = calendarDateUtc(ref.read(clockProvider)());
    final inTrip =
        !today.isBefore(trip.startDate) && !today.isAfter(trip.endDate);
    return inTrip ? today : trip.startDate;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _placeController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  /// Il calendario lavora con date locali: converto da e verso la
  /// mezzanotte UTC che salviamo nel database.
  static DateTime _local(DateTime utcDay) =>
      DateTime(utcDay.year, utcDay.month, utcDay.day);

  Future<void> _pickDate() async {
    final trip = _trip!;
    // Se la voce è fuori dalle date del viaggio, il calendario la include
    // comunque, altrimenti non si potrebbe aprire.
    final first = _date.isBefore(trip.startDate) ? _date : trip.startDate;
    final last = _date.isAfter(trip.endDate) ? _date : trip.endDate;
    final picked = await showDatePicker(
      context: context,
      calendarDelegate: const AppCalendarDelegate(),
      builder: AppTheme.datePickerBuilder,
      initialDate: _local(_date),
      firstDate: _local(first),
      lastDate: _local(last),
    );
    if (picked != null) setState(() => _date = calendarDateUtc(picked));
  }

  Future<void> _pickTime() async {
    final current = _minutes ?? minutesOf(9, 0);
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current ~/ 60, minute: current % 60),
    );
    if (picked != null) {
      setState(() => _minutes = minutesOf(picked.hour, picked.minute));
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _saving = true);
    final repo = ref.read(itineraryRepositoryProvider);
    try {
      if (_isEdit) {
        await repo.updateItem(
          widget.itemId!,
          date: _date,
          startMinutes: _minutes,
          kind: _kind,
          title: _titleController.text,
          place: _placeController.text,
          notes: _notesController.text,
        );
      } else {
        await repo.createItem(
          tripId: widget.tripId,
          date: _date,
          startMinutes: _minutes,
          kind: _kind,
          title: _titleController.text,
          place: _placeController.text,
          notes: _notesController.text,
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
    if (confirmed != true) return;

    setState(() => _saving = true);
    try {
      await ref.read(itineraryRepositoryProvider).deleteItem(widget.itemId!);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      _failed(e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final localizations = MaterialLocalizations.of(context);
    final minutes = _minutes;

    return Scaffold(
      appBar: AppBar(
        // Una X tonda invece della freccia: si chiude senza salvare.
        leading: const RoundBackButton.close(),
        title: Text(_isEdit ? l10n.itemFormEditTitle : l10n.itemFormNewTitle),
        actions: [
          TextButton(
            onPressed: _saving || _trip == null ? null : _save,
            child: Text(l10n.formSave),
          ),
        ],
      ),
      body: _trip == null
          ? const Center(child: CircularProgressIndicator())
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  TextFormField(
                    controller: _titleController,
                    decoration: InputDecoration(labelText: l10n.itemFormTitle),
                    textCapitalization: TextCapitalization.sentences,
                    maxLength: 200,
                    validator: textValidator(context, max: 200),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    l10n.itemFormKind,
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 8),
                  // Gruppo di pulsanti uniti a scelta singola (al posto del
                  // SegmentedButton). Senza icone, come nel mock: a 320 px
                  // con il testo grande le etichette hanno più spazio.
                  ChoiceButtonGroup<ItemKind>(
                    choices: [
                      ButtonGroupChoice(
                        value: ItemKind.activity,
                        label: l10n.itemKindActivity,
                      ),
                      ButtonGroupChoice(
                        value: ItemKind.transport,
                        label: l10n.itemKindTransport,
                      ),
                      ButtonGroupChoice(
                        value: ItemKind.stay,
                        label: l10n.itemKindStay,
                      ),
                    ],
                    selected: _kind,
                    onChanged: (kind) => setState(() => _kind = kind),
                  ),
                  const SizedBox(height: 24),
                  InkWell(
                    onTap: _pickDate,
                    borderRadius: BorderRadius.circular(AppShapes.field),
                    child: InputDecorator(
                      decoration: InputDecoration(
                        labelText: l10n.itemFormDate,
                        suffixIcon: const Icon(Icons.event),
                      ),
                      child: Text(localizations.formatFullDate(_local(_date))),
                    ),
                  ),
                  const SizedBox(height: 24),
                  InkWell(
                    onTap: _pickTime,
                    borderRadius: BorderRadius.circular(AppShapes.field),
                    child: InputDecorator(
                      decoration: InputDecoration(
                        labelText: l10n.itemFormTime,
                        suffixIcon: minutes == null
                            ? const Icon(Icons.schedule)
                            : IconButton(
                                icon: const Icon(Icons.clear),
                                tooltip: l10n.itemFormRemoveTime,
                                onPressed: () =>
                                    setState(() => _minutes = null),
                              ),
                      ),
                      child: Text(
                        minutes == null
                            ? l10n.itemFormNoTime
                            : formatMinutes(minutes),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  TextFormField(
                    controller: _placeController,
                    decoration: InputDecoration(labelText: l10n.itemFormPlace),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _notesController,
                    decoration: InputDecoration(labelText: l10n.itemFormNotes),
                    minLines: 2,
                    maxLines: 6,
                  ),
                  // Solo per le voci già salvate (scelta di Davide): a una
                  // voce nuova si allega dopo averla salvata.
                  if (_isEdit) ...[
                    const SizedBox(height: 24),
                    ItemDocumentsSection(
                      tripId: widget.tripId,
                      itemId: widget.itemId!,
                      documentsPath: widget.documentsPath,
                    ),
                  ],
                  const SizedBox(height: 32),
                  // "Salva" pieno a tutta larghezza, alto 48.
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                    ),
                    onPressed: _saving ? null : _save,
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
                      label: Text(l10n.formDelete),
                    ),
                  ],
                ],
              ),
            ),
    );
  }
}
