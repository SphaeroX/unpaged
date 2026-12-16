// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Unpaged';

  @override
  String get openFile => 'Open file';

  @override
  String get pdfOpenError => 'This PDF could not be opened.';

  @override
  String get libraryEmpty =>
      'Nothing here yet. Open a PDF, eBook or Markdown file to start.';

  @override
  String pageCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages',
      one: '1 page',
    );
    return '$_temp0';
  }

  @override
  String get deleteBook => 'Delete';

  @override
  String deleteConfirmTitle(String title) {
    return 'Delete “$title”?';
  }

  @override
  String get deleteConfirmBody =>
      'The PDF copy and all its data are removed from the app.';

  @override
  String get cancel => 'Cancel';

  @override
  String get alreadyInLibrary => 'This PDF is already in your library.';

  @override
  String reflowRunning(int percent) {
    return 'Preparing eBook … $percent %';
  }

  @override
  String get reflowFailed => 'eBook mode could not be prepared';

  @override
  String get reflowNoText => 'No text – original view only';

  @override
  String get readerUnavailable => 'The eBook version is missing or damaged.';

  @override
  String get prepareAgain => 'Prepare again';

  @override
  String get switchToEbook => 'eBook view';

  @override
  String get switchToOriginal => 'Original view';

  @override
  String get ebookNotReady => 'The eBook version is not ready yet.';

  @override
  String get zoomClose => 'Close';

  @override
  String get readingSettings => 'Reading settings';

  @override
  String get font => 'Font';

  @override
  String get fontSerif => 'Serif';

  @override
  String get fontSans => 'Sans';

  @override
  String get fontSystem => 'System';

  @override
  String get textSize => 'Text size';

  @override
  String get largerText => 'Larger text';

  @override
  String get smallerText => 'Smaller text';

  @override
  String get lineSpacing => 'Line spacing';

  @override
  String get widerLines => 'More line spacing';

  @override
  String get tighterLines => 'Less line spacing';

  @override
  String get theme => 'Theme';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get themeSepia => 'Sepia';

  @override
  String readProgress(int percent) {
    return '$percent % read';
  }

  @override
  String get highlight => 'Highlight';

  @override
  String get addNote => 'Add note';

  @override
  String get note => 'Note';

  @override
  String get save => 'Save';

  @override
  String get highlights => 'Highlights';

  @override
  String get noHighlights => 'No highlights yet.';

  @override
  String pageLabel(int page) {
    return 'Page $page';
  }

  @override
  String get orphanedHighlight => 'Not found in the current version';

  @override
  String get sharePdf => 'Share PDF';

  @override
  String get printPdf => 'Print';

  @override
  String get shareUnavailable => 'No app found to share or print with.';

  @override
  String get search => 'Search';

  @override
  String get searchHint => 'Search in the document';

  @override
  String get searchNoResults => 'No matches.';

  @override
  String searchLimited(int count) {
    return 'Only the first $count matches are shown.';
  }

  @override
  String searchPosition(int current, int count) {
    return '$current / $count';
  }

  @override
  String get searchPrevious => 'Previous match';

  @override
  String get searchNext => 'Next match';

  @override
  String get searchClose => 'Close search';

  @override
  String get moreOptions => 'More options';

  @override
  String get gitHub => 'Unpaged on GitHub';

  @override
  String get linkUnavailable => 'No app found to open the link.';

  @override
  String get markdownLabel => 'Markdown';

  @override
  String get markdownOpenError => 'This Markdown file could not be opened.';

  @override
  String get markdownUnavailable => 'This Markdown file is missing or damaged.';

  @override
  String get markdownImage => 'Image';

  @override
  String get tableZoomHint => 'Tap to enlarge';

  @override
  String get documentAlreadyInLibrary =>
      'This document is already in your library.';

  @override
  String get deleteConfirmBodyFile =>
      'The copy of the file and all its data are removed from the app.';

  @override
  String get epubLabel => 'EPUB';

  @override
  String get mobiLabel => 'MOBI';

  @override
  String get ebookOpenError => 'This eBook could not be opened.';

  @override
  String get ebookDrmError =>
      'This eBook is copy-protected (DRM) and cannot be opened.';

  @override
  String get ebookUnavailable => 'This eBook is missing or damaged.';

  @override
  String get tableOfContents => 'Contents';

  @override
  String get noTableOfContents => 'This book has no table of contents.';

  @override
  String get experimental => 'Experimental';

  @override
  String get speedReading => 'Speed reading (RSVP)';

  @override
  String get speedReadingHint =>
      'Shows one word at a time at the same spot. The red letter is where your eye rests.';

  @override
  String get speedRead => 'Speed read';

  @override
  String get speedReadFromHere => 'From here';

  @override
  String get speedReadFromStart => 'From the beginning';

  @override
  String get speedReadSelectionHint =>
      'To read only part of the text, select it and choose Speed read.';

  @override
  String get speedReadNothing => 'There is no text to read here.';

  @override
  String wordsPerMinute(int wpm) {
    return '$wpm wpm';
  }

  @override
  String wordPosition(int current, int total) {
    return '$current / $total';
  }

  @override
  String get play => 'Play';

  @override
  String get pause => 'Pause';

  @override
  String get focusBreaks => 'Focus breaks';

  @override
  String get focusBreak => 'Short break';

  @override
  String get highlightSentence => 'Highlight sentence';

  @override
  String get sentenceHighlighted => 'Sentence highlighted';

  @override
  String get previousWord => 'Previous word';

  @override
  String get nextWord => 'Next word';

  @override
  String get slower => 'Slower';

  @override
  String get faster => 'Faster';

  @override
  String get wordGroups => 'Word groups';

  @override
  String get measureVisualSpan => 'Measure visual span';

  @override
  String visualSpanValue(int chars) {
    return '$chars characters';
  }

  @override
  String get visualSpanUnmeasured =>
      'Not measured yet. Needed for word groups in speed reading.';

  @override
  String get spanIntro =>
      'Hold the phone the way you do when reading and look at the red dot. A few words flash up very briefly; then pick the ones you saw. This takes about one to two minutes.';

  @override
  String get spanStart => 'Start';

  @override
  String get spanWhichWords => 'Which words did you see?';

  @override
  String spanResult(int chars) {
    return 'Your visual span: about $chars characters';
  }

  @override
  String spanResultHint(int chars) {
    return 'Word groups will use up to $chars characters, a little less than measured, because running text takes a bit more effort. For example:';
  }

  @override
  String get spanSample =>
      'The sun was low and the old man walked slowly to the river, where his boat lay in the reeds.';

  @override
  String get spanAccept => 'Use for word groups';

  @override
  String get spanRepeat => 'Measure again';

  @override
  String get spanFontChanged =>
      'Text size changed since measuring. Measure again?';

  @override
  String get spanAnchorTesting => 'For testing: anchor of word groups';

  @override
  String get spanAnchorTestingHint =>
      'Where the red letter sits in a word group, counted from its start. To compare two values, measure twice with each and compare the results. 35 % is the default.';

  @override
  String spanAnchorPercent(int percent) {
    return '$percent %';
  }

  @override
  String spanAnchorResult(int percent) {
    return 'Anchor of word groups: $percent % from the left';
  }

  @override
  String get spanAnchorMovedLeft =>
      'You missed the left edge more often, so the anchor moves a little to the left.';

  @override
  String get spanAnchorMovedRight =>
      'You missed the right edge more often, so the anchor moves a little to the right.';

  @override
  String get settings => 'Settings';

  @override
  String get readingView => 'Reading view';

  @override
  String get speedReadingSection => 'Speed reading (experimental)';

  @override
  String get readingSpeed => 'Speed';

  @override
  String msPerWord(int ms) {
    return '$ms ms per word';
  }

  @override
  String get focusBreaksHint =>
      'A short pause at the end of a sentence that shows it once more.';

  @override
  String get focusBreakEvery => 'Break every';

  @override
  String get breaksMoreOften => 'Breaks more often';

  @override
  String get breaksLessOften => 'Breaks less often';

  @override
  String get focusBreakLength => 'Break length';

  @override
  String get shorterBreaks => 'Shorter breaks';

  @override
  String get longerBreaks => 'Longer breaks';

  @override
  String durationSeconds(double seconds) {
    final intl.NumberFormat secondsNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String secondsString = secondsNumberFormat.format(seconds);

    return '$secondsString s';
  }

  @override
  String durationMinutes(int minutes) {
    return '$minutes min';
  }

  @override
  String durationMinutesSeconds(int minutes, int seconds) {
    return '$minutes min $seconds s';
  }

  @override
  String get punctuationPause => 'Pauses at punctuation';

  @override
  String get punctuationPauseHint =>
      'How much longer words stay at commas and at the end of a sentence or paragraph.';

  @override
  String get pauseShort => 'Short';

  @override
  String get pauseNormal => 'Normal';

  @override
  String get pauseLong => 'Long';

  @override
  String get wordGroupsHint =>
      'Several short words at once, as many as fit your visual span.';

  @override
  String get measureVisualSpanAgain => 'Measure visual span again';

  @override
  String get breakVibration => 'Vibrate when a break ends';

  @override
  String get cinemaMode => 'Cinema mode';

  @override
  String get cinemaModeHint =>
      'Dims the screen above and below the word, so only the reading line stands out.';

  @override
  String get breakVibrationHint =>
      'Look away from the screen during the break; a short vibration tells you when reading goes on.';

  @override
  String get speedReadFromWord => 'Speed read from here';

  @override
  String get thisWeek => 'This week';

  @override
  String get searchLibrary => 'Search title or author';

  @override
  String get clearSearch => 'Clear search';

  @override
  String get libraryNoMatches => 'No matching books.';
}
