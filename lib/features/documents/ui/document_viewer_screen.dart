import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import 'package:tplanner/core/database/app_database.dart';
import 'package:tplanner/core/widgets/round_back_button.dart';
import 'package:tplanner/core/widgets/text_validation.dart';
import 'package:tplanner/features/documents/data/document_file_store.dart';
import 'package:tplanner/features/documents/data/document_providers.dart';
import 'package:tplanner/features/documents/data/documents_table.dart';
import 'package:tplanner/features/documents/data/screen_brightness_controller.dart';
import 'package:tplanner/features/documents/ui/add_document_sheet.dart';
import 'package:tplanner/l10n/app_localizations.dart';

/// Costruisce la vista di un PDF; [onError] va chiamata se il file non si
/// apre (la pagina passa a "File non trovato").
typedef DocumentPdfViewBuilder = Widget Function(
  File file,
  VoidCallback onError,
);

/// La vista dei PDF. Sta in un provider perché nei test PDFium (la
/// libreria nativa che disegna i PDF) non c'è: lì la si sostituisce con un
/// widget semplice.
final documentPdfViewProvider = Provider<DocumentPdfViewBuilder>(
  (ref) =>
      (file, onError) => DocumentPdfView(file: file, onError: onError),
);

/// Un PDF con `pdfrx`: pagine una sotto l'altra, zoom con due dita.
class DocumentPdfView extends StatelessWidget {
  const DocumentPdfView({super.key, required this.file, required this.onError});

  final File file;
  final VoidCallback onError;

  @override
  Widget build(BuildContext context) {
    return PdfViewer.file(
      file.path,
      params: PdfViewerParams(
        backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
        // PDF rovinato o protetto da password: lo segnalo alla pagina
        // (dopo il disegno: durante il build non si cambia lo stato).
        errorBannerBuilder: (context, error, stackTrace, documentRef) {
          WidgetsBinding.instance.addPostFrameCallback((_) => onError());
          return const SizedBox.shrink();
        },
      ),
    );
  }
}

/// Visualizzatore di un documento: immagine (con zoom) o PDF, a tutto
/// schermo, con "Mostra QR" (luminosità al massimo) e "Modifica".
///
/// La luminosità torna normale con un secondo tocco, uscendo dalla pagina,
/// quando l'app va in background e quando il documento viene cancellato;
/// al ritorno dall'app in background il QR resta spento.
class DocumentViewerScreen extends ConsumerStatefulWidget {
  const DocumentViewerScreen({
    super.key,
    required this.tripId,
    required this.documentId,
    this.documentsPath,
  });

  final String tripId;
  final String documentId;

  /// Indirizzo dei documenti da cui si è arrivati (per "Modifica"):
  /// Altro → Documenti se null, oppure quello dell'Itinerario, così la
  /// modifica si apre sopra la stessa scheda.
  final String? documentsPath;

  @override
  ConsumerState<DocumentViewerScreen> createState() =>
      _DocumentViewerScreenState();
}

class _DocumentViewerScreenState extends ConsumerState<DocumentViewerScreen> {
  /// Letto all'apertura: in dispose non si possono più leggere i provider.
  late final ScreenBrightnessController _brightness;
  late final AppLifecycleListener _lifecycle;

  bool _qrOn = false;

  /// Il documento è esistito almeno una volta in questa pagina.
  bool _seen = false;

  /// Il documento è sparito (cancellato) dopo essere esistito: la pagina
  /// non mostra più niente e si chiude appena è quella in primo piano.
  bool _gone = false;
  bool _closing = false;
  bool _busy = false;

  /// Il file mostrato. [_fileKey] cambia con il nome del file e con
  /// `updatedAt`, così dopo "Sostituisci file" il file si rilegge anche se
  /// il nome è lo stesso.
  String? _fileKey;
  File? _file;
  bool? _fileExists;
  bool _unreadable = false;

  @override
  void initState() {
    super.initState();
    _brightness = ref.read(screenBrightnessControllerProvider);
    // L'app non si vede più (background): QR spento. Al ritorno non si
    // riaccende niente. Guardo lo stato e non solo onHide: così basta
    // anche un passaggio diretto a "paused".
    _lifecycle = AppLifecycleListener(
      onStateChange: (state) {
        if (state == AppLifecycleState.hidden ||
            state == AppLifecycleState.paused ||
            state == AppLifecycleState.detached) {
          _qrOff();
        }
      },
    );
    ref.listenManual(
      documentProvider(widget.documentId),
      (_, next) => _onDocument(next),
      fireImmediately: true,
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    if (_qrOn) _brightness.reset();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // La pagina torna in primo piano (es. si chiude il modulo dopo
    // "Elimina"): se il documento non c'è più, chiudo anche questa.
    if (_gone) _closeIfCurrent();
  }

  void _onDocument(AsyncValue<Document?> next) {
    if (!next.hasValue) return;
    final doc = next.value;
    if (doc != null) {
      _seen = true;
      _resolveFile(doc);
    } else if (_seen && !_gone) {
      _gone = true;
      _qrOff();
      if (mounted) setState(() {});
      _closeIfCurrent();
    }
  }

  /// Chiude la pagina, ma solo se è quella in primo piano: se sopra c'è il
  /// modulo, aspetto che si chiuda (vedi didChangeDependencies).
  void _closeIfCurrent() {
    if (_closing || !mounted) return;
    if (!(ModalRoute.of(context)?.isCurrent ?? false)) return;
    _closing = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).pop();
    });
  }

  /// Trova il file del documento e controlla che sia sul disco.
  Future<void> _resolveFile(Document doc) async {
    final key = '${doc.fileName}|${doc.updatedAt.microsecondsSinceEpoch}';
    if (key == _fileKey) return;
    _fileKey = key;
    final file = await ref
        .read(documentFileStoreProvider)
        .fileFor(doc.fileName);
    final exists = await file.exists();
    // Nel frattempo il documento può essere cambiato di nuovo.
    if (!mounted || _fileKey != key) return;
    // L'immagine vecchia con lo stesso percorso non deve restare in cache.
    await FileImage(file).evict();
    if (!mounted || _fileKey != key) return;
    if (!exists) _qrOff();
    setState(() {
      _file = file;
      _fileExists = exists;
      _unreadable = false;
    });
  }

  /// Il file c'è ma non si apre: lo tratto come mancante.
  void _markUnreadable(String? key) {
    if (!mounted || key != _fileKey || _unreadable) return;
    _qrOff();
    setState(() => _unreadable = true);
  }

  void _toggleQr() {
    setState(() => _qrOn = !_qrOn);
    _qrOn ? _brightness.setMax() : _brightness.reset();
  }

  void _qrOff() {
    if (!_qrOn) return;
    _qrOn = false;
    _brightness.reset();
    if (mounted) setState(() {});
  }

  /// Errore di "Sostituisci file" o "Elimina": messaggio chiaro per i casi
  /// che l'utente può risolvere, come nel modulo.
  void _failed(Object error) {
    if (!mounted) return;
    setState(() => _busy = false);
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
    // I selettori di sistema coprono la pagina: QR spento prima.
    _qrOff();
    final picked = await showAddDocumentSheet(context);
    if (picked == null || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(documentRepositoryProvider)
          .replaceFile(widget.documentId, picked.path);
      if (!mounted) return;
      setState(() => _busy = false);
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
    setState(() => _busy = true);
    try {
      // La pagina si chiude da sola quando il documento sparisce.
      await ref
          .read(documentRepositoryProvider)
          .deleteDocument(widget.documentId);
    } catch (e) {
      _failed(e);
    }
  }

  Widget _missingFile(AppLocalizations l10n) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.broken_image_outlined,
              size: 64,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 16),
            Text(
              l10n.documentFileMissing,
              style: theme.textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _busy ? null : _replaceFile,
              icon: const Icon(Icons.swap_horiz),
              label: Text(l10n.documentReplaceFile),
            ),
            const SizedBox(height: 12),
            // Azione distruttiva: testo rosso (colore "error").
            TextButton.icon(
              onPressed: _busy ? null : _delete,
              style: TextButton.styleFrom(
                foregroundColor: theme.colorScheme.error,
              ),
              icon: const Icon(Icons.delete_outline),
              label: Text(l10n.documentDelete),
            ),
          ],
        ),
      ),
    );
  }

  Widget _content(Document doc) {
    final key = _fileKey;
    final file = _file!;
    if (doc.kind == DocumentKind.pdf) {
      return KeyedSubtree(
        key: ValueKey(key),
        child: ref.watch(documentPdfViewProvider)(
          file,
          () => _markUnreadable(key),
        ),
      );
    }
    return InteractiveViewer(
      key: ValueKey(key),
      minScale: 1,
      maxScale: 8,
      child: Center(
        child: Image.file(
          file,
          fit: BoxFit.contain,
          errorBuilder: (context, error, stackTrace) {
            WidgetsBinding.instance.addPostFrameCallback(
              (_) => _markUnreadable(key),
            );
            return const SizedBox.shrink();
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // Dipendenza dalla pagina: didChangeDependencies arriva quando torna
    // in primo piano.
    ModalRoute.of(context);
    final async = ref.watch(documentProvider(widget.documentId));
    final doc = _gone ? null : async.value;
    final fileShown =
        doc != null && _file != null && _fileExists == true && !_unreadable;

    final Widget body;
    if (_gone) {
      // Cancellato: la pagina si sta chiudendo, niente messaggi.
      body = const SizedBox.shrink();
    } else if (!async.hasValue) {
      body = const Center(child: CircularProgressIndicator());
    } else if (doc == null) {
      body = Center(child: Text(l10n.documentNotFound));
    } else if (_fileExists == null) {
      body = const Center(child: CircularProgressIndicator());
    } else if (!fileShown) {
      body = _missingFile(l10n);
    } else {
      body = _content(doc);
    }

    return Scaffold(
      appBar: AppBar(
        leading: const RoundBackButton(),
        title: doc == null ? null : Text(doc.title),
        actions: [
          if (fileShown)
            IconButton(
              tooltip: l10n.documentShowQr,
              isSelected: _qrOn,
              icon: const Icon(Icons.qr_code_2),
              selectedIcon: const Icon(Icons.brightness_high),
              onPressed: _toggleQr,
            ),
          if (doc != null)
            IconButton(
              tooltip: l10n.documentEditAction,
              icon: const Icon(Icons.edit_outlined),
              onPressed: () {
                // Il modulo si apre sopra: la luminosità torna normale.
                _qrOff();
                context.push(
                  '${widget.documentsPath ?? '/trips/${widget.tripId}/more/documents'}'
                  '/${doc.id}/edit',
                );
              },
            ),
        ],
      ),
      body: body,
    );
  }
}
