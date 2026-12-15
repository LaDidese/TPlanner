import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/app/theme.dart';
import 'package:tplanner/core/widgets/round_back_button.dart';
import 'package:tplanner/core/widgets/text_validation.dart';
import 'package:tplanner/core/utils/date_input.dart';

import 'package:tplanner/core/utils/reference_data.dart';
import 'package:tplanner/features/trips/data/trip_providers.dart';
import 'package:tplanner/features/trips/ui/trip_dates_text.dart';
import 'package:tplanner/l10n/app_localizations.dart';

/// Modulo per creare un nuovo viaggio.
///
/// È uno "Stateful" widget perché deve ricordare cosa ha scritto l'utente
/// (testi, date scelte, menu) mentre compila il modulo.
class TripFormScreen extends ConsumerStatefulWidget {
  const TripFormScreen({super.key});

  @override
  ConsumerState<TripFormScreen> createState() => _TripFormScreenState();
}

class _TripFormScreenState extends ConsumerState<TripFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _destinationController = TextEditingController();

  DateTimeRange? _dates;
  String _timeZone = defaultTimeZone;
  String _currency = defaultCurrency;
  bool _datesMissing = false;
  bool _saving = false;

  @override
  void dispose() {
    // I controller occupano risorse: vanno liberati, come una free() in C.
    _titleController.dispose();
    _destinationController.dispose();
    super.dispose();
  }

  Future<void> _pickDates() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final picked = await showDateRangePicker(
      context: context,
      calendarDelegate: const AppCalendarDelegate(),
      builder: AppTheme.datePickerBuilder,
      firstDate: DateTime(today.year - 5),
      lastDate: DateTime(today.year + 10),
      initialDateRange: _dates,
    );
    if (picked != null) {
      setState(() {
        _dates = picked;
        _datesMissing = false;
      });
    }
  }

  Future<void> _save() async {
    final formOk = _formKey.currentState!.validate();
    setState(() => _datesMissing = _dates == null);
    if (!formOk || _dates == null) return;

    setState(() => _saving = true);
    try {
      await ref
          .read(tripRepositoryProvider)
          .createTrip(
            title: _titleController.text,
            destination: _destinationController.text,
            startDate: _dates!.start,
            endDate: _dates!.end,
            timeZone: _timeZone,
            baseCurrency: _currency,
          );
      // Dopo un'attesa (await) la schermata potrebbe essere già stata chiusa:
      // `mounted` dice se esiste ancora.
      if (mounted) context.pop();
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      showSaveError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        // Una X invece della freccia: si chiude senza salvare.
        leading: const RoundBackButton.close(),
        title: Text(l10n.tripFormTitle),
        actions: [
          TextButton(
            onPressed: _saving ? null : _save,
            child: Text(l10n.tripFormSave),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _titleController,
              decoration: InputDecoration(
                labelText: l10n.tripFormName,
                hintText: l10n.tripFormNameHint,
              ),
              textCapitalization: TextCapitalization.sentences,
              maxLength: 100,
              validator: textValidator(context, max: 100),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _destinationController,
              decoration: InputDecoration(
                labelText: l10n.tripFormDestination,
                hintText: l10n.tripFormDestinationHint,
              ),
              textCapitalization: TextCapitalization.words,
              maxLength: 200,
              validator: textValidator(context, max: 200, required: false),
            ),
            const SizedBox(height: 8),
            InkWell(
              onTap: _pickDates,
              borderRadius: BorderRadius.circular(AppShapes.field),
              child: InputDecorator(
                decoration: InputDecoration(
                  labelText: l10n.tripFormDates,
                  errorText: _datesMissing ? l10n.tripFormDatesRequired : null,
                  suffixIcon: const Icon(Icons.date_range),
                ),
                child: Text(
                  _dates == null
                      ? l10n.tripFormDatesPick
                      : formatTripDates(context, _dates!.start, _dates!.end),
                  style: _dates == null
                      ? theme.textTheme.bodyLarge?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        )
                      : theme.textTheme.bodyLarge,
                ),
              ),
            ),
            const SizedBox(height: 24),
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: _timeZone,
              decoration: InputDecoration(labelText: l10n.tripFormTimeZone),
              items: [
                for (final tz in commonTimeZones)
                  DropdownMenuItem(value: tz, child: Text(tz)),
              ],
              onChanged: (value) => setState(() => _timeZone = value!),
            ),
            const SizedBox(height: 24),
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: _currency,
              decoration: InputDecoration(labelText: l10n.tripFormCurrency),
              items: [
                for (final code in commonCurrencies)
                  DropdownMenuItem(value: code, child: Text(code)),
              ],
              onChanged: (value) => setState(() => _currency = value!),
            ),
            const SizedBox(height: 32),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              onPressed: _saving ? null : _save,
              icon: const Icon(Icons.check),
              label: Text(l10n.tripFormSave),
            ),
          ],
        ),
      ),
    );
  }
}
