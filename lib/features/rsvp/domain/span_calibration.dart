/// Measuring the visual span: how many characters a reader takes in at
/// one glance. Groups of short words are flashed at the anchor point for
/// [spanFlash], too briefly for the eyes to move, and the reader picks
/// what they saw out of four answers. An adaptive staircase
/// ([SpanStaircase]) narrows in on the widest group still read right
/// about 71 % of the time (after Legge's trigram method for the visual
/// span, with words instead of random letters).
library;

import 'dart:math';

import 'package:unpaged/features/rsvp/domain/rsvp.dart';

/// How long a group of words is shown: shorter than it takes the eyes to
/// start a jump (about 200 ms).
const spanFlash = Duration(milliseconds: 150);

/// Share of the measured span used for reading: recognising words in
/// running text takes a little more than a single flash.
const spanReadingShare = 0.85;

/// The span used for word groups from a measured span of [measured]
/// characters.
int readingSpanFromMeasured(int measured) =>
    max(SpanStaircase.minWidth, (measured * spanReadingShare).round());

/// Adaptive 1-up/2-down staircase over the width of the shown group:
/// two right answers in a row widen it, one wrong answer narrows it. The
/// step is 2 characters until the fourth turn, then 1.
class SpanStaircase {
  new({this.maxWidth = 40, int start = 9})
    : _width = start.clamp(minWidth, maxWidth);

  static const int minWidth = 5;
  static const int maxTrials = 40;
  static const int _turnsToEnd = 8;
  static const int _turnsForFineSteps = 4;
  static const int _turnsAveraged = 6;

  /// Widest group that can be shown (what fits on the screen).
  final int maxWidth;

  int _width;
  int _trials = 0;
  int _rightInARow = 0;
  int _lastDirection = 0;
  final List<int> _reversals = [];

  /// Width of the next group, in characters.
  int get width => _width;

  /// Answers so far.
  int get trials => _trials;

  /// Widths at which the staircase turned.
  List<int> get reversals => List.unmodifiable(_reversals);

  bool get done => _reversals.length >= _turnsToEnd || _trials >= maxTrials;

  /// Measured span: mean of the last turns, or the current width before
  /// there are any.
  int get result {
    if (_reversals.isEmpty) return _width;
    final last = _reversals.sublist(max(0, _reversals.length - _turnsAveraged));
    return (last.reduce((a, b) => a + b) / last.length).round();
  }

  void answer({required bool correct}) {
    _trials++;
    if (correct) {
      _rightInARow++;
      if (_rightInARow < 2) return;
      _rightInARow = 0;
      _move(1);
    } else {
      _rightInARow = 0;
      _move(-1);
    }
  }

  void _move(int direction) {
    final step = _reversals.length < _turnsForFineSteps ? 2 : 1;
    if (_lastDirection != 0 && direction != _lastDirection) {
      _reversals.add(_width);
    }
    _lastDirection = direction;
    _width = (_width + direction * step).clamp(minWidth, maxWidth);
  }
}

/// One measurement: the group shown and four answers to pick from, the
/// group among them.
typedef SpanTrial = ({String target, List<String> options});

/// A group of words from [words] exactly [width] characters wide (spaces
/// included), with three wrong answers of the same width: the first word
/// changed, the last word changed, and both changed (a single word: three
/// other words). So every answer tells which edge was seen
/// ([spanAnswer]).
SpanTrial spanTrial(Random random, List<String> words, int width) {
  final byLength = <int, List<String>>{};
  for (final w in words) {
    (byLength[w.length] ??= []).add(w);
  }
  final lengths = byLength.keys.toList()..sort();
  final shortest = lengths.first;
  final longest = lengths.last;
  String pick(int length) {
    final list = byLength[length]!;
    return list[random.nextInt(list.length)];
  }

  // The words of the group: random lengths, the last one fills the rest.
  final parts = <String>[];
  var left = width;
  while (true) {
    if (left <= longest && byLength.containsKey(left)) {
      parts.add(pick(left));
      break;
    }
    // Leave room for a space and at least the shortest word.
    final most = min(longest, left - 1 - shortest);
    final fitting = [
      for (final l in lengths)
        if (l <= most) l,
    ];
    final length = fitting[random.nextInt(fitting.length)];
    parts.add(pick(length));
    left -= length + 1;
  }
  final target = parts.join(' ');

  String other(String word) {
    final others = byLength[word.length]!.where((w) => w != word).toList();
    return others[random.nextInt(others.length)];
  }

  final options = <String>{target};
  if (parts.length == 1) {
    var tries = 0;
    while (options.length < 4 && tries < 200) {
      options.add(other(parts.single));
      tries++;
    }
  } else {
    // 2×2: the left word right or wrong, the right word right or wrong.
    final left = other(parts.first);
    final right = other(parts.last);
    String withEdges(String first, String last) =>
        [first, ...parts.sublist(1, parts.length - 1), last].join(' ');
    options
      ..add(withEdges(left, parts.last))
      ..add(withEdges(parts.first, right))
      ..add(withEdges(left, right));
  }
  final shuffled = options.toList()..shuffle(random);
  return (target: target, options: shuffled);
}

/// Which edges of [trial]'s group the reader saw right, picking [chosen]:
/// the first word (`left`) and the last word (`right`).
({bool left, bool right}) spanAnswer(SpanTrial trial, String chosen) {
  final target = trial.target.split(' ');
  final picked = chosen.split(' ');
  if (target.length == 1 || picked.length != target.length) {
    final right = chosen == trial.target;
    return (left: right, right: right);
  }
  return (
    left: picked.first == target.first,
    right: picked.last == target.last,
  );
}

/// Misses on one side needed, in all, before the anchor moves.
const _sideErrorsToMove = 6;

/// Anchor ratio of word groups after a calibration that started from
/// [base]: if one edge was missed at least twice as often as the other
/// (with at least 6 misses in all), the anchor moves 5 points towards
/// it, so less text lies on the weaker side. Within 30 to 50 %.
double spanAnchorRatio({
  required int leftErrors,
  required int rightErrors,
  required double base,
}) {
  var ratio = base;
  if (leftErrors + rightErrors >= _sideErrorsToMove) {
    if (leftErrors >= 2 * rightErrors) {
      ratio -= 0.05;
    } else if (rightErrors >= 2 * leftErrors) {
      ratio += 0.05;
    }
  }
  return clampGroupAnchorRatio(ratio);
}
