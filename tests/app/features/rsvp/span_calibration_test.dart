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

    // Changed with the user's approval (2026-12-13): the answers now form
    // a 2×2 scheme, so one wrong answer differs in both edge words. The
    // aim stays: only who saw the edges picks right.
    test('wrong answers change the first word, the last word or both', () {
      final random = Random(3);
      for (var i = 0; i < 50; i++) {
        final trial = spanTrial(random, spanWordsDe, 20);
        final target = trial.target.split(' ');
        final changes = <String>{};
        for (final o in trial.options.where((o) => o != trial.target)) {
          final words = o.split(' ');
          expect(words, hasLength(target.length));
          final changed = [
            for (var j = 0; j < words.length; j++)
              if (words[j] != target[j]) j,
          ];
          changes.add(changed.join(','));
        }
        expect(changes, {
          '0',
          '${target.length - 1}',
          '0,${target.length - 1}',
        });
      }
    });

    test('a group of one word offers three other words of its length', () {
      final trial = spanTrial(Random(4), spanWordsDe, 5);
      expect(trial.target.contains(' '), isFalse);
      expect(trial.options.toSet(), hasLength(4));
      for (final o in trial.options) {
        expect(o.length, 5);
      }
    });

    test('the same seed gives the same trial', () {
      final a = spanTrial(Random(7), spanWordsDe, 14);
      final b = spanTrial(Random(7), spanWordsDe, 14);
      expect(a.target, b.target);
      expect(a.options, b.options);
    });
  });

  group('spanAnswer', () {
    const trial = (
      target: 'ab cd ef',
      options: ['ab cd ef', 'xy cd ef', 'ab cd uv', 'xy cd uv'],
    );

    test('tells which edge was seen right', () {
      expect(spanAnswer(trial, 'ab cd ef'), (left: true, right: true));
      expect(spanAnswer(trial, 'xy cd ef'), (left: false, right: true));
      expect(spanAnswer(trial, 'ab cd uv'), (left: true, right: false));
      expect(spanAnswer(trial, 'xy cd uv'), (left: false, right: false));
    });

    test('a single word is right or wrong on both sides', () {
      const one = (target: 'Haus', options: ['Haus', 'Maus', 'Baum', 'Dorf']);
      expect(spanAnswer(one, 'Haus'), (left: true, right: true));
      expect(spanAnswer(one, 'Maus'), (left: false, right: false));
    });
  });

  group('spanAnchorRatio', () {
    test('stays put with few errors or errors on both sides', () {
      expect(spanAnchorRatio(leftErrors: 3, rightErrors: 0, base: 0.35), 0.35);
      expect(spanAnchorRatio(leftErrors: 5, rightErrors: 4, base: 0.35), 0.35);
    });

    test('moves 5 points towards the weaker side', () {
      // More misses on the left: less text left of the anchor.
      expect(
        spanAnchorRatio(leftErrors: 6, rightErrors: 2, base: 0.35),
        closeTo(0.30, 1e-9),
      );
      expect(
        spanAnchorRatio(leftErrors: 1, rightErrors: 6, base: 0.35),
        closeTo(0.40, 1e-9),
      );
    });

    test('stays within 30 to 50 %', () {
      expect(spanAnchorRatio(leftErrors: 8, rightErrors: 0, base: 0.30), 0.30);
      expect(spanAnchorRatio(leftErrors: 0, rightErrors: 8, base: 0.50), 0.50);
    });
  });

  test('only 85 percent of the measured span is used for reading', () {
    expect(readingSpanFromMeasured(20), 17);
    expect(readingSpanFromMeasured(9), 8);
    expect(readingSpanFromMeasured(5), SpanStaircase.minWidth);
  });
}
