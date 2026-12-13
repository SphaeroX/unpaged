/// Rapid Serial Visual Presentation: words shown one after another at the
/// same spot, each anchored at its Optimal Recognition Point (ORP).
library;

final _space = RegExp(r'\s+');
final _word = RegExp(r'\S+');
final _letter = RegExp(r'[\p{L}\p{N}]', unicode: true);
final _sentenceEnd = RegExp(r'[.!?…]["“”»«‘’)\]]*$');
final _clauseEnd = RegExp(r'[,;:–—]["“”»«‘’)\]]*$');

/// The words of [texts] in reading order.
List<String> rsvpWords(Iterable<String> texts) => [
  for (final text in texts)
    for (final word in text.split(_space))
      if (word.isNotEmpty) word,
];

/// A block's text and its index in the document.
typedef RsvpPassage = ({int block, String text});

/// The words of [passages] in reading order and, for each word, the index
/// of the block it comes from (to show that block when reading stops) and
/// where it starts in that block's text (to highlight it).
({List<String> words, List<int> blocks, List<int> starts}) rsvpPassageWords(
  Iterable<RsvpPassage> passages,
) {
  final words = <String>[];
  final blocks = <int>[];
  final starts = <int>[];
  for (final p in passages) {
    for (final m in _word.allMatches(p.text)) {
      words.add(m[0]!);
      blocks.add(p.block);
      starts.add(m.start);
    }
  }
  return (words: words, blocks: blocks, starts: starts);
}

/// First and last word of the sentence that [index] belongs to, within
/// its block ([blocks] as from [rsvpPassageWords]).
(int, int) rsvpSentenceRange(List<String> words, List<int>? blocks, int index) {
  bool sameBlock(int a, int b) => blocks == null || blocks[a] == blocks[b];
  var first = index;
  while (first > 0 &&
      sameBlock(first - 1, index) &&
      !_sentenceEnd.hasMatch(words[first - 1])) {
    first--;
  }
  var last = index;
  while (last + 1 < words.length &&
      sameBlock(last + 1, index) &&
      !_sentenceEnd.hasMatch(words[last])) {
    last++;
  }
  return (first, last);
}

/// Index of the anchor letter in [word]: slightly left of the middle of
/// its letters, punctuation before and after not counted.
int orpIndex(String word) {
  final first = word.indexOf(_letter);
  if (first < 0) return 0;
  var last = word.length - 1;
  while (!_letter.hasMatch(word[last])) {
    last--;
  }
  final length = last - first + 1;
  final offset = switch (length) {
    <= 1 => 0,
    <= 5 => 1,
    <= 9 => 2,
    <= 13 => 3,
    _ => 4,
  };
  return first + offset;
}

/// How long [word] stays on screen at [wpm] words per minute: longer at
/// the end of a paragraph, sentence or clause and for long words.
Duration rsvpDelay(String word, {required int wpm, bool paragraphEnd = false}) {
  var factor = 1.0;
  if (paragraphEnd) {
    factor = 3;
  } else if (_sentenceEnd.hasMatch(word)) {
    factor = 2;
  } else if (_clauseEnd.hasMatch(word)) {
    factor = 1.5;
  }
  if (_letter.allMatches(word).length > 8) factor *= 1.3;
  return Duration(milliseconds: (60000 / wpm * factor).round());
}

/// Reading time after which a focus break is due.
const rsvpFocusBreakEvery = Duration(minutes: 1);

/// How long a focus break lasts.
const rsvpFocusBreakLength = Duration(milliseconds: 2500);

/// Whether a focus break comes after [word], [read] after the last one:
/// once a minute has passed, at the next end of a sentence or paragraph,
/// so no sentence is cut.
bool rsvpFocusBreakDue(
  Duration read,
  String word, {
  bool paragraphEnd = false,
}) =>
    read >= rsvpFocusBreakEvery &&
    (paragraphEnd || _sentenceEnd.hasMatch(word));

/// Index of the first word of the sentence that [index] belongs to, at
/// most 40 words back; shown again during a focus break.
int rsvpSentenceStart(List<String> words, int index) {
  var start = index;
  while (start > 0 &&
      index - start < 39 &&
      !_sentenceEnd.hasMatch(words[start - 1])) {
    start--;
  }
  return start;
}
