// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Italian (`it`).
class AppLocalizationsIt extends AppLocalizations {
  AppLocalizationsIt([String locale = 'it']) : super(locale);

  @override
  String get appTitle => 'TPlanner';

  @override
  String get tripsTitle => 'I miei viaggi';

  @override
  String get tripsEmpty =>
      'Nessun viaggio, per ora.\nCreane uno con il pulsante qui sotto.';

  @override
  String get tripsNew => 'Nuovo viaggio';

  @override
  String tripsLoadError(String error) {
    return 'Impossibile caricare i viaggi: $error';
  }

  @override
  String tripDates(String start, String end) {
    return '$start – $end';
  }

  @override
  String get tripNotFound => 'Viaggio non trovato';

  @override
  String get tripsUpcoming => 'In arrivo';

  @override
  String get tripsPast => 'Passati';

  @override
  String tripStatusOngoing(int day) {
    return 'In corso · giorno $day';
  }

  @override
  String get tripStatusTomorrow => 'Domani';

  @override
  String tripStatusInDays(int count) {
    return 'Fra $count giorni';
  }

  @override
  String tripLengthDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count giorni',
      one: '1 giorno',
    );
    return '$_temp0';
  }

  @override
  String nightsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count notti',
      one: '1 notte',
      zero: 'in giornata',
    );
    return '$_temp0';
  }

  @override
  String get tripFormTitle => 'Nuovo viaggio';

  @override
  String get tripFormName => 'Nome del viaggio';

  @override
  String get tripFormNameHint => 'es. Giappone 2027';

  @override
  String get tripFormDestination => 'Destinazione';

  @override
  String get tripFormDestinationHint => 'es. Tokyo, Kyoto, Osaka';

  @override
  String get tripFormDates => 'Date';

  @override
  String get tripFormDatesPick => 'Scegli le date';

  @override
  String get tripFormTimeZone => 'Fuso orario del viaggio';

  @override
  String get tripFormCurrency => 'Valuta di riferimento';

  @override
  String get tripFormSave => 'Salva';

  @override
  String get tripFormRequired => 'Campo obbligatorio';

  @override
  String get tripFormDatesRequired => 'Scegli le date del viaggio';

  @override
  String tripFormSaveError(String error) {
    return 'Salvataggio non riuscito: $error';
  }

  @override
  String get tabToday => 'Oggi';

  @override
  String get tabItinerary => 'Itinerario';

  @override
  String get tabChecklist => 'Checklist';

  @override
  String get tabExpenses => 'Spese';

  @override
  String get tabMore => 'Altro';

  @override
  String get moreDocuments => 'Documenti';

  @override
  String get moreProposals => 'Proposte';

  @override
  String get moreTripSettings => 'Impostazioni del viaggio';

  @override
  String get comingSoon => 'In arrivo nei prossimi passi';

  @override
  String get itineraryOpenTicket => 'Apri il biglietto';

  @override
  String get itineraryStops => 'Tappe';

  @override
  String get itineraryNewItem => 'Nuova voce';

  @override
  String get itineraryNoStop => 'Senza tappa';

  @override
  String get itineraryUntimed => 'Da fare in giornata';

  @override
  String get itineraryDayEmpty => 'Nessun programma';

  @override
  String get itineraryToday => 'Oggi';

  @override
  String get itineraryGoToToday => 'Vai a oggi';

  @override
  String get itineraryGoToDay => 'Vai al giorno';

  @override
  String get itineraryMap => 'Mappa del viaggio';

  @override
  String get tripMapTitle => 'Mappa del viaggio';

  @override
  String get tripMapCenter => 'Centra sulle tappe';

  @override
  String get tripMapDays => 'Giorni';

  @override
  String get tripMapEmpty =>
      'Aggiungi la posizione alle tappe per vederle sulla mappa';

  @override
  String tripMapMissing(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tappe senza posizione',
      one: '1 tappa senza posizione',
    );
    return '$_temp0';
  }

  @override
  String get tripMapLoadError => 'Impossibile caricare le tappe';

  @override
  String itineraryDayTitle(int number) {
    return 'Giorno $number';
  }

  @override
  String itineraryDayOf(int number, int total) {
    return 'Giorno $number di $total';
  }

  @override
  String itineraryItemsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count voci',
      one: '1 voce',
    );
    return '$_temp0';
  }

  @override
  String itineraryMoreItems(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '+$count altre',
      one: '+1 altra',
    );
    return '$_temp0';
  }

  @override
  String get itineraryPrevDay => 'Giorno precedente';

  @override
  String get itineraryNextDay => 'Giorno successivo';

  @override
  String get itineraryDayEmptyHint =>
      'Aggiungi la prima voce di questo giorno con il pulsante qui sotto.';

  @override
  String get itineraryOutOfRange => 'Fuori dalle date del viaggio';

  @override
  String get formSave => 'Salva';

  @override
  String get formDelete => 'Elimina';

  @override
  String get formCancel => 'Annulla';

  @override
  String get formTextTooLong => 'Testo troppo lungo';

  @override
  String get itemFormNewTitle => 'Nuova voce';

  @override
  String get itemFormEditTitle => 'Modifica voce';

  @override
  String get itemFormTitle => 'Titolo';

  @override
  String get itemFormKind => 'Tipo';

  @override
  String get itemKindActivity => 'Attività';

  @override
  String get itemKindTransport => 'Trasporto';

  @override
  String get itemKindStay => 'Pernottamento';

  @override
  String get itemFormDate => 'Giorno';

  @override
  String get itemFormTime => 'Orario';

  @override
  String get itemFormNoTime => 'Nessun orario (da fare in giornata)';

  @override
  String get itemFormRemoveTime => 'Togli l\'orario';

  @override
  String get itemFormPlace => 'Luogo o indirizzo';

  @override
  String get itemFormNotes => 'Note';

  @override
  String get itemDeleteConfirm => 'Eliminare questa voce?';

  @override
  String get stopsTitle => 'Tappe';

  @override
  String get stopsEmpty =>
      'Nessuna tappa.\nAggiungi le città o le zone del viaggio.';

  @override
  String get stopsNew => 'Nuova tappa';

  @override
  String get stopsCoverageTitle => 'Copertura del viaggio';

  @override
  String get stopsCoverageAll => 'Tutti i giorni hanno una tappa.';

  @override
  String stopsCoverageMissing(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count giorni senza tappa.',
      one: '1 giorno senza tappa.',
    );
    return '$_temp0';
  }

  @override
  String get stopsCoverageNote =>
      'Nei giorni di trasferimento conta la tappa d\'arrivo.';

  @override
  String get stopFormNewTitle => 'Nuova tappa';

  @override
  String get stopFormEditTitle => 'Modifica tappa';

  @override
  String get stopFormName => 'Nome della tappa';

  @override
  String get stopFormNameHint => 'es. Firenze';

  @override
  String get stopFormDates => 'Arrivo e partenza';

  @override
  String get stopFormDatesPick => 'Scegli le date';

  @override
  String get stopFormDatesRequired => 'Scegli le date della tappa';

  @override
  String get stopFormNotes => 'Note';

  @override
  String stopFormOverlap(String name) {
    return 'Le date si sovrappongono alla tappa «$name»';
  }

  @override
  String get stopDeleteConfirm =>
      'Eliminare questa tappa? Le voci dell\'itinerario restano.';

  @override
  String get mapPickerTitle => 'Scegli sulla mappa';

  @override
  String get mapPickerHint => 'Tocca la mappa per mettere il segnaposto';

  @override
  String get mapPickerConfirm => 'Usa questo punto';

  @override
  String get mapUnavailableOffline => 'Mappa non disponibile offline';

  @override
  String get stopLocationMissing => 'Posizione da aggiungere';

  @override
  String get stopLocationPickOnMap => 'Scegli sulla mappa';

  @override
  String get stopLocationRemove => 'Rimuovi posizione';

  @override
  String get placeSearchUnavailable =>
      'Ricerca non disponibile: puoi salvare la tappa e aggiungere la posizione più tardi';

  @override
  String get placeSearchNoResults => 'Nessun luogo trovato';

  @override
  String placeSearchExplicit(String text) {
    return 'Cerca «$text»';
  }

  @override
  String get checklistDefaultBooking => 'Da prenotare';

  @override
  String get checklistDefaultDocuments => 'Documenti';

  @override
  String get checklistDefaultClothes => 'Vestiti';

  @override
  String get checklistDefaultToiletries => 'Igiene';

  @override
  String get checklistDefaultElectronics => 'Elettronica';

  @override
  String get checklistDefaultMisc => 'Varie';

  @override
  String get checklistItemNew => 'Nuova voce';

  @override
  String get checklistItemEdit => 'Modifica voce';

  @override
  String get checklistItemNotFound => 'Questa voce non esiste più';

  @override
  String get checklistItemTitle => 'Cosa';

  @override
  String get checklistItemCategory => 'Categoria';

  @override
  String get checklistItemDueDate => 'Scadenza';

  @override
  String get checklistItemNoDueDate => 'Nessuna scadenza';

  @override
  String get checklistItemDelete => 'Elimina';

  @override
  String get checklistDueToday => 'Oggi';

  @override
  String get checklistDueTomorrow => 'Domani';

  @override
  String get checklistDueNextWeek => 'Tra una settimana';

  @override
  String get checklistDuePick => 'Scegli…';

  @override
  String get checklistDueNone => 'Nessuna';

  @override
  String checklistProgress(int done, int total) {
    return '$done/$total';
  }

  @override
  String get checklistNewCategory => 'Nuova categoria';

  @override
  String get checklistReorderCategories => 'Ordina categorie';

  @override
  String get checklistAddItemHere => 'Aggiungi voce qui';

  @override
  String get checklistQuickAdd => 'Aggiungi voce';

  @override
  String get checklistQuickAddHint => 'Nuova voce, poi Invio';

  @override
  String get checklistRenameCategory => 'Rinomina';

  @override
  String get checklistDeleteCategory => 'Cancella';

  @override
  String get checklistCategoryName => 'Nome della categoria';

  @override
  String get checklistCategoryEmpty => 'Nessuna voce';

  @override
  String get checklistNoCategories =>
      'Nessuna categoria. Creane una per iniziare.';

  @override
  String checklistDeleteCategoryConfirm(int count, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Cancellare «$name» e le sue $count voci?',
      one: 'Cancellare «$name» e la sua voce?',
    );
    return '$_temp0';
  }

  @override
  String checklistDueDate(String date) {
    return 'entro $date';
  }

  @override
  String checklistCompletedGroup(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Completate ($count)',
      one: 'Completata (1)',
    );
    return '$_temp0';
  }

  @override
  String checklistItemCompletedSnack(String title) {
    return '«$title» completata';
  }

  @override
  String checklistItemDeletedSnack(String title) {
    return '«$title» eliminata';
  }

  @override
  String get checklistCollapse => 'Chiudi la categoria';

  @override
  String get checklistExpand => 'Apri la categoria';

  @override
  String get checklistSortByDue => 'Ordina per scadenza';

  @override
  String get checklistSortManual => 'Ordine manuale';

  @override
  String get checklistSortModeDue => 'per scadenza';

  @override
  String get checklistSortModeManual => 'manuale';

  @override
  String get documentsEmpty =>
      'Nessun documento. Aggiungi biglietti, prenotazioni e altri documenti: restano nel telefono e si aprono anche senza internet.';

  @override
  String get documentsAdd => 'Aggiungi documento';

  @override
  String get documentSourceFile => 'Da File';

  @override
  String get documentSourcePhoto => 'Da Foto';

  @override
  String get documentNew => 'Nuovo documento';

  @override
  String get documentEdit => 'Modifica documento';

  @override
  String get documentTitle => 'Titolo';

  @override
  String get documentPhotoTitle => 'Immagine';

  @override
  String get documentItem => 'Voce collegata';

  @override
  String get documentItemNone => 'Nessuna';

  @override
  String get documentChecklistItem => 'Voce della checklist';

  @override
  String documentItemDay(int number, String title) {
    return 'Giorno $number · $title';
  }

  @override
  String documentItemOtherDay(String date, String title) {
    return '$date · $title';
  }

  @override
  String documentDayHeader(int number, String date) {
    return 'Giorno $number · $date';
  }

  @override
  String get documentReplaceFile => 'Sostituisci file';

  @override
  String get documentFileReplaced => 'File sostituito';

  @override
  String get documentDelete => 'Elimina';

  @override
  String get documentDeleteConfirm =>
      'Eliminare questo documento? Il file viene tolto dal telefono.';

  @override
  String get documentNotFound => 'Questo documento non esiste più';

  @override
  String get documentNoFile => 'Nessun file scelto';

  @override
  String get documentUnsupported =>
      'Formato non accettato: scegli un PDF o un\'immagine (PNG, JPG, HEIC, WebP).';

  @override
  String get documentTooLarge => 'Il file è troppo grande: il massimo è 50 MB.';

  @override
  String get documentShowQr => 'Mostra QR';

  @override
  String get documentEditAction => 'Modifica';

  @override
  String get documentFileMissing => 'Impossibile aprire il file';

  @override
  String get documentKindPdf => 'PDF';

  @override
  String get documentKindImage => 'Immagine';

  @override
  String get documentSourceTrip => 'Già nel viaggio';

  @override
  String get itemDocuments => 'Documenti';

  @override
  String get itemDocumentsAttach => 'Allega documento';

  @override
  String get itemDocumentsUnlink => 'Scollega';

  @override
  String get itemDocumentsChoose => 'Quale documento?';

  @override
  String get itemDocumentsPickFromTrip => 'Documenti del viaggio';

  @override
  String get itemDocumentsNoneInTrip =>
      'Nessun altro documento nel viaggio. Aggiungilo da File o da Foto.';

  @override
  String get checklistAttach => 'Allega';

  @override
  String get checklistOpenDocuments => 'Documenti allegati';

  @override
  String documentChecklistPlace(String title) {
    return 'Checklist · $title';
  }

  @override
  String get radarTitle => 'Radar pioggia';

  @override
  String radarTitleAt(String time) {
    return 'Radar pioggia · $time';
  }

  @override
  String get radarAddPosition => 'Aggiungi la posizione della tappa';

  @override
  String get radarUnavailable => 'Radar non disponibile';

  @override
  String get radarUnavailableOffline => 'Radar non disponibile offline';

  @override
  String get radarPlay => 'Riproduci';

  @override
  String get radarPause => 'Pausa';

  @override
  String get radarPastLabel => '−2 h';

  @override
  String get radarNowLabel => 'adesso';

  @override
  String get radarOpenWindy => 'Apri in Windy';

  @override
  String get radarMapCredits => '© OpenFreeMap © OpenStreetMap';

  @override
  String todayHeaderLine(String date, String status) {
    return '$date · $status';
  }

  @override
  String todayDaysLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Mancano $count giorni',
      one: 'Manca 1 giorno',
    );
    return '$_temp0';
  }

  @override
  String get todayTripOver => 'Viaggio concluso';

  @override
  String todayNowLabel(String time) {
    return 'ADESSO · $time';
  }

  @override
  String todayNextLabel(String time) {
    return 'PROSSIMO · $time';
  }

  @override
  String get todayDirections => 'Indicazioni';

  @override
  String get todayLater => 'Dopo';

  @override
  String get todayInTheDay => 'In giornata';

  @override
  String get todayTicket => 'Biglietto';

  @override
  String get todayNothingPlanned => 'Niente in programma oggi';

  @override
  String get todayAddItem => 'Aggiungi una voce';

  @override
  String get todayTodos => 'Da fare oggi';

  @override
  String get todayEmpty => 'Niente per oggi';

  @override
  String get todayEmptyHint =>
      'Qui compaiono le voci dell\'itinerario e della checklist di oggi.';
}
