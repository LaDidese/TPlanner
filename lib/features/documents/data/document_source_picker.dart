import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import 'document_file_store.dart';

/// Sceglie il file di un documento: dall'app File o dalle Foto.
///
/// È un'interfaccia sottile (come un puntatore a funzione in C): l'app usa
/// i selettori di sistema, i test un finto che restituisce file
/// temporanei, così non si apre mai la finestra vera.
abstract class DocumentSourcePicker {
  /// Percorso del file scelto, o null se l'utente annulla.
  Future<String?> pickFile();

  /// Percorso della foto scelta, o null se l'utente annulla.
  Future<String?> pickPhoto();
}

/// I selettori veri del telefono.
class SystemDocumentSourcePicker implements DocumentSourcePicker {
  @override
  Future<String?> pickFile() async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: documentExtensions.toList(),
    );
    return file?.path;
  }

  @override
  Future<String?> pickPhoto() async {
    // Niente imageQuality né maxWidth: la foto resta com'è, senza
    // ricompressione, così i codici QR restano nitidi.
    final photo = await ImagePicker().pickImage(source: ImageSource.gallery);
    return photo?.path;
  }
}

/// Il selettore dei file; nei test si sostituisce con un finto.
final documentSourcePickerProvider = Provider<DocumentSourcePicker>(
  (ref) => SystemDocumentSourcePicker(),
);
