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
/// [pauseScale] stretches (above 1) or shrinks (below 1) that extra time.
Duration rsvpDelay(
  String word, {
  required int wpm,
  bool paragraphEnd = false,
  double pauseScale = 1,
}) {
  final factor = _pauseFactor(
    word,
    paragraphEnd: paragraphEnd,
    scale: pauseScale,
  );
  return Duration(
    milliseconds: (60000 / wpm * _lengthFactor(word) * factor).round(),
  );
}

/// Longer after the end of a paragraph, sentence or clause; [scale]
/// multiplies the time added there.
double _pauseFactor(
  String word, {
  required bool paragraphEnd,
  double scale = 1,
}) {
  final base = paragraphEnd
      ? 3.0
      : _sentenceEnd.hasMatch(word)
      ? 2.0
      : _clauseEnd.hasMatch(word)
      ? 1.5
      : 1.0;
  return 1 + (base - 1) * scale;
}

/// Longer for long words.
double _lengthFactor(String word) =>
    _letter.allMatches(word).length > 8 ? 1.3 : 1;

/// Most words shown at once in speed reading with word groups; a glance
/// takes in about three to four words.
const rsvpMaxGroupWords = 4;

/// Words shown at once: `start` to `end`, `end` not included.
typedef RsvpGroup = ({int start, int end});

/// Words that lean on the next one (articles, possessives, prepositions,
/// conjunctions); a group does not end on them if it can be helped.
const _functionWords = {
  // German
  'der', 'die', 'das', 'den', 'dem', 'des', 'ein', 'eine', 'einen',
  'einem', 'einer', 'eines', 'kein', 'keine', 'mein', 'meine', 'dein',
  'deine', 'sein', 'seine', 'ihr', 'ihre', 'unser', 'unsere', 'euer',
  'eure', 'und', 'oder', 'aber', 'sondern', 'denn', 'dass', 'ob', 'wenn',
  'weil', 'als', 'wie', 'damit', 'obwohl', 'während', 'in', 'im', 'ins',
  'an', 'am', 'ans', 'auf', 'aus', 'bei', 'beim', 'mit', 'nach', 'von',
  'vom', 'zu', 'zum', 'zur', 'für', 'über', 'unter', 'vor', 'hinter',
  'neben', 'zwischen', 'durch', 'gegen', 'ohne', 'um', 'bis', 'seit',
  // English ("an" is already above)
  'the', 'a', 'my', 'your', 'his', 'her', 'its', 'our', 'their',
  'and', 'or', 'but', 'nor', 'that', 'if', 'because', 'than', 'of', 'on',
  'at', 'to', 'for', 'with', 'from', 'by', 'into', 'onto', 'about',
  'over', 'under', 'after', 'before', 'between', 'through', 'without',
};

bool _isFunctionWord(String word) =>
    _functionWords.contains(word.toLowerCase());

/// Splits [words] into groups of at most [maxWords] words that are at
/// most [maxChars] wide together (spaces included), for speed reading
/// with word groups. A word wider than that stands alone. A group ends
/// after the end of a sentence or clause and at the end of a paragraph
/// ([blocks] as from [rsvpPassageWords]), and it does not end on an
/// article, preposition or conjunction while the next word goes with it.
List<RsvpGroup> rsvpGroups(
  List<String> words, {
  required int maxChars,
  List<int>? blocks,
  int maxWords = rsvpMaxGroupWords,
}) {
  bool boundaryAfter(int i) =>
      i + 1 >= words.length ||
      (blocks != null && blocks[i + 1] != blocks[i]) ||
      _sentenceEnd.hasMatch(words[i]) ||
      _clauseEnd.hasMatch(words[i]);

  final groups = <RsvpGroup>[];
  var start = 0;
  while (start < words.length) {
    var end = start + 1;
    var width = words[start].length;
    while (!boundaryAfter(end - 1) &&
        end - start < maxWords &&
        width + 1 + words[end].length <= maxChars) {
      width += 1 + words[end].length;
      end++;
    }
    if (!boundaryAfter(end - 1)) {
      // Cut by width or word count: hand words that lean on the next one
      // over to the next group, unless only such words would be left.
      var cut = end;
      while (cut - 1 > start && _isFunctionWord(words[cut - 1])) {
        cut--;
      }
      if (!_isFunctionWord(words[cut - 1])) end = cut;
    }
    groups.add((start: start, end: end));
    start = end;
  }
  return groups;
}

/// How long the group [words] stays on screen at [wpm] words per minute:
/// as long as its words one after another, with the pause after the last
/// one. A group of one word lasts as long as [rsvpDelay].
Duration rsvpGroupDelay(
  List<String> words, {
  required int wpm,
  bool paragraphEnd = false,
  double pauseScale = 1,
}) {
  final beats = words.fold<double>(0, (sum, w) => sum + _lengthFactor(w));
  final pause = words.isEmpty
      ? 1.0
      : _pauseFactor(words.last, paragraphEnd: paragraphEnd, scale: pauseScale);
  return Duration(milliseconds: (60000 / wpm * beats * pause).round());
}

/// Where the anchor letter of a word group sits by default, as a share
/// of its length: a little left of the middle, because words right of
/// the fixation are recognised better. Not taken from a study on word
/// groups (none was found); the calibration can move it.
const rsvpGroupAnchorRatio = 0.35;

/// Bounds of the anchor ratio of word groups.
const rsvpMinGroupAnchorRatio = 0.30;
const rsvpMaxGroupAnchorRatio = 0.50;

/// [ratio] within [rsvpMinGroupAnchorRatio] and [rsvpMaxGroupAnchorRatio].
double clampGroupAnchorRatio(double ratio) =>
    ratio.clamp(rsvpMinGroupAnchorRatio, rsvpMaxGroupAnchorRatio);

/// Index of the anchor letter in [text]: for a single word its optimal
/// recognition point ([orpIndex]), for a group of words the first letter
/// from [groupRatio] of the way in (kept within 30 to 50 %).
int rsvpAnchorIndex(String text, {double groupRatio = rsvpGroupAnchorRatio}) {
  if (!text.contains(_space)) return orpIndex(text);
  final ratio = clampGroupAnchorRatio(groupRatio);
  final target = ((text.length - 1) * ratio).round();
  for (var i = target; i < text.length; i++) {
    if (_letter.hasMatch(text[i])) return i;
  }
  for (var i = target - 1; i >= 0; i--) {
    if (_letter.hasMatch(text[i])) return i;
  }
  return 0;
}

/// Reading time after which a focus break is due, unless set otherwise.
const rsvpFocusBreakEvery = Duration(minutes: 1);

/// How long a focus break lasts, unless set otherwise.
const rsvpFocusBreakLength = Duration(milliseconds: 2500);

/// How long before the end of a focus break the phone vibrates, if set.
const rsvpBreakVibrationLead = Duration(milliseconds: 500);

/// How long the phone vibrates before a focus break ends.
const rsvpBreakVibrationLength = Duration(milliseconds: 400);

/// Whether a focus break comes after [word], [read] after the last one:
/// once [every] has passed, at the next end of a sentence or paragraph,
/// so no sentence is cut.
bool rsvpFocusBreakDue(
  Duration read,
  String word, {
  bool paragraphEnd = false,
  Duration every = rsvpFocusBreakEvery,
}) => read >= every && (paragraphEnd || _sentenceEnd.hasMatch(word));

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
