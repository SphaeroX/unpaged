import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_de.dart';
import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'gen/app_localizations.dart';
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
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('de'),
    Locale('en'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'Unpaged'**
  String get appTitle;

  /// Button that opens the system file picker for a PDF, eBook or Markdown file
  ///
  /// In en, this message translates to:
  /// **'Open file'**
  String get openFile;

  /// Shown when a PDF file is unreadable or damaged
  ///
  /// In en, this message translates to:
  /// **'This PDF could not be opened.'**
  String get pdfOpenError;

  /// No description provided for @libraryEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing here yet. Open a PDF, eBook or Markdown file to start.'**
  String get libraryEmpty;

  /// No description provided for @pageCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 page} other{{count} pages}}'**
  String pageCount(int count);

  /// No description provided for @deleteBook.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get deleteBook;

  /// No description provided for @deleteConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete “{title}”?'**
  String deleteConfirmTitle(String title);

  /// No description provided for @deleteConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'The PDF copy and all its data are removed from the app.'**
  String get deleteConfirmBody;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @alreadyInLibrary.
  ///
  /// In en, this message translates to:
  /// **'This PDF is already in your library.'**
  String get alreadyInLibrary;

  /// No description provided for @reflowRunning.
  ///
  /// In en, this message translates to:
  /// **'Preparing eBook … {percent} %'**
  String reflowRunning(int percent);

  /// No description provided for @reflowFailed.
  ///
  /// In en, this message translates to:
  /// **'eBook mode could not be prepared'**
  String get reflowFailed;

  /// No description provided for @reflowNoText.
  ///
  /// In en, this message translates to:
  /// **'No text – original view only'**
  String get reflowNoText;

  /// No description provided for @readerUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The eBook version is missing or damaged.'**
  String get readerUnavailable;

  /// No description provided for @prepareAgain.
  ///
  /// In en, this message translates to:
  /// **'Prepare again'**
  String get prepareAgain;

  /// No description provided for @switchToEbook.
  ///
  /// In en, this message translates to:
  /// **'eBook view'**
  String get switchToEbook;

  /// No description provided for @switchToOriginal.
  ///
  /// In en, this message translates to:
  /// **'Original view'**
  String get switchToOriginal;

  /// No description provided for @ebookNotReady.
  ///
  /// In en, this message translates to:
  /// **'The eBook version is not ready yet.'**
  String get ebookNotReady;

  /// No description provided for @zoomClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get zoomClose;

  /// No description provided for @readingSettings.
  ///
  /// In en, this message translates to:
  /// **'Reading settings'**
  String get readingSettings;

  /// No description provided for @font.
  ///
  /// In en, this message translates to:
  /// **'Font'**
  String get font;

  /// No description provided for @fontSerif.
  ///
  /// In en, this message translates to:
  /// **'Serif'**
  String get fontSerif;

  /// No description provided for @fontSans.
  ///
  /// In en, this message translates to:
  /// **'Sans'**
  String get fontSans;

  /// No description provided for @fontSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get fontSystem;

  /// No description provided for @textSize.
  ///
  /// In en, this message translates to:
  /// **'Text size'**
  String get textSize;

  /// No description provided for @largerText.
  ///
  /// In en, this message translates to:
  /// **'Larger text'**
  String get largerText;

  /// No description provided for @smallerText.
  ///
  /// In en, this message translates to:
  /// **'Smaller text'**
  String get smallerText;

  /// No description provided for @lineSpacing.
  ///
  /// In en, this message translates to:
  /// **'Line spacing'**
  String get lineSpacing;

  /// No description provided for @widerLines.
  ///
  /// In en, this message translates to:
  /// **'More line spacing'**
  String get widerLines;

  /// No description provided for @tighterLines.
  ///
  /// In en, this message translates to:
  /// **'Less line spacing'**
  String get tighterLines;

  /// No description provided for @theme.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get theme;

  /// No description provided for @themeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeDark;

  /// No description provided for @themeSepia.
  ///
  /// In en, this message translates to:
  /// **'Sepia'**
  String get themeSepia;

  /// No description provided for @readProgress.
  ///
  /// In en, this message translates to:
  /// **'{percent} % read'**
  String readProgress(int percent);

  /// No description provided for @highlight.
  ///
  /// In en, this message translates to:
  /// **'Highlight'**
  String get highlight;

  /// No description provided for @addNote.
  ///
  /// In en, this message translates to:
  /// **'Add note'**
  String get addNote;

  /// No description provided for @note.
  ///
  /// In en, this message translates to:
  /// **'Note'**
  String get note;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @highlights.
  ///
  /// In en, this message translates to:
  /// **'Highlights'**
  String get highlights;

  /// No description provided for @noHighlights.
  ///
  /// In en, this message translates to:
  /// **'No highlights yet.'**
  String get noHighlights;

  /// No description provided for @pageLabel.
  ///
  /// In en, this message translates to:
  /// **'Page {page}'**
  String pageLabel(int page);

  /// No description provided for @orphanedHighlight.
  ///
  /// In en, this message translates to:
  /// **'Not found in the current version'**
  String get orphanedHighlight;

  /// No description provided for @sharePdf.
  ///
  /// In en, this message translates to:
  /// **'Share PDF'**
  String get sharePdf;

  /// No description provided for @printPdf.
  ///
  /// In en, this message translates to:
  /// **'Print'**
  String get printPdf;

  /// No description provided for @shareUnavailable.
  ///
  /// In en, this message translates to:
  /// **'No app found to share or print with.'**
  String get shareUnavailable;

  /// No description provided for @search.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get search;

  /// No description provided for @searchHint.
  ///
  /// In en, this message translates to:
  /// **'Search in the document'**
  String get searchHint;

  /// No description provided for @searchNoResults.
  ///
  /// In en, this message translates to:
  /// **'No matches.'**
  String get searchNoResults;

  /// No description provided for @searchLimited.
  ///
  /// In en, this message translates to:
  /// **'Only the first {count} matches are shown.'**
  String searchLimited(int count);

  /// No description provided for @searchPosition.
  ///
  /// In en, this message translates to:
  /// **'{current} / {count}'**
  String searchPosition(int current, int count);

  /// No description provided for @searchPrevious.
  ///
  /// In en, this message translates to:
  /// **'Previous match'**
  String get searchPrevious;

  /// No description provided for @searchNext.
  ///
  /// In en, this message translates to:
  /// **'Next match'**
  String get searchNext;

  /// No description provided for @searchClose.
  ///
  /// In en, this message translates to:
  /// **'Close search'**
  String get searchClose;

  /// No description provided for @moreOptions.
  ///
  /// In en, this message translates to:
  /// **'More options'**
  String get moreOptions;

  /// No description provided for @gitHub.
  ///
  /// In en, this message translates to:
  /// **'Unpaged on GitHub'**
  String get gitHub;

  /// No description provided for @linkUnavailable.
  ///
  /// In en, this message translates to:
  /// **'No app found to open the link.'**
  String get linkUnavailable;

  /// Shown in the library instead of a page count for Markdown files
  ///
  /// In en, this message translates to:
  /// **'Markdown'**
  String get markdownLabel;

  /// No description provided for @markdownOpenError.
  ///
  /// In en, this message translates to:
  /// **'This Markdown file could not be opened.'**
  String get markdownOpenError;

  /// No description provided for @markdownUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This Markdown file is missing or damaged.'**
  String get markdownUnavailable;

  /// Stands in for an image without description; images in Markdown files are not loaded
  ///
  /// In en, this message translates to:
  /// **'Image'**
  String get markdownImage;

  /// Under a Markdown table that is scaled down to fit the screen
  ///
  /// In en, this message translates to:
  /// **'Tap to enlarge'**
  String get tableZoomHint;

  /// No description provided for @documentAlreadyInLibrary.
  ///
  /// In en, this message translates to:
  /// **'This document is already in your library.'**
  String get documentAlreadyInLibrary;

  /// No description provided for @deleteConfirmBodyFile.
  ///
  /// In en, this message translates to:
  /// **'The copy of the file and all its data are removed from the app.'**
  String get deleteConfirmBodyFile;

  /// Shown in the library instead of a page count for EPUB books
  ///
  /// In en, this message translates to:
  /// **'EPUB'**
  String get epubLabel;

  /// Shown in the library instead of a page count for Kindle/Mobipocket books
  ///
  /// In en, this message translates to:
  /// **'MOBI'**
  String get mobiLabel;

  /// No description provided for @ebookOpenError.
  ///
  /// In en, this message translates to:
  /// **'This eBook could not be opened.'**
  String get ebookOpenError;

  /// No description provided for @ebookDrmError.
  ///
  /// In en, this message translates to:
  /// **'This eBook is copy-protected (DRM) and cannot be opened.'**
  String get ebookDrmError;

  /// No description provided for @ebookUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This eBook is missing or damaged.'**
  String get ebookUnavailable;

  /// Menu entry and title of the table of contents of an eBook
  ///
  /// In en, this message translates to:
  /// **'Contents'**
  String get tableOfContents;

  /// No description provided for @noTableOfContents.
  ///
  /// In en, this message translates to:
  /// **'This book has no table of contents.'**
  String get noTableOfContents;

  /// Heading of the experimental features in the reading settings
  ///
  /// In en, this message translates to:
  /// **'Experimental'**
  String get experimental;

  /// Switch for the experimental speed reading: words shown one at a time at the same spot
  ///
  /// In en, this message translates to:
  /// **'Speed reading (RSVP)'**
  String get speedReading;

  /// No description provided for @speedReadingHint.
  ///
  /// In en, this message translates to:
  /// **'Shows one word at a time at the same spot. The red letter is where your eye rests.'**
  String get speedReadingHint;

  /// Menu entry and text selection action that open speed reading
  ///
  /// In en, this message translates to:
  /// **'Speed read'**
  String get speedRead;

  /// Speed read from the top of the screen to the end
  ///
  /// In en, this message translates to:
  /// **'From here'**
  String get speedReadFromHere;

  /// Speed read the whole book or document
  ///
  /// In en, this message translates to:
  /// **'From the beginning'**
  String get speedReadFromStart;

  /// No description provided for @speedReadSelectionHint.
  ///
  /// In en, this message translates to:
  /// **'To read only part of the text, select it and choose Speed read.'**
  String get speedReadSelectionHint;

  /// No description provided for @speedReadNothing.
  ///
  /// In en, this message translates to:
  /// **'There is no text to read here.'**
  String get speedReadNothing;

  /// Reading speed of speed reading, words per minute
  ///
  /// In en, this message translates to:
  /// **'{wpm} wpm'**
  String wordsPerMinute(int wpm);

  /// Which word of how many speed reading shows
  ///
  /// In en, this message translates to:
  /// **'{current} / {total}'**
  String wordPosition(int current, int total);

  /// No description provided for @play.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get play;

  /// No description provided for @pause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get pause;

  /// Chip in speed reading: about once a minute a short break at the end of a sentence
  ///
  /// In en, this message translates to:
  /// **'Focus breaks'**
  String get focusBreaks;

  /// Shown during a focus break in speed reading, above the sentence just read
  ///
  /// In en, this message translates to:
  /// **'Short break'**
  String get focusBreak;

  /// Button in speed reading: highlights the sentence being read in the text
  ///
  /// In en, this message translates to:
  /// **'Highlight sentence'**
  String get highlightSentence;

  /// No description provided for @sentenceHighlighted.
  ///
  /// In en, this message translates to:
  /// **'Sentence highlighted'**
  String get sentenceHighlighted;

  /// No description provided for @previousWord.
  ///
  /// In en, this message translates to:
  /// **'Previous word'**
  String get previousWord;

  /// No description provided for @nextWord.
  ///
  /// In en, this message translates to:
  /// **'Next word'**
  String get nextWord;

  /// No description provided for @slower.
  ///
  /// In en, this message translates to:
  /// **'Slower'**
  String get slower;

  /// No description provided for @faster.
  ///
  /// In en, this message translates to:
  /// **'Faster'**
  String get faster;

  /// Chip in speed reading: shows several short words at once, as many as fit into the measured visual span
  ///
  /// In en, this message translates to:
  /// **'Word groups'**
  String get wordGroups;

  /// Title of the calibration that measures how many characters the reader takes in at a glance
  ///
  /// In en, this message translates to:
  /// **'Measure visual span'**
  String get measureVisualSpan;

  /// Measured visual span used for word groups
  ///
  /// In en, this message translates to:
  /// **'{chars} characters'**
  String visualSpanValue(int chars);

  /// No description provided for @visualSpanUnmeasured.
  ///
  /// In en, this message translates to:
  /// **'Not measured yet. Needed for word groups in speed reading.'**
  String get visualSpanUnmeasured;

  /// Explanation before measuring the visual span
  ///
  /// In en, this message translates to:
  /// **'Hold the phone the way you do when reading and look at the red dot. A few words flash up very briefly; then pick the ones you saw. This takes about one to two minutes.'**
  String get spanIntro;

  /// No description provided for @spanStart.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get spanStart;

  /// No description provided for @spanWhichWords.
  ///
  /// In en, this message translates to:
  /// **'Which words did you see?'**
  String get spanWhichWords;

  /// Result of measuring the visual span
  ///
  /// In en, this message translates to:
  /// **'Your visual span: about {chars} characters'**
  String spanResult(int chars);

  /// Below the result: how word groups use it, followed by an example
  ///
  /// In en, this message translates to:
  /// **'Word groups will use up to {chars} characters, a little less than measured, because running text takes a bit more effort. For example:'**
  String spanResultHint(int chars);

  /// Example sentence split into word groups after measuring the visual span
  ///
  /// In en, this message translates to:
  /// **'The sun was low and the old man walked slowly to the river, where his boat lay in the reeds.'**
  String get spanSample;

  /// No description provided for @spanAccept.
  ///
  /// In en, this message translates to:
  /// **'Use for word groups'**
  String get spanAccept;

  /// No description provided for @spanRepeat.
  ///
  /// In en, this message translates to:
  /// **'Measure again'**
  String get spanRepeat;

  /// Hint in speed reading with word groups when the text size changed a lot since the visual span was measured
  ///
  /// In en, this message translates to:
  /// **'Text size changed since measuring. Measure again?'**
  String get spanFontChanged;

  /// Expandable section in the visual span calibration to set where the anchor letter of a word group sits, for comparing values
  ///
  /// In en, this message translates to:
  /// **'For testing: anchor of word groups'**
  String get spanAnchorTesting;

  /// No description provided for @spanAnchorTestingHint.
  ///
  /// In en, this message translates to:
  /// **'Where the red letter sits in a word group, counted from its start. To compare two values, measure twice with each and compare the results. 35 % is the default.'**
  String get spanAnchorTestingHint;

  /// Anchor position of word groups as a percentage
  ///
  /// In en, this message translates to:
  /// **'{percent} %'**
  String spanAnchorPercent(int percent);

  /// Result of the visual span calibration: where the anchor letter of word groups sits
  ///
  /// In en, this message translates to:
  /// **'Anchor of word groups: {percent} % from the left'**
  String spanAnchorResult(int percent);

  /// No description provided for @spanAnchorMovedLeft.
  ///
  /// In en, this message translates to:
  /// **'You missed the left edge more often, so the anchor moves a little to the left.'**
  String get spanAnchorMovedLeft;

  /// No description provided for @spanAnchorMovedRight.
  ///
  /// In en, this message translates to:
  /// **'You missed the right edge more often, so the anchor moves a little to the right.'**
  String get spanAnchorMovedRight;

  /// settings
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// readingView
  ///
  /// In en, this message translates to:
  /// **'Reading view'**
  String get readingView;

  /// speedReadingSection
  ///
  /// In en, this message translates to:
  /// **'Speed reading (experimental)'**
  String get speedReadingSection;

  /// readingSpeed
  ///
  /// In en, this message translates to:
  /// **'Speed'**
  String get readingSpeed;

  /// msPerWord
  ///
  /// In en, this message translates to:
  /// **'{ms} ms per word'**
  String msPerWord(int ms);

  /// focusBreaksHint
  ///
  /// In en, this message translates to:
  /// **'A short pause at the end of a sentence that shows it once more.'**
  String get focusBreaksHint;

  /// focusBreakEvery
  ///
  /// In en, this message translates to:
  /// **'Break every'**
  String get focusBreakEvery;

  /// breaksMoreOften
  ///
  /// In en, this message translates to:
  /// **'Breaks more often'**
  String get breaksMoreOften;

  /// breaksLessOften
  ///
  /// In en, this message translates to:
  /// **'Breaks less often'**
  String get breaksLessOften;

  /// focusBreakLength
  ///
  /// In en, this message translates to:
  /// **'Break length'**
  String get focusBreakLength;

  /// shorterBreaks
  ///
  /// In en, this message translates to:
  /// **'Shorter breaks'**
  String get shorterBreaks;

  /// longerBreaks
  ///
  /// In en, this message translates to:
  /// **'Longer breaks'**
  String get longerBreaks;

  /// durationSeconds
  ///
  /// In en, this message translates to:
  /// **'{seconds} s'**
  String durationSeconds(double seconds);

  /// durationMinutes
  ///
  /// In en, this message translates to:
  /// **'{minutes} min'**
  String durationMinutes(int minutes);

  /// durationMinutesSeconds
  ///
  /// In en, this message translates to:
  /// **'{minutes} min {seconds} s'**
  String durationMinutesSeconds(int minutes, int seconds);

  /// punctuationPause
  ///
  /// In en, this message translates to:
  /// **'Pauses at punctuation'**
  String get punctuationPause;

  /// punctuationPauseHint
  ///
  /// In en, this message translates to:
  /// **'How much longer words stay at commas and at the end of a sentence or paragraph.'**
  String get punctuationPauseHint;

  /// pauseShort
  ///
  /// In en, this message translates to:
  /// **'Short'**
  String get pauseShort;

  /// pauseNormal
  ///
  /// In en, this message translates to:
  /// **'Normal'**
  String get pauseNormal;

  /// pauseLong
  ///
  /// In en, this message translates to:
  /// **'Long'**
  String get pauseLong;

  /// wordGroupsHint
  ///
  /// In en, this message translates to:
  /// **'Several short words at once, as many as fit your visual span.'**
  String get wordGroupsHint;

  /// measureVisualSpanAgain
  ///
  /// In en, this message translates to:
  /// **'Measure visual span again'**
  String get measureVisualSpanAgain;

  /// Setting: vibrate shortly before a speed reading focus break ends
  ///
  /// In en, this message translates to:
  /// **'Vibrate when a break ends'**
  String get breakVibration;

  /// Setting: speed reading dims the screen above and below the word
  ///
  /// In en, this message translates to:
  /// **'Cinema mode'**
  String get cinemaMode;

  /// cinemaModeHint
  ///
  /// In en, this message translates to:
  /// **'Dims the screen above and below the word, so only the reading line stands out.'**
  String get cinemaModeHint;

  /// No description provided for @breakVibrationHint.
  ///
  /// In en, this message translates to:
  /// **'Look away from the screen during the break; a short vibration tells you when reading goes on.'**
  String get breakVibrationHint;

  /// Text selection action for a single word: speed read from it to the end
  ///
  /// In en, this message translates to:
  /// **'Speed read from here'**
  String get speedReadFromWord;

  /// Start screen: thisWeek
  ///
  /// In en, this message translates to:
  /// **'This week'**
  String get thisWeek;

  /// Start screen: searchLibrary
  ///
  /// In en, this message translates to:
  /// **'Search title or author'**
  String get searchLibrary;

  /// Start screen: clearSearch
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get clearSearch;

  /// Start screen: libraryNoMatches
  ///
  /// In en, this message translates to:
  /// **'No matching books.'**
  String get libraryNoMatches;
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
      <String>['de', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'de':
      return AppLocalizationsDe();
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
