import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_it.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('it')];

  /// No description provided for @appTitle.
  ///
  /// In it, this message translates to:
  /// **'TPlanner'**
  String get appTitle;

  /// No description provided for @tripsTitle.
  ///
  /// In it, this message translates to:
  /// **'I miei viaggi'**
  String get tripsTitle;

  /// No description provided for @tripsEmpty.
  ///
  /// In it, this message translates to:
  /// **'Nessun viaggio, per ora.\nCreane uno con il pulsante qui sotto.'**
  String get tripsEmpty;

  /// No description provided for @tripsNew.
  ///
  /// In it, this message translates to:
  /// **'Nuovo viaggio'**
  String get tripsNew;

  /// No description provided for @tripsLoadError.
  ///
  /// In it, this message translates to:
  /// **'Impossibile caricare i viaggi: {error}'**
  String tripsLoadError(String error);

  /// Intervallo di date di un viaggio, es. 1 apr 2027 – 15 apr 2027
  ///
  /// In it, this message translates to:
  /// **'{start} – {end}'**
  String tripDates(String start, String end);

  /// No description provided for @tripNotFound.
  ///
  /// In it, this message translates to:
  /// **'Viaggio non trovato'**
  String get tripNotFound;

  /// No description provided for @tripsUpcoming.
  ///
  /// In it, this message translates to:
  /// **'In arrivo'**
  String get tripsUpcoming;

  /// No description provided for @tripsPast.
  ///
  /// In it, this message translates to:
  /// **'Passati'**
  String get tripsPast;

  /// No description provided for @tripStatusOngoing.
  ///
  /// In it, this message translates to:
  /// **'In corso · giorno {day}'**
  String tripStatusOngoing(int day);

  /// No description provided for @tripStatusTomorrow.
  ///
  /// In it, this message translates to:
  /// **'Domani'**
  String get tripStatusTomorrow;

  /// No description provided for @tripStatusInDays.
  ///
  /// In it, this message translates to:
  /// **'Fra {count} giorni'**
  String tripStatusInDays(int count);

  /// No description provided for @tripLengthDays.
  ///
  /// In it, this message translates to:
  /// **'{count, plural, =1{1 giorno} other{{count} giorni}}'**
  String tripLengthDays(int count);

  /// No description provided for @nightsCount.
  ///
  /// In it, this message translates to:
  /// **'{count, plural, =0{in giornata} =1{1 notte} other{{count} notti}}'**
  String nightsCount(int count);

  /// No description provided for @tripFormTitle.
  ///
  /// In it, this message translates to:
  /// **'Nuovo viaggio'**
  String get tripFormTitle;

  /// No description provided for @tripFormName.
  ///
  /// In it, this message translates to:
  /// **'Nome del viaggio'**
  String get tripFormName;

  /// No description provided for @tripFormNameHint.
  ///
  /// In it, this message translates to:
  /// **'es. Giappone 2027'**
  String get tripFormNameHint;

  /// No description provided for @tripFormDestination.
  ///
  /// In it, this message translates to:
  /// **'Destinazione'**
  String get tripFormDestination;

  /// No description provided for @tripFormDestinationHint.
  ///
  /// In it, this message translates to:
  /// **'es. Tokyo, Kyoto, Osaka'**
  String get tripFormDestinationHint;

  /// No description provided for @tripFormDates.
  ///
  /// In it, this message translates to:
  /// **'Date'**
  String get tripFormDates;

  /// No description provided for @tripFormDatesPick.
  ///
  /// In it, this message translates to:
  /// **'Scegli le date'**
  String get tripFormDatesPick;

  /// No description provided for @tripFormTimeZone.
  ///
  /// In it, this message translates to:
  /// **'Fuso orario del viaggio'**
  String get tripFormTimeZone;

  /// No description provided for @tripFormCurrency.
  ///
  /// In it, this message translates to:
  /// **'Valuta di riferimento'**
  String get tripFormCurrency;

  /// No description provided for @tripFormSave.
  ///
  /// In it, this message translates to:
  /// **'Salva'**
  String get tripFormSave;

  /// No description provided for @tripFormRequired.
  ///
  /// In it, this message translates to:
  /// **'Campo obbligatorio'**
  String get tripFormRequired;

  /// No description provided for @tripFormDatesRequired.
  ///
  /// In it, this message translates to:
  /// **'Scegli le date del viaggio'**
  String get tripFormDatesRequired;

  /// No description provided for @tripFormSaveError.
  ///
  /// In it, this message translates to:
  /// **'Salvataggio non riuscito: {error}'**
  String tripFormSaveError(String error);

  /// No description provided for @tabToday.
  ///
  /// In it, this message translates to:
  /// **'Oggi'**
  String get tabToday;

  /// No description provided for @tabItinerary.
  ///
  /// In it, this message translates to:
  /// **'Itinerario'**
  String get tabItinerary;

  /// No description provided for @tabChecklist.
  ///
  /// In it, this message translates to:
  /// **'Checklist'**
  String get tabChecklist;

  /// No description provided for @tabExpenses.
  ///
  /// In it, this message translates to:
  /// **'Spese'**
  String get tabExpenses;

  /// No description provided for @tabMore.
  ///
  /// In it, this message translates to:
  /// **'Altro'**
  String get tabMore;

  /// No description provided for @moreDocuments.
  ///
  /// In it, this message translates to:
  /// **'Documenti'**
  String get moreDocuments;

  /// No description provided for @moreProposals.
  ///
  /// In it, this message translates to:
  /// **'Proposte'**
  String get moreProposals;

  /// No description provided for @moreTripSettings.
  ///
  /// In it, this message translates to:
  /// **'Impostazioni del viaggio'**
  String get moreTripSettings;

  /// No description provided for @comingSoon.
  ///
  /// In it, this message translates to:
  /// **'In arrivo nei prossimi passi'**
  String get comingSoon;

  /// No description provided for @itineraryOpenTicket.
  ///
  /// In it, this message translates to:
  /// **'Apri il biglietto'**
  String get itineraryOpenTicket;

  /// No description provided for @itineraryStops.
  ///
  /// In it, this message translates to:
  /// **'Tappe'**
  String get itineraryStops;

  /// No description provided for @itineraryNewItem.
  ///
  /// In it, this message translates to:
  /// **'Nuova voce'**
  String get itineraryNewItem;

  /// No description provided for @itineraryNoStop.
  ///
  /// In it, this message translates to:
  /// **'Senza tappa'**
  String get itineraryNoStop;

  /// No description provided for @itineraryUntimed.
  ///
  /// In it, this message translates to:
  /// **'Da fare in giornata'**
  String get itineraryUntimed;

  /// No description provided for @itineraryDayEmpty.
  ///
  /// In it, this message translates to:
  /// **'Nessun programma'**
  String get itineraryDayEmpty;

  /// No description provided for @itineraryToday.
  ///
  /// In it, this message translates to:
  /// **'Oggi'**
  String get itineraryToday;

  /// No description provided for @itineraryGoToToday.
  ///
  /// In it, this message translates to:
  /// **'Vai a oggi'**
  String get itineraryGoToToday;

  /// No description provided for @itineraryGoToDay.
  ///
  /// In it, this message translates to:
  /// **'Vai al giorno'**
  String get itineraryGoToDay;

  /// No description provided for @itineraryMap.
  ///
  /// In it, this message translates to:
  /// **'Mappa del viaggio'**
  String get itineraryMap;

  /// No description provided for @tripMapTitle.
  ///
  /// In it, this message translates to:
  /// **'Mappa del viaggio'**
  String get tripMapTitle;

  /// No description provided for @tripMapCenter.
  ///
  /// In it, this message translates to:
  /// **'Centra sulle tappe'**
  String get tripMapCenter;

  /// No description provided for @tripMapDays.
  ///
  /// In it, this message translates to:
  /// **'Giorni'**
  String get tripMapDays;

  /// No description provided for @tripMapEmpty.
  ///
  /// In it, this message translates to:
  /// **'Aggiungi la posizione alle tappe per vederle sulla mappa'**
  String get tripMapEmpty;

  /// No description provided for @tripMapMissing.
  ///
  /// In it, this message translates to:
  /// **'{count, plural, =1{1 tappa senza posizione} other{{count} tappe senza posizione}}'**
  String tripMapMissing(int count);

  /// No description provided for @tripMapLoadError.
  ///
  /// In it, this message translates to:
  /// **'Impossibile caricare le tappe'**
  String get tripMapLoadError;

  /// No description provided for @itineraryDayTitle.
  ///
  /// In it, this message translates to:
  /// **'Giorno {number}'**
  String itineraryDayTitle(int number);

  /// No description provided for @itineraryDayOf.
  ///
  /// In it, this message translates to:
  /// **'Giorno {number} di {total}'**
  String itineraryDayOf(int number, int total);

  /// No description provided for @itineraryItemsCount.
  ///
  /// In it, this message translates to:
  /// **'{count, plural, =1{1 voce} other{{count} voci}}'**
  String itineraryItemsCount(int count);

  /// No description provided for @itineraryMoreItems.
  ///
  /// In it, this message translates to:
  /// **'{count, plural, =1{+1 altra} other{+{count} altre}}'**
  String itineraryMoreItems(int count);

  /// No description provided for @itineraryPrevDay.
  ///
  /// In it, this message translates to:
  /// **'Giorno precedente'**
  String get itineraryPrevDay;

  /// No description provided for @itineraryNextDay.
  ///
  /// In it, this message translates to:
  /// **'Giorno successivo'**
  String get itineraryNextDay;

  /// No description provided for @itineraryDayEmptyHint.
  ///
  /// In it, this message translates to:
  /// **'Aggiungi la prima voce di questo giorno con il pulsante qui sotto.'**
  String get itineraryDayEmptyHint;

  /// No description provided for @itineraryOutOfRange.
  ///
  /// In it, this message translates to:
  /// **'Fuori dalle date del viaggio'**
  String get itineraryOutOfRange;

  /// No description provided for @formSave.
  ///
  /// In it, this message translates to:
  /// **'Salva'**
  String get formSave;

  /// No description provided for @formDelete.
  ///
  /// In it, this message translates to:
  /// **'Elimina'**
  String get formDelete;

  /// No description provided for @formCancel.
  ///
  /// In it, this message translates to:
  /// **'Annulla'**
  String get formCancel;

  /// No description provided for @formTextTooLong.
  ///
  /// In it, this message translates to:
  /// **'Testo troppo lungo'**
  String get formTextTooLong;

  /// No description provided for @itemFormNewTitle.
  ///
  /// In it, this message translates to:
  /// **'Nuova voce'**
  String get itemFormNewTitle;

  /// No description provided for @itemFormEditTitle.
  ///
  /// In it, this message translates to:
  /// **'Modifica voce'**
  String get itemFormEditTitle;

  /// No description provided for @itemFormTitle.
  ///
  /// In it, this message translates to:
  /// **'Titolo'**
  String get itemFormTitle;

  /// No description provided for @itemFormKind.
  ///
  /// In it, this message translates to:
  /// **'Tipo'**
  String get itemFormKind;

  /// No description provided for @itemKindActivity.
  ///
  /// In it, this message translates to:
  /// **'Attività'**
  String get itemKindActivity;

  /// No description provided for @itemKindTransport.
  ///
  /// In it, this message translates to:
  /// **'Trasporto'**
  String get itemKindTransport;

  /// No description provided for @itemKindStay.
  ///
  /// In it, this message translates to:
  /// **'Pernottamento'**
  String get itemKindStay;

  /// No description provided for @itemFormDate.
  ///
  /// In it, this message translates to:
  /// **'Giorno'**
  String get itemFormDate;

  /// No description provided for @itemFormTime.
  ///
  /// In it, this message translates to:
  /// **'Orario'**
  String get itemFormTime;

  /// No description provided for @itemFormNoTime.
  ///
  /// In it, this message translates to:
  /// **'Nessun orario (da fare in giornata)'**
  String get itemFormNoTime;

  /// No description provided for @itemFormRemoveTime.
  ///
  /// In it, this message translates to:
  /// **'Togli l\'orario'**
  String get itemFormRemoveTime;

  /// No description provided for @itemFormPlace.
  ///
  /// In it, this message translates to:
  /// **'Luogo o indirizzo'**
  String get itemFormPlace;

  /// No description provided for @itemFormNotes.
  ///
  /// In it, this message translates to:
  /// **'Note'**
  String get itemFormNotes;

  /// No description provided for @itemDeleteConfirm.
  ///
  /// In it, this message translates to:
  /// **'Eliminare questa voce?'**
  String get itemDeleteConfirm;

  /// No description provided for @stopsTitle.
  ///
  /// In it, this message translates to:
  /// **'Tappe'**
  String get stopsTitle;

  /// No description provided for @stopsEmpty.
  ///
  /// In it, this message translates to:
  /// **'Nessuna tappa.\nAggiungi le città o le zone del viaggio.'**
  String get stopsEmpty;

  /// No description provided for @stopsNew.
  ///
  /// In it, this message translates to:
  /// **'Nuova tappa'**
  String get stopsNew;

  /// No description provided for @stopsCoverageTitle.
  ///
  /// In it, this message translates to:
  /// **'Copertura del viaggio'**
  String get stopsCoverageTitle;

  /// No description provided for @stopsCoverageAll.
  ///
  /// In it, this message translates to:
  /// **'Tutti i giorni hanno una tappa.'**
  String get stopsCoverageAll;

  /// No description provided for @stopsCoverageMissing.
  ///
  /// In it, this message translates to:
  /// **'{count, plural, =1{1 giorno senza tappa.} other{{count} giorni senza tappa.}}'**
  String stopsCoverageMissing(int count);

  /// No description provided for @stopsCoverageNote.
  ///
  /// In it, this message translates to:
  /// **'Nei giorni di trasferimento conta la tappa d\'arrivo.'**
  String get stopsCoverageNote;

  /// No description provided for @stopFormNewTitle.
  ///
  /// In it, this message translates to:
  /// **'Nuova tappa'**
  String get stopFormNewTitle;

  /// No description provided for @stopFormEditTitle.
  ///
  /// In it, this message translates to:
  /// **'Modifica tappa'**
  String get stopFormEditTitle;

  /// No description provided for @stopFormName.
  ///
  /// In it, this message translates to:
  /// **'Nome della tappa'**
  String get stopFormName;

  /// No description provided for @stopFormNameHint.
  ///
  /// In it, this message translates to:
  /// **'es. Firenze'**
  String get stopFormNameHint;

  /// No description provided for @stopFormDates.
  ///
  /// In it, this message translates to:
  /// **'Arrivo e partenza'**
  String get stopFormDates;

  /// No description provided for @stopFormDatesPick.
  ///
  /// In it, this message translates to:
  /// **'Scegli le date'**
  String get stopFormDatesPick;

  /// No description provided for @stopFormDatesRequired.
  ///
  /// In it, this message translates to:
  /// **'Scegli le date della tappa'**
  String get stopFormDatesRequired;

  /// No description provided for @stopFormNotes.
  ///
  /// In it, this message translates to:
  /// **'Note'**
  String get stopFormNotes;

  /// No description provided for @stopFormOverlap.
  ///
  /// In it, this message translates to:
  /// **'Le date si sovrappongono alla tappa «{name}»'**
  String stopFormOverlap(String name);

  /// No description provided for @stopDeleteConfirm.
  ///
  /// In it, this message translates to:
  /// **'Eliminare questa tappa? Le voci dell\'itinerario restano.'**
  String get stopDeleteConfirm;

  /// No description provided for @mapPickerTitle.
  ///
  /// In it, this message translates to:
  /// **'Scegli sulla mappa'**
  String get mapPickerTitle;

  /// No description provided for @mapPickerHint.
  ///
  /// In it, this message translates to:
  /// **'Tocca la mappa per mettere il segnaposto'**
  String get mapPickerHint;

  /// No description provided for @mapPickerConfirm.
  ///
  /// In it, this message translates to:
  /// **'Usa questo punto'**
  String get mapPickerConfirm;

  /// No description provided for @mapUnavailableOffline.
  ///
  /// In it, this message translates to:
  /// **'Mappa non disponibile offline'**
  String get mapUnavailableOffline;

  /// No description provided for @stopLocationMissing.
  ///
  /// In it, this message translates to:
  /// **'Posizione da aggiungere'**
  String get stopLocationMissing;

  /// No description provided for @stopLocationPickOnMap.
  ///
  /// In it, this message translates to:
  /// **'Scegli sulla mappa'**
  String get stopLocationPickOnMap;

  /// No description provided for @stopLocationRemove.
  ///
  /// In it, this message translates to:
  /// **'Rimuovi posizione'**
  String get stopLocationRemove;

  /// No description provided for @placeSearchUnavailable.
  ///
  /// In it, this message translates to:
  /// **'Ricerca non disponibile: puoi salvare la tappa e aggiungere la posizione più tardi'**
  String get placeSearchUnavailable;

  /// No description provided for @placeSearchNoResults.
  ///
  /// In it, this message translates to:
  /// **'Nessun luogo trovato'**
  String get placeSearchNoResults;

  /// No description provided for @placeSearchExplicit.
  ///
  /// In it, this message translates to:
  /// **'Cerca «{text}»'**
  String placeSearchExplicit(String text);

  /// No description provided for @checklistDefaultBooking.
  ///
  /// In it, this message translates to:
  /// **'Da prenotare'**
  String get checklistDefaultBooking;

  /// No description provided for @checklistDefaultDocuments.
  ///
  /// In it, this message translates to:
  /// **'Documenti'**
  String get checklistDefaultDocuments;

  /// No description provided for @checklistDefaultClothes.
  ///
  /// In it, this message translates to:
  /// **'Vestiti'**
  String get checklistDefaultClothes;

  /// No description provided for @checklistDefaultToiletries.
  ///
  /// In it, this message translates to:
  /// **'Igiene'**
  String get checklistDefaultToiletries;

  /// No description provided for @checklistDefaultElectronics.
  ///
  /// In it, this message translates to:
  /// **'Elettronica'**
  String get checklistDefaultElectronics;

  /// No description provided for @checklistDefaultMisc.
  ///
  /// In it, this message translates to:
  /// **'Varie'**
  String get checklistDefaultMisc;

  /// No description provided for @checklistItemNew.
  ///
  /// In it, this message translates to:
  /// **'Nuova voce'**
  String get checklistItemNew;

  /// No description provided for @checklistItemEdit.
  ///
  /// In it, this message translates to:
  /// **'Modifica voce'**
  String get checklistItemEdit;

  /// No description provided for @checklistItemNotFound.
  ///
  /// In it, this message translates to:
  /// **'Questa voce non esiste più'**
  String get checklistItemNotFound;

  /// No description provided for @checklistItemTitle.
  ///
  /// In it, this message translates to:
  /// **'Cosa'**
  String get checklistItemTitle;

  /// No description provided for @checklistItemCategory.
  ///
  /// In it, this message translates to:
  /// **'Categoria'**
  String get checklistItemCategory;

  /// No description provided for @checklistItemDueDate.
  ///
  /// In it, this message translates to:
  /// **'Scadenza'**
  String get checklistItemDueDate;

  /// No description provided for @checklistItemNoDueDate.
  ///
  /// In it, this message translates to:
  /// **'Nessuna scadenza'**
  String get checklistItemNoDueDate;

  /// No description provided for @checklistItemDelete.
  ///
  /// In it, this message translates to:
  /// **'Elimina'**
  String get checklistItemDelete;

  /// No description provided for @checklistDueToday.
  ///
  /// In it, this message translates to:
  /// **'Oggi'**
  String get checklistDueToday;

  /// No description provided for @checklistDueTomorrow.
  ///
  /// In it, this message translates to:
  /// **'Domani'**
  String get checklistDueTomorrow;

  /// No description provided for @checklistDueNextWeek.
  ///
  /// In it, this message translates to:
  /// **'Tra una settimana'**
  String get checklistDueNextWeek;

  /// No description provided for @checklistDuePick.
  ///
  /// In it, this message translates to:
  /// **'Scegli…'**
  String get checklistDuePick;

  /// No description provided for @checklistDueNone.
  ///
  /// In it, this message translates to:
  /// **'Nessuna'**
  String get checklistDueNone;

  /// No description provided for @checklistProgress.
  ///
  /// In it, this message translates to:
  /// **'{done}/{total}'**
  String checklistProgress(int done, int total);

  /// No description provided for @checklistNewCategory.
  ///
  /// In it, this message translates to:
  /// **'Nuova categoria'**
  String get checklistNewCategory;

  /// No description provided for @checklistReorderCategories.
  ///
  /// In it, this message translates to:
  /// **'Ordina categorie'**
  String get checklistReorderCategories;

  /// No description provided for @checklistAddItemHere.
  ///
  /// In it, this message translates to:
  /// **'Aggiungi voce qui'**
  String get checklistAddItemHere;

  /// No description provided for @checklistQuickAdd.
  ///
  /// In it, this message translates to:
  /// **'Aggiungi voce'**
  String get checklistQuickAdd;

  /// No description provided for @checklistQuickAddHint.
  ///
  /// In it, this message translates to:
  /// **'Nuova voce, poi Invio'**
  String get checklistQuickAddHint;

  /// No description provided for @checklistRenameCategory.
  ///
  /// In it, this message translates to:
  /// **'Rinomina'**
  String get checklistRenameCategory;

  /// No description provided for @checklistDeleteCategory.
  ///
  /// In it, this message translates to:
  /// **'Cancella'**
  String get checklistDeleteCategory;

  /// No description provided for @checklistCategoryName.
  ///
  /// In it, this message translates to:
  /// **'Nome della categoria'**
  String get checklistCategoryName;

  /// No description provided for @checklistCategoryEmpty.
  ///
  /// In it, this message translates to:
  /// **'Nessuna voce'**
  String get checklistCategoryEmpty;

  /// No description provided for @checklistNoCategories.
  ///
  /// In it, this message translates to:
  /// **'Nessuna categoria. Creane una per iniziare.'**
  String get checklistNoCategories;

  /// No description provided for @checklistDeleteCategoryConfirm.
  ///
  /// In it, this message translates to:
  /// **'{count, plural, =1{Cancellare «{name}» e la sua voce?} other{Cancellare «{name}» e le sue {count} voci?}}'**
  String checklistDeleteCategoryConfirm(int count, String name);

  /// No description provided for @checklistDueDate.
  ///
  /// In it, this message translates to:
  /// **'entro {date}'**
  String checklistDueDate(String date);

  /// No description provided for @checklistCompletedGroup.
  ///
  /// In it, this message translates to:
  /// **'{count, plural, =1{Completata (1)} other{Completate ({count})}}'**
  String checklistCompletedGroup(int count);

  /// No description provided for @checklistItemCompletedSnack.
  ///
  /// In it, this message translates to:
  /// **'«{title}» completata'**
  String checklistItemCompletedSnack(String title);

  /// No description provided for @checklistItemDeletedSnack.
  ///
  /// In it, this message translates to:
  /// **'«{title}» eliminata'**
  String checklistItemDeletedSnack(String title);

  /// No description provided for @checklistCollapse.
  ///
  /// In it, this message translates to:
  /// **'Chiudi la categoria'**
  String get checklistCollapse;

  /// No description provided for @checklistExpand.
  ///
  /// In it, this message translates to:
  /// **'Apri la categoria'**
  String get checklistExpand;

  /// No description provided for @checklistSortByDue.
  ///
  /// In it, this message translates to:
  /// **'Ordina per scadenza'**
  String get checklistSortByDue;

  /// No description provided for @checklistSortManual.
  ///
  /// In it, this message translates to:
  /// **'Ordine manuale'**
  String get checklistSortManual;

  /// No description provided for @checklistSortModeDue.
  ///
  /// In it, this message translates to:
  /// **'per scadenza'**
  String get checklistSortModeDue;

  /// No description provided for @checklistSortModeManual.
  ///
  /// In it, this message translates to:
  /// **'manuale'**
  String get checklistSortModeManual;

  /// No description provided for @documentsEmpty.
  ///
  /// In it, this message translates to:
  /// **'Nessun documento. Aggiungi biglietti, prenotazioni e altri documenti: restano nel telefono e si aprono anche senza internet.'**
  String get documentsEmpty;

  /// No description provided for @documentsAdd.
  ///
  /// In it, this message translates to:
  /// **'Aggiungi documento'**
  String get documentsAdd;

  /// No description provided for @documentSourceFile.
  ///
  /// In it, this message translates to:
  /// **'Da File'**
  String get documentSourceFile;

  /// No description provided for @documentSourcePhoto.
  ///
  /// In it, this message translates to:
  /// **'Da Foto'**
  String get documentSourcePhoto;

  /// No description provided for @documentNew.
  ///
  /// In it, this message translates to:
  /// **'Nuovo documento'**
  String get documentNew;

  /// No description provided for @documentEdit.
  ///
  /// In it, this message translates to:
  /// **'Modifica documento'**
  String get documentEdit;

  /// No description provided for @documentTitle.
  ///
  /// In it, this message translates to:
  /// **'Titolo'**
  String get documentTitle;

  /// No description provided for @documentPhotoTitle.
  ///
  /// In it, this message translates to:
  /// **'Immagine'**
  String get documentPhotoTitle;

  /// No description provided for @documentItem.
  ///
  /// In it, this message translates to:
  /// **'Voce collegata'**
  String get documentItem;

  /// No description provided for @documentItemNone.
  ///
  /// In it, this message translates to:
  /// **'Nessuna'**
  String get documentItemNone;

  /// No description provided for @documentChecklistItem.
  ///
  /// In it, this message translates to:
  /// **'Voce della checklist'**
  String get documentChecklistItem;

  /// No description provided for @documentItemDay.
  ///
  /// In it, this message translates to:
  /// **'Giorno {number} · {title}'**
  String documentItemDay(int number, String title);

  /// No description provided for @documentItemOtherDay.
  ///
  /// In it, this message translates to:
  /// **'{date} · {title}'**
  String documentItemOtherDay(String date, String title);

  /// No description provided for @documentDayHeader.
  ///
  /// In it, this message translates to:
  /// **'Giorno {number} · {date}'**
  String documentDayHeader(int number, String date);

  /// No description provided for @documentReplaceFile.
  ///
  /// In it, this message translates to:
  /// **'Sostituisci file'**
  String get documentReplaceFile;

  /// No description provided for @documentFileReplaced.
  ///
  /// In it, this message translates to:
  /// **'File sostituito'**
  String get documentFileReplaced;

  /// No description provided for @documentDelete.
  ///
  /// In it, this message translates to:
  /// **'Elimina'**
  String get documentDelete;

  /// No description provided for @documentDeleteConfirm.
  ///
  /// In it, this message translates to:
  /// **'Eliminare questo documento? Il file viene tolto dal telefono.'**
  String get documentDeleteConfirm;

  /// No description provided for @documentNotFound.
  ///
  /// In it, this message translates to:
  /// **'Questo documento non esiste più'**
  String get documentNotFound;

  /// No description provided for @documentNoFile.
  ///
  /// In it, this message translates to:
  /// **'Nessun file scelto'**
  String get documentNoFile;

  /// No description provided for @documentUnsupported.
  ///
  /// In it, this message translates to:
  /// **'Formato non accettato: scegli un PDF o un\'immagine (PNG, JPG, HEIC, WebP).'**
  String get documentUnsupported;

  /// No description provided for @documentTooLarge.
  ///
  /// In it, this message translates to:
  /// **'Il file è troppo grande: il massimo è 50 MB.'**
  String get documentTooLarge;

  /// No description provided for @documentShowQr.
  ///
  /// In it, this message translates to:
  /// **'Mostra QR'**
  String get documentShowQr;

  /// No description provided for @documentEditAction.
  ///
  /// In it, this message translates to:
  /// **'Modifica'**
  String get documentEditAction;

  /// No description provided for @documentFileMissing.
  ///
  /// In it, this message translates to:
  /// **'Impossibile aprire il file'**
  String get documentFileMissing;

  /// No description provided for @documentKindPdf.
  ///
  /// In it, this message translates to:
  /// **'PDF'**
  String get documentKindPdf;

  /// No description provided for @documentKindImage.
  ///
  /// In it, this message translates to:
  /// **'Immagine'**
  String get documentKindImage;

  /// No description provided for @documentSourceTrip.
  ///
  /// In it, this message translates to:
  /// **'Già nel viaggio'**
  String get documentSourceTrip;

  /// No description provided for @itemDocuments.
  ///
  /// In it, this message translates to:
  /// **'Documenti'**
  String get itemDocuments;

  /// No description provided for @itemDocumentsAttach.
  ///
  /// In it, this message translates to:
  /// **'Allega documento'**
  String get itemDocumentsAttach;

  /// No description provided for @itemDocumentsUnlink.
  ///
  /// In it, this message translates to:
  /// **'Scollega'**
  String get itemDocumentsUnlink;

  /// No description provided for @itemDocumentsChoose.
  ///
  /// In it, this message translates to:
  /// **'Quale documento?'**
  String get itemDocumentsChoose;

  /// No description provided for @itemDocumentsPickFromTrip.
  ///
  /// In it, this message translates to:
  /// **'Documenti del viaggio'**
  String get itemDocumentsPickFromTrip;

  /// No description provided for @itemDocumentsNoneInTrip.
  ///
  /// In it, this message translates to:
  /// **'Nessun altro documento nel viaggio. Aggiungilo da File o da Foto.'**
  String get itemDocumentsNoneInTrip;

  /// No description provided for @checklistAttach.
  ///
  /// In it, this message translates to:
  /// **'Allega'**
  String get checklistAttach;

  /// No description provided for @checklistOpenDocuments.
  ///
  /// In it, this message translates to:
  /// **'Documenti allegati'**
  String get checklistOpenDocuments;

  /// No description provided for @documentChecklistPlace.
  ///
  /// In it, this message translates to:
  /// **'Checklist · {title}'**
  String documentChecklistPlace(String title);

  /// No description provided for @radarTitle.
  ///
  /// In it, this message translates to:
  /// **'Radar pioggia'**
  String get radarTitle;

  /// No description provided for @radarTitleAt.
  ///
  /// In it, this message translates to:
  /// **'Radar pioggia · {time}'**
  String radarTitleAt(String time);

  /// No description provided for @radarAddPosition.
  ///
  /// In it, this message translates to:
  /// **'Aggiungi la posizione della tappa'**
  String get radarAddPosition;

  /// No description provided for @radarUnavailable.
  ///
  /// In it, this message translates to:
  /// **'Radar non disponibile'**
  String get radarUnavailable;

  /// No description provided for @radarUnavailableOffline.
  ///
  /// In it, this message translates to:
  /// **'Radar non disponibile offline'**
  String get radarUnavailableOffline;

  /// No description provided for @radarPlay.
  ///
  /// In it, this message translates to:
  /// **'Riproduci'**
  String get radarPlay;

  /// No description provided for @radarPause.
  ///
  /// In it, this message translates to:
  /// **'Pausa'**
  String get radarPause;

  /// No description provided for @radarPastLabel.
  ///
  /// In it, this message translates to:
  /// **'−2 h'**
  String get radarPastLabel;

  /// No description provided for @radarNowLabel.
  ///
  /// In it, this message translates to:
  /// **'adesso'**
  String get radarNowLabel;

  /// No description provided for @radarOpenWindy.
  ///
  /// In it, this message translates to:
  /// **'Apri in Windy'**
  String get radarOpenWindy;

  /// No description provided for @radarMapCredits.
  ///
  /// In it, this message translates to:
  /// **'© OpenFreeMap © OpenStreetMap'**
  String get radarMapCredits;

  /// No description provided for @todayHeaderLine.
  ///
  /// In it, this message translates to:
  /// **'{date} · {status}'**
  String todayHeaderLine(String date, String status);

  /// No description provided for @todayDaysLeft.
  ///
  /// In it, this message translates to:
  /// **'{count, plural, =1{Manca 1 giorno} other{Mancano {count} giorni}}'**
  String todayDaysLeft(int count);

  /// No description provided for @todayTripOver.
  ///
  /// In it, this message translates to:
  /// **'Viaggio concluso'**
  String get todayTripOver;

  /// No description provided for @todayNowLabel.
  ///
  /// In it, this message translates to:
  /// **'ADESSO · {time}'**
  String todayNowLabel(String time);

  /// No description provided for @todayNextLabel.
  ///
  /// In it, this message translates to:
  /// **'PROSSIMO · {time}'**
  String todayNextLabel(String time);

  /// No description provided for @todayDirections.
  ///
  /// In it, this message translates to:
  /// **'Indicazioni'**
  String get todayDirections;

  /// No description provided for @todayLater.
  ///
  /// In it, this message translates to:
  /// **'Dopo'**
  String get todayLater;

  /// No description provided for @todayInTheDay.
  ///
  /// In it, this message translates to:
  /// **'In giornata'**
  String get todayInTheDay;

  /// No description provided for @todayTicket.
  ///
  /// In it, this message translates to:
  /// **'Biglietto'**
  String get todayTicket;

  /// No description provided for @todayNothingPlanned.
  ///
  /// In it, this message translates to:
  /// **'Niente in programma oggi'**
  String get todayNothingPlanned;

  /// No description provided for @todayAddItem.
  ///
  /// In it, this message translates to:
  /// **'Aggiungi una voce'**
  String get todayAddItem;

  /// No description provided for @todayTodos.
  ///
  /// In it, this message translates to:
  /// **'Da fare oggi'**
  String get todayTodos;

  /// No description provided for @todayEmpty.
  ///
  /// In it, this message translates to:
  /// **'Niente per oggi'**
  String get todayEmpty;

  /// No description provided for @todayEmptyHint.
  ///
  /// In it, this message translates to:
  /// **'Qui compaiono le voci dell\'itinerario e della checklist di oggi.'**
  String get todayEmptyHint;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['it'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'it':
      return AppLocalizationsIt();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
