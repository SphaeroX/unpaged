import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:unpaged/features/rsvp/domain/span_calibration.dart';
import 'package:unpaged/features/rsvp/domain/span_words.dart';

void main() {
  group('SpanStaircase', () {
    test('starts at 9 characters', () {
      final s = SpanStaircase();
      expect(s.width, 9);
      expect(s.done, isFalse);
      expect(s.trials, 0);
    });

    test('two right answers in a row widen by 2, one wrong narrows by 2', () {
      final s = SpanStaircase()..answer(correct: true);
      expect(s.width, 9);
      s.answer(correct: true);
      expect(s.width, 11);
      s.answer(correct: false);
      expect(s.width, 9);
      expect(s.trials, 3);
    });

    test('after four turns the step is 1 character', () {
      final s = SpanStaircase();
      // Up, down, up, down: four turns.
      for (var i = 0; i < 2; i++) {
        s
          ..answer(correct: true)
          ..answer(correct: true)
          ..answer(correct: false);
      }
      s
        ..answer(correct: true)
        ..answer(correct: true);
      expect(s.reversals, hasLength(4));
      final before = s.width;
      s.answer(correct: false);
      expect(s.width, before - 1);
    });

    test('the width stays within its bounds', () {
      final narrow = SpanStaircase();
      for (var i = 0; i < 10; i++) {
        narrow.answer(correct: false);
      }
      expect(narrow.width, SpanStaircase.minWidth);

      final wide = SpanStaircase(maxWidth: 12);
      for (var i = 0; i < 10; i++) {
        wide.answer(correct: true);
      }
      expect(wide.width, 12);
    });

    test('ends after eight turns', () {
      final s = SpanStaircase();
      while (s.reversals.length < 8) {
        s
          ..answer(correct: true)
          ..answer(correct: true)
          ..answer(correct: false);
      }
      expect(s.done, isTrue);
    });

    test('ends after 40 answers at the latest', () {
      final s = SpanStaircase();
      for (var i = 0; i < SpanStaircase.maxTrials; i++) {
        expect(s.done, isFalse);
        s.answer(correct: true);
      }
      expect(s.done, isTrue);
    });

    test('the result is the mean of the last six turns', () {
      final s = SpanStaircase();
      expect(s.result, 9);
      // Seen right up to 15 characters, wrong beyond.
      while (!s.done) {
        s.answer(correct: s.width <= 15);
      }
      expect(s.result, inInclusiveRange(15, 17));
      final last = s.reversals.sublist(s.reversals.length - 6);
      expect(s.result, (last.reduce((a, b) => a + b) / 6).round());
    });

    test('finds different spans for different readers', () {
      for (final span in [7, 12, 20, 28]) {
        final s = SpanStaircase();
        while (!s.done) {
          s.answer(correct: s.width <= span);
        }
        expect(s.result, inInclusiveRange(span - 1, span + 2));
      }
    });
  });

  group('spanTrial', () {
    test('shows words exactly as wide as asked', () {
      final random = Random(1);
      for (var width = 5; width <= 40; width++) {
        for (var i = 0; i < 20; i++) {
          final trial = spanTrial(random, spanWordsDe, width);
          expect(trial.target.length, width, reason: trial.target);
        }
      }
    });

    test('offers four different answers of the same width', () {
      final random = Random(2);
      for (var width = 5; width <= 30; width++) {
        final trial = spanTrial(random, spanWordsEn, width);
        expect(trial.options, hasLength(4));
        expect(trial.options.toSet(), hasLength(4));
        expect(trial.options, contains(trial.target));
        for (final o in trial.options) {
          expect(o.length, width);
        }
      }
    });

    test('wrong answers differ only in the first or the last word', () {
      final random = Random(3);
      for (var i = 0; i < 50; i++) {
        final trial = spanTrial(random, spanWordsDe, 20);
        final target = trial.target.split(' ');
        for (final o in trial.options.where((o) => o != trial.target)) {
          final words = o.split(' ');
          expect(words, hasLength(target.length));
          final changed = [
            for (var j = 0; j < words.length; j++)
              if (words[j] != target[j]) j,
          ];
          expect(changed, hasLength(1));
          expect(changed.single, anyOf(0, target.length - 1));
        }
      }
    });

    test('the same seed gives the same trial', () {
      final a = spanTrial(Random(7), spanWordsDe, 14);
      final b = spanTrial(Random(7), spanWordsDe, 14);
      expect(a.target, b.target);
      expect(a.options, b.options);
    });
  });

  test('only 85 percent of the measured span is used for reading', () {
    expect(readingSpanFromMeasured(20), 17);
    expect(readingSpanFromMeasured(9), 8);
    expect(readingSpanFromMeasured(5), SpanStaircase.minWidth);
  });
}
