import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/core/utils/dates.dart';
import 'package:tplanner/core/widgets/round_back_button.dart';
import 'package:tplanner/core/widgets/text_validation.dart';
import 'package:tplanner/features/checklist/data/checklist_providers.dart';
import 'package:tplanner/features/checklist/data/checklist_view.dart';
import 'package:tplanner/features/checklist/ui/checklist_category_label.dart';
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
///   "Immagine"; [initialItemId] è la voce dell'itinerario da collegare
///   subito, se c'è; [initialChecklistItemId] la voce della checklist
///   già scelta nel menu (da "Allega" nella checklist);
/// - [documentId] presente: modifica, con "Sostituisci file" ed "Elimina".
class DocumentFormScreen extends ConsumerStatefulWidget {
  const DocumentFormScreen({
    super.key,
    required this.tripId,
    this.documentId,
    this.sourcePath,
    this.sourceIsPhoto = false,
    this.initialItemId,
    this.initialChecklistItemId,
  });

  final String tripId;
  final String? documentId;
  final String? sourcePath;
  final bool sourceIsPhoto;
  final String? initialItemId;
  final String? initialChecklistItemId;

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

  /// La voce della checklist scelta nel menu (null = "Nessuna").
  String? _checklistItemId;

  /// true se l'utente ha toccato il menu della checklist: solo allora, in
  /// modifica, il Salva cambia il collegamento. Così una voce collegata e
  /// poi cancellata (il menu mostra "Nessuna") resta nel database, e
  /// l'Annulla della checklist continua a funzionare.
  bool _checklistTouched = false;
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
    ref.listenManual(
      checklistViewProvider(widget.tripId),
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
    final checklist = ref.read(checklistViewProvider(widget.tripId)).value;
    if (checklist == null) return;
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
      // Anche per la checklist: una voce cancellata vale come "Nessuna"
      // (ma, se non si tocca il menu, il database resta com'è).
      final wantedChecklist =
          doc?.checklistItemId ??
          (_isEdit ? null : widget.initialChecklistItemId);
      _checklistItemId = _checklistIds(checklist).contains(wantedChecklist)
          ? wantedChecklist
          : null;
      if (doc != null) {
        _titleController.text = doc.title;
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

  static Set<String> _checklistIds(ChecklistView view) => {
    for (final section in view.sections) ...[
      for (final item in section.active) item.id,
      for (final item in section.completed) item.id,
    ],
  };

  /// La voce della checklist da salvare: quella scelta, se esiste ancora
  /// (potrebbe essere stata cancellata mentre il modulo era aperto).
  /// La voce dell'itinerario scelta, se c'è ancora in [view].
  String? _liveItemId(ItineraryView view) =>
      _allItems(view).any((i) => i.id == _itemId) ? _itemId : null;

  String? _liveChecklistItemId() {
    final view = ref.read(checklistViewProvider(widget.tripId)).value;
    if (view == null) return null;
    return _checklistIds(view).contains(_checklistItemId)
        ? _checklistItemId
        : null;
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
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
          itemId: _liveItemId(
            ref.read(itineraryViewProvider(widget.tripId)).value ?? _view!,
          ),
        );
        if (_checklistTouched) {
          await repo.linkToChecklistItem(
            widget.documentId!,
            _liveChecklistItemId(),
          );
        }
      } else {
        await repo.createDocument(
          tripId: widget.tripId,
          sourcePath: widget.sourcePath!,
          title: _titleController.text,
          itemId: _liveItemId(
            ref.read(itineraryViewProvider(widget.tripId)).value ?? _view!,
          ),
          checklistItemId: _liveChecklistItemId(),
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

  Widget _itemField(AppLocalizations l10n, ItineraryView openedView) {
    final theme = Theme.of(context);
    // Le voci di adesso: una voce cancellata a modulo aperto sparisce.
    final view =
        ref.watch(itineraryViewProvider(widget.tripId)).value ?? openedView;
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

    // Il valore mostrato è sempre una delle righe: una voce cancellata a
    // modulo aperto vale come "Nessuna". La chiave ricrea il campo quando
    // il valore cambia da fuori, così il menu non resta su una voce che
    // non c'è più.
    final selected = _liveItemId(view);

    return DropdownButtonFormField<String?>(
      key: ValueKey(('item', selected)),
      isExpanded: true,
      initialValue: selected,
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

  /// Il menu "Voce della checklist": "Nessuna" e le voci di ogni categoria,
  /// nell'ordine della pagina Checklist (prima le da fare, poi le fatte,
  /// che hanno il segno ✓). Le intestazioni delle categorie non si
  /// possono scegliere. Vale al Salva, come il menu dell'itinerario.
  Widget _checklistField(AppLocalizations l10n) {
    final theme = Theme.of(context);
    final view = ref.watch(checklistViewProvider(widget.tripId)).value;
    final sections = [
      for (final section in view?.sections ?? const <ChecklistSection>[])
        if (section.totalCount > 0) section,
    ];
    String headerValue(int index) => '\u0000category-$index';

    // (valore, riga nel menu aperto, testo nel campo chiuso)
    final entries = <(String?, Widget, String)>[
      (null, Text(l10n.documentItemNone), l10n.documentItemNone),
      for (final (index, section) in sections.indexed) ...[
        (
          headerValue(index),
          Text(
            checklistCategoryLabel(l10n, section.category),
            style: theme.textTheme.titleSmall?.copyWith(
              color: theme.colorScheme.primary,
            ),
            overflow: TextOverflow.ellipsis,
            maxLines: 1,
          ),
          '',
        ),
        for (final item in [...section.active, ...section.completed])
          (
            item.id,
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 16),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      item.title,
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                    ),
                  ),
                  if (item.done) ...[
                    const SizedBox(width: 8),
                    Icon(
                      Icons.done,
                      size: 18,
                      color: theme.colorScheme.primary,
                    ),
                  ],
                ],
              ),
            ),
            item.title,
          ),
      ],
    ];
    // Una voce cancellata mentre il modulo è aperto vale come "Nessuna".
    final selected = entries.any((e) => e.$1 == _checklistItemId)
        ? _checklistItemId
        : null;

    return DropdownButtonFormField<String?>(
      // Come nel menu dell'itinerario: campo ricreato se il valore cambia.
      key: ValueKey(('checklist', selected)),
      isExpanded: true,
      initialValue: selected,
      decoration: InputDecoration(labelText: l10n.documentChecklistItem),
      items: [
        for (final (value, child, _) in entries)
          DropdownMenuItem<String?>(
            value: value,
            enabled: value == null || !value.startsWith('\u0000'),
            child: child,
          ),
      ],
      selectedItemBuilder: (context) => [
        for (final (_, _, selected) in entries)
          Text(selected, overflow: TextOverflow.ellipsis, maxLines: 1),
      ],
      onChanged: _saving
          ? null
          : (id) => setState(() {
              _checklistItemId = id;
              _checklistTouched = true;
            }),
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
        // Una X tonda: si chiude senza salvare.
        leading: const RoundBackButton.close(),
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
                  const SizedBox(height: 8),
                  _checklistField(l10n),
                  const SizedBox(height: 32),
                  // "Salva" pieno a tutta larghezza, alto 48.
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                    ),
                    onPressed: canSave ? _save : null,
                    icon: const Icon(Icons.check),
                    label: Text(l10n.formSave),
                  ),
                  if (_isEdit) ...[
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                      ),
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
