import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/app/theme.dart';
import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/core/map/geo_point.dart';
import 'package:tplanner/core/utils/date_input.dart';
import 'package:tplanner/core/widgets/round_back_button.dart';
import 'package:tplanner/core/widgets/text_validation.dart';
import 'package:tplanner/features/itinerary/data/itinerary_providers.dart';
import 'package:tplanner/features/itinerary/data/itinerary_repository.dart';
import 'package:tplanner/features/itinerary/data/stop_dates.dart';
import 'package:tplanner/features/itinerary/ui/stop_location_field.dart';
import 'package:tplanner/features/trips/data/trip_providers.dart';
import 'package:tplanner/features/trips/ui/trip_dates_text.dart';
import 'package:tplanner/l10n/app_localizations.dart';

/// Modulo per creare o modificare una tappa.
///
/// - [stopId] null: nuova tappa;
/// - [stopId] presente: modifica di quella tappa, con il pulsante Elimina.
class StopFormScreen extends ConsumerStatefulWidget {
  const StopFormScreen({super.key, required this.tripId, this.stopId});

  final String tripId;
  final String? stopId;

  @override
  ConsumerState<StopFormScreen> createState() => _StopFormScreenState();
}

class _StopFormScreenState extends ConsumerState<StopFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _notesController = TextEditingController();

  /// Il viaggio (serve per i limiti del calendario). Null finché non è
  /// caricato.
  Trip? _trip;

  /// Le altre tappe del viaggio: servono per proporre le date e per
  /// disattivare nel calendario i giorni già occupati.
  List<Stop> _stops = const [];

  /// Arrivo e partenza, come date locali (quelle che usa il calendario).
  DateTimeRange? _dates;
  bool _datesMissing = false;

  /// Nome della tappa con cui le date si sovrappongono (errore dal
  /// salvataggio), oppure null.
  String? _overlapWith;
  bool _saving = false;

  /// Posizione della tappa: caricata in modifica, scelta da un
  /// suggerimento o dalla mappa, tolta con "Rimuovi posizione".
  /// Null = nessuna posizione (si salva senza, la rete non serve).
  GeoPoint? _position;

  bool get _isEdit => widget.stopId != null;

  @override
  void initState() {
    super.initState();
    // Come nel modulo della voce: ascolto i provider e riempio i campi
    // alla prima risposta del database.
    ref.listenManual(
      tripProvider(widget.tripId),
      (_, _) => _fillOnce(),
      fireImmediately: true,
    );
    // Le tappe si seguono sempre (non solo la prima volta): se ne cambia
    // una, il calendario lo sa.
    ref.listenManual(stopsProvider(widget.tripId), (_, next) {
      final stops = next.value;
      if (stops == null) return;
      if (_trip != null) {
        setState(() => _stops = stops);
      } else {
        _stops = stops;
        _fillOnce();
      }
    }, fireImmediately: true);
    if (_isEdit) {
      ref.listenManual(
        stopProvider(widget.stopId!),
        (_, _) => _fillOnce(),
        fireImmediately: true,
      );
    }
  }

  void _fillOnce() {
    if (_trip != null) return;
    final trip = ref.read(tripProvider(widget.tripId)).value;
    if (trip == null) return;
    final stops = ref.read(stopsProvider(widget.tripId)).value;
    if (stops == null) return;
    Stop? stop;
    if (_isEdit) {
      stop = ref.read(stopProvider(widget.stopId!)).value;
      if (stop == null) return;
    }

    setState(() {
      _trip = trip;
      _stops = stops;
      if (stop != null) {
        _nameController.text = stop.name;
        _notesController.text = stop.notes;
        _position = stop.position;
        _dates = DateTimeRange(
          start: _local(stop.arrivalDate),
          end: _local(stop.departureDate),
        );
      } else if (suggestStopDates(trip, stops) case (final from, final to)) {
        // Nuova tappa: propongo il primo giorno libero, una notte.
        _dates = DateTimeRange(start: _local(from), end: _local(to));
      }
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  /// Da mezzanotte UTC (database) a data locale (calendario).
  static DateTime _local(DateTime utcDay) =>
      DateTime(utcDay.year, utcDay.month, utcDay.day);

  Future<void> _pickDates() async {
    final trip = _trip!;
    var first = _local(trip.startDate);
    var last = _local(trip.endDate);
    // Una tappa già fuori dalle date del viaggio resta selezionabile.
    final current = _dates;
    if (current != null) {
      if (current.start.isBefore(first)) first = current.start;
      if (current.end.isAfter(last)) last = current.end;
    }
    final picked = await showDateRangePicker(
      context: context,
      calendarDelegate: const AppCalendarDelegate(),
      builder: AppTheme.datePickerBuilder,
      firstDate: first,
      lastDate: last,
      initialDateRange: current,
      // I giorni occupati da altre tappe non si possono scegliere.
      selectableDayPredicate: (day, start, _) =>
          isSelectableStopDay(day, start, _stops, ignoreId: widget.stopId),
    );
    if (picked != null) {
      setState(() {
        _dates = picked;
        _datesMissing = false;
        _overlapWith = null;
      });
    }
  }

  Future<void> _save() async {
    final formOk = _formKey.currentState!.validate();
    setState(() => _datesMissing = _dates == null);
    if (!formOk || _dates == null) return;

    setState(() => _saving = true);
    final repo = ref.read(itineraryRepositoryProvider);
    try {
      await _write(repo);
      if (mounted) Navigator.of(context).pop();
    } on StopOverlapException catch (e) {
      // Un'altra tappa occupa già quelle date: lo dico sul campo delle date.
      if (!mounted) return;
      setState(() {
        _saving = false;
        _overlapWith = e.other.name;
      });
    } catch (e) {
      // Qualsiasi altro errore: messaggio in basso e pulsanti riattivati.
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

  Future<void> _write(ItineraryRepository repo) async {
    if (_isEdit) {
      await repo.updateStop(
        widget.stopId!,
        name: _nameController.text,
        arrivalDate: _dates!.start,
        departureDate: _dates!.end,
        notes: _notesController.text,
        position: _position,
      );
    } else {
      await repo.createStop(
        tripId: widget.tripId,
        name: _nameController.text,
        arrivalDate: _dates!.start,
        departureDate: _dates!.end,
        notes: _notesController.text,
        position: _position,
      );
    }
  }

  Future<void> _delete() async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(l10n.stopDeleteConfirm),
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
      await ref.read(itineraryRepositoryProvider).deleteStop(widget.stopId!);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      _failed(e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final dates = _dates;

    return Scaffold(
      appBar: AppBar(
        // Una X tonda invece della freccia: si chiude senza salvare.
        leading: const RoundBackButton.close(),
        title: Text(_isEdit ? l10n.stopFormEditTitle : l10n.stopFormNewTitle),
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
                  // Nome con suggerimenti di luoghi e posizione della tappa.
                  StopLocationField(
                    nameController: _nameController,
                    position: _position,
                    onPositionChanged: (p) => setState(() => _position = p),
                    tripId: widget.tripId,
                    arrival: dates?.start,
                  ),
                  const SizedBox(height: 8),
                  InkWell(
                    onTap: _pickDates,
                    borderRadius: BorderRadius.circular(AppShapes.field),
                    child: InputDecorator(
                      decoration: InputDecoration(
                        labelText: l10n.stopFormDates,
                        errorText: _datesMissing
                            ? l10n.stopFormDatesRequired
                            : _overlapWith == null
                            ? null
                            : l10n.stopFormOverlap(_overlapWith!),
                        suffixIcon: const Icon(Icons.date_range),
                      ),
                      child: Text(
                        dates == null
                            ? l10n.stopFormDatesPick
                            : formatTripDates(context, dates.start, dates.end),
                        style: dates == null
                            ? theme.textTheme.bodyLarge?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              )
                            : theme.textTheme.bodyLarge,
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  TextFormField(
                    controller: _notesController,
                    decoration: InputDecoration(labelText: l10n.stopFormNotes),
                    minLines: 2,
                    maxLines: 6,
                  ),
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
