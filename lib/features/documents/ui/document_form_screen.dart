import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/core/utils/clock.dart';
import 'package:tplanner/core/utils/date_input.dart';
import 'package:tplanner/core/utils/dates.dart';
import 'package:tplanner/core/widgets/text_validation.dart';
import 'package:tplanner/features/documents/data/document_file_store.dart';
import 'package:tplanner/features/documents/data/document_providers.dart';
import 'package:tplanner/features/documents/ui/add_document_sheet.dart';
import 'package:tplanner/features/itinerary/data/itinerary_providers.dart';
import 'package:tplanner/features/itinerary/data/itinerary_view.dart';
import 'package:tplanner/l10n/app_localizations.dart';

/// Modulo per creare o modificare un documento.
///
/// - [documentId] null: nuovo documento dal file [sourcePath] (già scelto
///   con "Da File" / "Da Foto"); [sourceIsPhoto] propone il titolo
///   "Immagine"; [initialItemId] è la voce da collegare subito, se c'è;
/// - [documentId] presente: modifica, con "Sostituisci file" ed "Elimina".
class DocumentFormScreen extends ConsumerStatefulWidget {
  const DocumentFormScreen({
    super.key,
    required this.tripId,
    this.documentId,
    this.sourcePath,
    this.sourceIsPhoto = false,
    this.initialItemId,
  });

  final String tripId;
  final String? documentId;
  final String? sourcePath;
  final bool sourceIsPhoto;
  final String? initialItemId;

  @override
  ConsumerState<DocumentFormScreen> createState() => _DocumentFormScreenState();
}

/// Una riga del menu "Voce collegata": intestazione di un giorno (non
/// selezionabile) oppure una voce.
class _ItemChoice {
  const _ItemChoice.header(this.label) : item = null, selectedLabel = '';
  const _ItemChoice.item(this.item, this.label, this.selectedLabel);

  final ItineraryItem? item;

  /// Testo nel menu aperto.
  final String label;

  /// Testo nel campo chiuso, quando la voce è scelta ("Giorno 2 · Treno").
  final String selectedLabel;
}

class _DocumentFormScreenState extends ConsumerState<DocumentFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();

  /// Le voci dell'itinerario lette all'apertura; null finché non sono
  /// caricate (e finché il modulo non è stato riempito).
  ItineraryView? _view;
  String? _itemId;
  DateTime? _expiresAt;
  bool _saving = false;

  bool get _isEdit => widget.documentId != null;

  @override
  void initState() {
    super.initState();
    // Come nel modulo della checklist: quando i dati arrivano dal
    // database riempio i campi una volta sola.
    ref.listenManual(
      itineraryViewProvider(widget.tripId),
      (_, _) => _fillOnce(),
      fireImmediately: true,
    );
    if (_isEdit) {
      ref.listenManual(
        documentProvider(widget.documentId!),
        (_, _) => _fillOnce(),
        fireImmediately: true,
      );
    }
  }

  bool _titleProposed = false;

  /// Titolo proposto per un nuovo documento. Sta qui e non in initState
  /// perché i testi tradotti si possono leggere solo da questo momento.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_titleProposed || _isEdit || widget.sourcePath == null) return;
    _titleProposed = true;
    _titleController.text = widget.sourceIsPhoto
        ? AppLocalizations.of(context).documentPhotoTitle
        : _titleFromPath(widget.sourcePath!);
  }

  void _fillOnce() {
    if (_view != null) return;
    final view = ref.read(itineraryViewProvider(widget.tripId)).value;
    if (view == null) return;
    Document? doc;
    if (_isEdit) {
      doc = ref.read(documentProvider(widget.documentId!)).value;
      if (doc == null) return;
    }

    final itemIds = _allItems(view).map((i) => i.id).toSet();
    final wanted = doc?.itemId ?? widget.initialItemId;
    setState(() {
      _view = view;
      // Una voce che non c'è più vale come "Nessuna".
      _itemId = itemIds.contains(wanted) ? wanted : null;
      if (doc != null) {
        _titleController.text = doc.title;
        _expiresAt = doc.expiresAt;
      }
    });
  }

  /// Nome del file senza cartella né estensione: "…/Biglietto.pdf" →
  /// "Biglietto".
  static String _titleFromPath(String path) {
    final name = path.split(RegExp(r'[/\\]')).last;
    final dot = name.lastIndexOf('.');
    final title = dot > 0 ? name.substring(0, dot) : name;
    // Il titolo nel database ha al massimo 200 caratteri.
    return title.length > 200 ? title.substring(0, 200) : title;
  }

  static List<ItineraryItem> _allItems(ItineraryView view) => [
    for (final day in view.days) ...day.items,
    ...view.outOfRange,
  ];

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
    final initial = _expiresAt ?? today;
    final first = initial.isBefore(DateTime.utc(2000))
        ? initial
        : DateTime.utc(2000);
    final last = initial.isAfter(DateTime.utc(2100))
        ? initial
        : DateTime.utc(2100);
    final picked = await showDatePicker(
      context: context,
      calendarDelegate: const AppCalendarDelegate(),
      initialDate: _local(initial),
      firstDate: _local(first),
      lastDate: _local(last),
    );
    if (picked != null) setState(() => _expiresAt = calendarDateUtc(picked));
  }

  Future<void> _save() async {
    // Prima il titolo: se manca non si copia nemmeno il file.
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final repo = ref.read(documentRepositoryProvider);
    try {
      if (_isEdit) {
        await repo.updateDocument(
          widget.documentId!,
          title: _titleController.text,
          itemId: _itemId,
          expiresAt: _expiresAt,
        );
      } else {
        await repo.createDocument(
          tripId: widget.tripId,
          sourcePath: widget.sourcePath!,
          title: _titleController.text,
          itemId: _itemId,
          expiresAt: _expiresAt,
        );
      }
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      _failed(e);
    }
  }

  /// Qualcosa non è andato: riattivo i pulsanti e lo dico con un
  /// messaggio chiaro per i casi che l'utente può risolvere.
  void _failed(Object error) {
    if (!mounted) return;
    setState(() => _saving = false);
    final l10n = AppLocalizations.of(context);
    final message = switch (error) {
      UnsupportedDocumentException() => l10n.documentUnsupported,
      DocumentTooLargeException() => l10n.documentTooLarge,
      _ => null,
    };
    if (message == null) {
      showSaveError(context, error);
    } else {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _replaceFile() async {
    final picked = await showAddDocumentSheet(context);
    if (picked == null || !mounted) return;
    setState(() => _saving = true);
    try {
      await ref
          .read(documentRepositoryProvider)
          .replaceFile(widget.documentId!, picked.path);
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).documentFileReplaced),
        ),
      );
    } catch (e) {
      _failed(e);
    }
  }

  Future<void> _delete() async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(l10n.documentDeleteConfirm),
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
    if (confirmed != true || !mounted) return;

    setState(() => _saving = true);
    try {
      await ref
          .read(documentRepositoryProvider)
          .deleteDocument(widget.documentId!);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      _failed(e);
    }
  }

  /// Le righe del menu: le voci raggruppate per giorno, ognuno con la sua
  /// intestazione; in fondo quelle con una data fuori dal viaggio.
  List<_ItemChoice> _itemChoices(ItineraryView view, String locale) {
    final l10n = AppLocalizations.of(context);
    final dayFormat = DateFormat.MMMEd(locale);
    String label(ItineraryItem item) => item.startMinutes == null
        ? item.title
        : '${formatMinutes(item.startMinutes!)} ${item.title}';

    final choices = <_ItemChoice>[];
    for (final day in view.days) {
      if (day.items.isEmpty) continue;
      choices.add(
        _ItemChoice.header(
          l10n.documentDayHeader(day.dayNumber, dayFormat.format(day.date)),
        ),
      );
      for (final item in day.items) {
        choices.add(
          _ItemChoice.item(
            item,
            label(item),
            l10n.documentItemDay(day.dayNumber, item.title),
          ),
        );
      }
    }
    DateTime? lastDate;
    for (final item in view.outOfRange) {
      final date = calendarDateUtc(item.date);
      final dateText = dayFormat.format(date);
      if (date != lastDate) {
        choices.add(_ItemChoice.header(dateText));
        lastDate = date;
      }
      choices.add(
        _ItemChoice.item(
          item,
          label(item),
          l10n.documentItemOtherDay(dateText, item.title),
        ),
      );
    }
    return choices;
  }

  Widget _itemField(AppLocalizations l10n, ItineraryView view) {
    final theme = Theme.of(context);
    final choices = _itemChoices(
      view,
      Localizations.localeOf(context).toString(),
    );
    // Le intestazioni hanno un valore proprio (mai selezionabile): nel
    // menu ogni riga deve avere un valore diverso.
    String headerValue(int index) => '\u0000header-$index';

    final entries = <(String?, Widget, String)>[
      (null, Text(l10n.documentItemNone), l10n.documentItemNone),
      for (final (index, choice) in choices.indexed)
        choice.item == null
            ? (
                headerValue(index),
                Text(
                  choice.label,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: theme.colorScheme.primary,
                  ),
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                ),
                '',
              )
            : (
                choice.item!.id,
                Padding(
                  padding: const EdgeInsetsDirectional.only(start: 16),
                  child: Text(
                    choice.label,
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                  ),
                ),
                choice.selectedLabel,
              ),
    ];

    return DropdownButtonFormField<String?>(
      isExpanded: true,
      initialValue: _itemId,
      decoration: InputDecoration(labelText: l10n.documentItem),
      items: [
        for (final (value, child, _) in entries)
          DropdownMenuItem<String?>(
            value: value,
            enabled: value == null || !value.startsWith('\u0000'),
            child: child,
          ),
      ],
      // Nel campo chiuso: "Giorno 2 · Treno" invece di "08:00 Treno".
      selectedItemBuilder: (context) => [
        for (final (_, _, selected) in entries)
          Text(selected, overflow: TextOverflow.ellipsis, maxLines: 1),
      ],
      onChanged: _saving ? null : (id) => setState(() => _itemId = id),
    );
  }

  Widget _expiryField(AppLocalizations l10n) {
    final expiresAt = _expiresAt;
    final localizations = MaterialLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: _pickDate,
          borderRadius: BorderRadius.circular(4),
          child: InputDecorator(
            decoration: InputDecoration(
              labelText: l10n.documentExpiresAt,
              suffixIcon: const Icon(Icons.event),
            ),
            child: Text(
              expiresAt == null
                  ? l10n.documentExpiresNone
                  : localizations.formatFullDate(_local(expiresAt)),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ChoiceChip(
              label: Text(l10n.documentExpiresPick),
              selected: expiresAt != null,
              onSelected: (_) => _pickDate(),
            ),
            ChoiceChip(
              label: Text(l10n.documentExpiresNone),
              selected: expiresAt == null,
              onSelected: (_) => setState(() => _expiresAt = null),
            ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final view = _view;
    final documentMissing =
        _isEdit &&
        view == null &&
        ref.watch(documentProvider(widget.documentId!)) is AsyncData &&
        ref.watch(documentProvider(widget.documentId!)).value == null;
    final noSource = !_isEdit && widget.sourcePath == null;
    final canSave = !_saving && view != null && !noSource;

    return Scaffold(
      appBar: AppBar(
        leading: const CloseButton(),
        title: Text(_isEdit ? l10n.documentEdit : l10n.documentNew),
        actions: [
          TextButton(
            onPressed: canSave ? _save : null,
            child: Text(l10n.formSave),
          ),
        ],
      ),
      body: documentMissing
          ? Center(child: Text(l10n.documentNotFound))
          : noSource
          ? Center(child: Text(l10n.documentNoFile))
          : view == null
          ? const Center(child: CircularProgressIndicator())
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  TextFormField(
                    controller: _titleController,
                    decoration: InputDecoration(labelText: l10n.documentTitle),
                    textCapitalization: TextCapitalization.sentences,
                    maxLength: 200,
                    validator: textValidator(context, max: 200),
                  ),
                  const SizedBox(height: 8),
                  _itemField(l10n, view),
                  const SizedBox(height: 24),
                  _expiryField(l10n),
                  const SizedBox(height: 32),
                  FilledButton.icon(
                    onPressed: canSave ? _save : null,
                    icon: const Icon(Icons.check),
                    label: Text(l10n.formSave),
                  ),
                  if (_isEdit) ...[
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: _saving ? null : _replaceFile,
                      icon: const Icon(Icons.swap_horiz),
                      label: Text(l10n.documentReplaceFile),
                    ),
                    const SizedBox(height: 12),
                    // Azione distruttiva: testo rosso (colore "error").
                    TextButton.icon(
                      onPressed: _saving ? null : _delete,
                      style: TextButton.styleFrom(
                        foregroundColor: Theme.of(context).colorScheme.error,
                      ),
                      icon: const Icon(Icons.delete_outline),
                      label: Text(l10n.documentDelete),
                    ),
                  ],
                ],
              ),
            ),
    );
  }
}
