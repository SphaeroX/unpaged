// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for German (`de`).
class AppLocalizationsDe extends AppLocalizations {
  AppLocalizationsDe([String locale = 'de']) : super(locale);

  @override
  String get appTitle => 'Unpaged';

  @override
  String get openFile => 'Datei öffnen';

  @override
  String get pdfOpenError => 'Diese PDF konnte nicht geöffnet werden.';

  @override
  String get libraryEmpty =>
      'Noch nichts da. Öffne eine PDF, ein eBook oder eine Markdown-Datei, um zu beginnen.';

  @override
  String pageCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Seiten',
      one: '1 Seite',
    );
    return '$_temp0';
  }

  @override
  String get deleteBook => 'Löschen';

  @override
  String deleteConfirmTitle(String title) {
    return '„$title“ löschen?';
  }

  @override
  String get deleteConfirmBody =>
      'Die PDF-Kopie und alle zugehörigen Daten werden aus der App entfernt.';

  @override
  String get cancel => 'Abbrechen';

  @override
  String get alreadyInLibrary => 'Diese PDF ist bereits in deiner Bibliothek.';

  @override
  String reflowRunning(int percent) {
    return 'eBook wird vorbereitet … $percent %';
  }

  @override
  String get reflowFailed => 'eBook-Modus konnte nicht vorbereitet werden';

  @override
  String get reflowNoText => 'Kein Text – nur Originalansicht';

  @override
  String get readerUnavailable =>
      'Die eBook-Fassung fehlt oder ist beschädigt.';

  @override
  String get prepareAgain => 'Neu vorbereiten';

  @override
  String get switchToEbook => 'eBook-Ansicht';

  @override
  String get switchToOriginal => 'Originalansicht';

  @override
  String get ebookNotReady => 'Die eBook-Fassung ist noch nicht fertig.';

  @override
  String get zoomClose => 'Schließen';

  @override
  String get readingSettings => 'Lese-Einstellungen';

  @override
  String get font => 'Schrift';

  @override
  String get fontSerif => 'Serifen';

  @override
  String get fontSans => 'Serifenlos';

  @override
  String get fontSystem => 'System';

  @override
  String get textSize => 'Schriftgröße';

  @override
  String get largerText => 'Größere Schrift';

  @override
  String get smallerText => 'Kleinere Schrift';

  @override
  String get lineSpacing => 'Zeilenabstand';

  @override
  String get widerLines => 'Mehr Zeilenabstand';

  @override
  String get tighterLines => 'Weniger Zeilenabstand';

  @override
  String get theme => 'Design';

  @override
  String get themeLight => 'Hell';

  @override
  String get themeDark => 'Dunkel';

  @override
  String get themeSepia => 'Sepia';

  @override
  String readProgress(int percent) {
    return '$percent % gelesen';
  }

  @override
  String get highlight => 'Markieren';

  @override
  String get addNote => 'Notiz hinzufügen';

  @override
  String get note => 'Notiz';

  @override
  String get save => 'Speichern';

  @override
  String get highlights => 'Markierungen';

  @override
  String get noHighlights => 'Noch keine Markierungen.';

  @override
  String pageLabel(int page) {
    return 'Seite $page';
  }

  @override
  String get orphanedHighlight => 'In der aktuellen Fassung nicht gefunden';

  @override
  String get sharePdf => 'PDF teilen';

  @override
  String get printPdf => 'Drucken';

  @override
  String get shareUnavailable => 'Keine App zum Teilen oder Drucken gefunden.';

  @override
  String get search => 'Suchen';

  @override
  String get searchHint => 'Im Dokument suchen';

  @override
  String get searchNoResults => 'Keine Treffer.';

  @override
  String searchLimited(int count) {
    return 'Nur die ersten $count Treffer werden angezeigt.';
  }

  @override
  String searchPosition(int current, int count) {
    return '$current / $count';
  }

  @override
  String get searchPrevious => 'Vorheriger Treffer';

  @override
  String get searchNext => 'Nächster Treffer';

  @override
  String get searchClose => 'Suche schließen';

  @override
  String get moreOptions => 'Weitere Optionen';

  @override
  String get gitHub => 'Unpaged auf GitHub';

  @override
  String get linkUnavailable => 'Keine App gefunden, die den Link öffnen kann.';

  @override
  String get markdownLabel => 'Markdown';

  @override
  String get markdownOpenError =>
      'Diese Markdown-Datei konnte nicht geöffnet werden.';

  @override
  String get markdownUnavailable =>
      'Diese Markdown-Datei fehlt oder ist beschädigt.';

  @override
  String get markdownImage => 'Bild';

  @override
  String get tableZoomHint => 'Zum Vergrößern tippen';

  @override
  String get documentAlreadyInLibrary =>
      'Dieses Dokument ist bereits in deiner Bibliothek.';

  @override
  String get deleteConfirmBodyFile =>
      'Die Kopie der Datei und alle zugehörigen Daten werden aus der App entfernt.';

  @override
  String get epubLabel => 'EPUB';

  @override
  String get mobiLabel => 'MOBI';

  @override
  String get ebookOpenError => 'Dieses eBook konnte nicht geöffnet werden.';

  @override
  String get ebookDrmError =>
      'Dieses eBook ist kopiergeschützt (DRM) und kann nicht geöffnet werden.';

  @override
  String get ebookUnavailable => 'Dieses eBook fehlt oder ist beschädigt.';

  @override
  String get tableOfContents => 'Inhaltsverzeichnis';

  @override
  String get noTableOfContents => 'Dieses Buch hat kein Inhaltsverzeichnis.';

  @override
  String get experimental => 'Experimentell';

  @override
  String get speedReading => 'Schnelllesen (RSVP)';

  @override
  String get speedReadingHint =>
      'Zeigt ein Wort nach dem anderen an derselben Stelle. Der rote Buchstabe ist der Ankerpunkt für das Auge.';

  @override
  String get speedRead => 'Schnelllesen';

  @override
  String get speedReadFromHere => 'Ab hier';

  @override
  String get speedReadFromStart => 'Von Anfang an';

  @override
  String get speedReadSelectionHint =>
      'Um nur einen Teil zu lesen, den Text markieren und „Schnelllesen“ wählen.';

  @override
  String get speedReadNothing => 'Hier gibt es keinen Text zum Lesen.';

  @override
  String wordsPerMinute(int wpm) {
    return '$wpm Wörter/min';
  }

  @override
  String wordPosition(int current, int total) {
    return '$current / $total';
  }

  @override
  String get play => 'Abspielen';

  @override
  String get pause => 'Pause';

  @override
  String get focusBreaks => 'Konzentrationspausen';

  @override
  String get focusBreak => 'Kurze Pause';

  @override
  String get highlightSentence => 'Satz markieren';

  @override
  String get sentenceHighlighted => 'Satz markiert';

  @override
  String get previousWord => 'Wort zurück';

  @override
  String get nextWord => 'Wort vor';

  @override
  String get slower => 'Langsamer';

  @override
  String get faster => 'Schneller';

  @override
  String get wordGroups => 'Wortgruppen';

  @override
  String get measureVisualSpan => 'Blickspanne messen';

  @override
  String visualSpanValue(int chars) {
    return '$chars Zeichen';
  }

  @override
  String get visualSpanUnmeasured =>
      'Noch nicht gemessen. Nötig für Wortgruppen beim Schnelllesen.';

  @override
  String get spanIntro =>
      'Halte das Handy so wie beim Lesen und schau auf den roten Punkt. Ganz kurz erscheinen ein paar Wörter, danach wählst du aus, welche du gesehen hast. Das dauert etwa ein bis zwei Minuten.';

  @override
  String get spanStart => 'Los geht\'s';

  @override
  String get spanWhichWords => 'Welche Wörter hast du gesehen?';

  @override
  String spanResult(int chars) {
    return 'Deine Blickspanne: etwa $chars Zeichen';
  }

  @override
  String spanResultHint(int chars) {
    return 'Wortgruppen nutzen bis zu $chars Zeichen, etwas weniger als gemessen, weil Fließtext etwas mehr Mühe macht. Zum Beispiel:';
  }

  @override
  String get spanSample =>
      'Die Sonne stand tief, und der alte Mann ging langsam zum Fluss, wo sein Boot im Schilf lag.';

  @override
  String get spanAccept => 'Für Wortgruppen nutzen';

  @override
  String get spanRepeat => 'Neu messen';

  @override
  String get spanFontChanged =>
      'Schriftgröße seit der Messung geändert. Neu messen?';

  @override
  String get spanAnchorTesting => 'Zum Testen: Anker der Wortgruppen';

  @override
  String get spanAnchorTestingHint =>
      'Wo der rote Buchstabe in einer Wortgruppe sitzt, von ihrem Anfang aus gezählt. Zum Vergleichen zweier Werte mit jedem zweimal messen und die Ergebnisse vergleichen. Standard sind 35 %.';

  @override
  String spanAnchorPercent(int percent) {
    return '$percent %';
  }

  @override
  String spanAnchorResult(int percent) {
    return 'Anker der Wortgruppen: $percent % von links';
  }

  @override
  String get spanAnchorMovedLeft =>
      'Am linken Rand lagst du öfter daneben, deshalb rückt der Anker etwas nach links.';

  @override
  String get spanAnchorMovedRight =>
      'Am rechten Rand lagst du öfter daneben, deshalb rückt der Anker etwas nach rechts.';

  @override
  String get settings => 'Einstellungen';

  @override
  String get readingView => 'Lesedarstellung';

  @override
  String get speedReadingSection => 'Schnelllesen (experimentell)';

  @override
  String get readingSpeed => 'Tempo';

  @override
  String msPerWord(int ms) {
    return '$ms ms pro Wort';
  }

  @override
  String get focusBreaksHint =>
      'Kurze Pause am Satzende, die den Satz noch einmal zeigt.';

  @override
  String get focusBreakEvery => 'Pause alle';

  @override
  String get breaksMoreOften => 'Häufiger Pausen';

  @override
  String get breaksLessOften => 'Seltener Pausen';

  @override
  String get focusBreakLength => 'Pausenlänge';

  @override
  String get shorterBreaks => 'Kürzere Pausen';

  @override
  String get longerBreaks => 'Längere Pausen';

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
  String get punctuationPause => 'Pausen an Satzzeichen';

  @override
  String get punctuationPauseHint =>
      'Wie viel länger Wörter an Kommas, Satz- und Absatzenden stehen bleiben.';

  @override
  String get pauseShort => 'Kurz';

  @override
  String get pauseNormal => 'Normal';

  @override
  String get pauseLong => 'Lang';

  @override
  String get wordGroupsHint =>
      'Mehrere kurze Wörter auf einmal, so viele wie in deine Blickspanne passen.';

  @override
  String get measureVisualSpanAgain => 'Blickspanne erneut messen';

  @override
  String get breakVibration => 'Am Pausenende vibrieren';

  @override
  String get cinemaMode => 'Kino-Modus';

  @override
  String get cinemaModeHint =>
      'Dunkelt den Bildschirm über und unter dem Wort ab, damit nur die Lesezeile im Blick ist.';

  @override
  String get breakVibrationHint =>
      'In der Pause vom Bildschirm wegschauen; eine kurze Vibration sagt, wann es weitergeht.';

  @override
  String get speedReadFromWord => 'Ab hier schnelllesen';

  @override
  String get thisWeek => 'Diese Woche';

  @override
  String get searchLibrary => 'Titel oder Autor suchen';

  @override
  String get clearSearch => 'Suche leeren';

  @override
  String get libraryNoMatches => 'Keine passenden Bücher.';
}
