/// Rapid Serial Visual Presentation: words shown one after another at the
/// same spot, each anchored at its Optimal Recognition Point (ORP).
library;

final _space = RegExp(r'\s+');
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
/// of the block it comes from (to show that block when reading stops).
({List<String> words, List<int> blocks}) rsvpPassageWords(
  Iterable<RsvpPassage> passages,
) {
  final words = <String>[];
  final blocks = <int>[];
  for (final p in passages) {
    final found = rsvpWords([p.text]);
    words.addAll(found);
    blocks.addAll(List.filled(found.length, p.block));
  }
  return (words: words, blocks: blocks);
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
/// the end of a sentence or clause and for long words.
Duration rsvpDelay(String word, {required int wpm}) {
  var factor = 1.0;
  if (_sentenceEnd.hasMatch(word)) {
    factor = 2;
  } else if (_clauseEnd.hasMatch(word)) {
    factor = 1.5;
  }
  if (_letter.allMatches(word).length > 8) factor *= 1.3;
  return Duration(milliseconds: (60000 / wpm * factor).round());
}
