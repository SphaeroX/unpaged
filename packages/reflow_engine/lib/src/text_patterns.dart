/// Text-level patterns shared by block classification and region detection.
library;

const _captionWord =
    r'^(figure|fig\.|table|tab\.|abbildung|abb\.|bild|tabelle)\s*';

/// "Fig. 1.3", "Table 2": caption word and arabic number.
final _numberedCaption = RegExp(
  '$_captionWord'
  r'\d+(?:\.\d+)*[a-z]?',
  caseSensitive: false,
);

/// What may follow the number of a caption: "Figure 1: …", "Fig. 2. …",
/// or, without punctuation, the title itself ("Fig. 1.3 Scheme of …",
/// "Fig. 4.2 a Microstructure …"). Body text that begins with a reference
/// continues in lower case or with punctuation ("Fig. 2.19).",
/// "Figure 2.50 shows …").
final _afterCaptionNumber = RegExp(
  r'^(?:[.:]|\s+(?:[^a-z0-9\s.,;:)\]]|[a-z]\s)|\s*$)',
);

/// "Table IV:", "Fig. ii." (roman numbers need the punctuation).
final _romanCaption = RegExp(
  '$_captionWord'
  '[ivxlc]+[.:]',
  caseSensitive: false,
);

final _tableCaption = RegExp(r'^(table|tab\.|tabelle)', caseSensitive: false);

final _listMarker = RegExp(
  r'^([•◦▪■▸‣➢❖✓·*–-]|\(?\d{1,2}[.)]|\(?[a-z][.)]|\(?[ivx]{1,4}[.)])\s',
);

final _numberedHeading = RegExp(r'^(\d+(?:\.\d+)*)\.?\s+[A-Z]');

const _sectionWords = {
  'abstract',
  'introduction',
  'references',
  'bibliography',
  'acknowledgments',
  'acknowledgements',
  'conclusion',
  'conclusions',
  'appendix',
  'zusammenfassung',
  'einleitung',
  'literatur',
  'literaturverzeichnis',
  'fazit',
  'anhang',
};

final _realWord = RegExp(r'^[(\[]?[A-Za-z]?[a-z]{2,}[)\].,;:]*$');
final _mathChar = RegExp(
  '[=+−×÷·∑∏∫∂∆∇≤≥≈≠≡∈∉⊂⊆⊃∪∩→←↔⇒⇔∀∃√∝∞∥⟨⟩^′″∼'
  'αβγδεζηθικλμνξπρστυφχψωΓΔΘΛΞΠΣΦΨΩ]',
);

/// Dots that lead to a page number in a table of contents or a list of
/// figures: "Results ........ 12", "Results . . . . 12".
final _dotLeader = RegExp(r'\.{4,}|(?:\. ){3,}');
final _dotLeaderEnd = RegExp(r'(?:\.{4,}|(?:\. ?){3,})\s*[\divxlc]+\s*$');

/// Whether [text] has a dot leader, as entries of directories do.
bool hasDotLeader(String text) => _dotLeader.hasMatch(text);

/// Whether [text] ends a directory entry: dot leader and page number.
bool endsDirectoryEntry(String text) => _dotLeaderEnd.hasMatch(text);

/// Whether lines with these texts make up a directory page (table of
/// contents, list of figures or tables): three entries or more. Its
/// entries name figures and tables but caption none.
bool isDirectoryPage(Iterable<String> texts) =>
    texts.where(endsDirectoryEntry).length >= 3;

bool isCaption(String text) {
  // "Bild 1: … ...... 15" lists a figure, it does not caption one.
  if (hasDotLeader(text)) return false;
  final t = text.trimLeft();
  final numbered = _numberedCaption.matchAsPrefix(t);
  if (numbered != null &&
      _afterCaptionNumber.hasMatch(t.substring(numbered.end))) {
    return true;
  }
  return _romanCaption.hasMatch(t);
}

bool isTableCaption(String text) => _tableCaption.hasMatch(text.trimLeft());

bool startsListItem(String text) => _listMarker.hasMatch(text.trimLeft());

/// Depth of a numbered heading like "2.1 Spaces" (2), or `null`.
///
/// "1. Introduction" (number with a period) also reads like a list item,
/// so that form counts as a heading only when it is very short.
int? numberedHeadingDepth(String text) {
  final t = text.trim();
  final m = _numberedHeading.firstMatch(t);
  if (m == null || t.endsWith('.')) return null;
  final hasPeriod =
      t.length > m.group(1)!.length && t[m.group(1)!.length] == '.';
  if (words(t).length > (hasPeriod ? 5 : 10)) return null;
  return m.group(1)!.split('.').length;
}

/// "Abstract", "1 Introduction", "References" …
bool isSectionWord(String text) {
  final t = text
      .trim()
      .replaceFirst(RegExp(r'^\d+(\.\d+)*\.?\s*'), '')
      .replaceAll(RegExp(r'[.:]$'), '')
      .toLowerCase();
  return _sectionWords.contains(t);
}

List<String> words(String text) =>
    text.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();

/// Number of prose words (letters only, at least three, lowercase body).
int realWordCount(String text) =>
    words(text).where((w) => _realWord.hasMatch(w) && !_isMathName(w)).length;

/// Number of prose words with at least four letters. The symbols of an
/// equation may read like short words ("dp", "if", "rnn"), a sentence
/// has longer ones.
int longWordCount(String text) => words(text)
    .where(
      (w) =>
          _realWord.hasMatch(w) &&
          !_isMathName(w) &&
          w.replaceAll(RegExp('[^A-Za-z]'), '').length >= 4,
    )
    .length;

int mathCharCount(String text) => _mathChar.allMatches(text).length;

/// Words of at least two letters in any case ("LLM", "Results").
int letterWordCount(String text) =>
    words(text)
        .where((w) => RegExp('[A-Za-zÀ-ÿ]{2,}').hasMatch(w) && !_isMathName(w))
        .length;

bool _isMathName(String w) => const {
  'sin',
  'cos',
  'tan',
  'exp',
  'log',
  'lim',
  'max',
  'min',
  'sup',
  'inf',
  'det',
  'arg',
  'mod',
  'sinh',
  'cosh',
  'tanh',
  'erf',
  'erfc',
}.contains(w.replaceAll(RegExp('[^a-z]'), ''));

/// A line that reads like a display equation rather than prose.
bool looksLikeFormula(String text) {
  final real = realWordCount(text);
  final math = mathCharCount(text);
  if (real == 0 && math >= 1) return true;
  return real <= 2 && math >= 2 && math >= real;
}

final _equationNumber = RegExp(r'^\(\d+(?:[.:]\d+)*[a-z]?\)$');

/// "(1)", "(12b)", "(2.64)": the number of a display equation ("(2:64)"
/// in math fonts that print the period as a colon).
bool isEquationNumber(String text) =>
    _equationNumber.hasMatch(text.replaceAll(' ', ''));

/// A line that may belong to an adjacent display equation (fraction
/// parts, sub-/superscript rows, equation numbers).
bool mayJoinFormula(String text) =>
    isFormulaFragment(text) ||
    (realWordCount(text) <= 1 && mathCharCount(text) >= 1);

/// A tiny fragment such as "(1)", "2", "+", "i=1" next to an equation.
bool isFormulaFragment(String text) {
  final t = text.replaceAll(' ', '');
  return t.length <= 5 && realWordCount(text) == 0;
}

/// Prose stops a figure search: a line with several real words.
bool isProse(String text) => realWordCount(text) >= 6;
