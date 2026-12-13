import 'package:flutter_test/flutter_test.dart';
import 'package:unpaged/features/rsvp/domain/rsvp.dart';

/// The groups of [text] as strings, for readable expectations.
List<String> groupsOf(
  String text, {
  required int maxChars,
  List<int>? blocks,
  int maxWords = rsvpMaxGroupWords,
}) {
  final words = text.split(' ');
  return [
    for (final g in rsvpGroups(
      words,
      blocks: blocks,
      maxChars: maxChars,
      maxWords: maxWords,
    ))
      words.sublist(g.start, g.end).join(' '),
  ];
}

void main() {
  group('rsvpGroups', () {
    test('no words give no groups', () {
      expect(rsvpGroups(const [], maxChars: 20), isEmpty);
    });

    test('short words share a group as long as they fit', () {
      expect(groupsOf('es war so kalt dort oben', maxChars: 11), [
        'es war so',
        'kalt dort',
        'oben',
      ]);
    });

    test('the width counts the spaces between the words', () {
      // "ab cd" is 5 characters, "ab cd ef" 8.
      expect(groupsOf('ab cd ef', maxChars: 7), ['ab cd', 'ef']);
      expect(groupsOf('ab cd ef', maxChars: 8), ['ab cd ef']);
    });

    test('a word wider than the span stands alone', () {
      expect(groupsOf('ja Donaudampfschifffahrt ok', maxChars: 10), [
        'ja',
        'Donaudampfschifffahrt',
        'ok',
      ]);
      expect(groupsOf('lang lang', maxChars: 2), ['lang', 'lang']);
    });

    test('a group never runs past the end of a sentence', () {
      expect(groupsOf('Es regnet. Wir gehen.', maxChars: 40), [
        'Es regnet.',
        'Wir gehen.',
      ]);
    });

    test('a group ends after a comma, semicolon, colon or dash', () {
      expect(groupsOf('Ja, wir kommen; bald: heute – sicher', maxChars: 40), [
        'Ja,',
        'wir kommen;',
        'bald:',
        'heute –',
        'sicher',
      ]);
    });

    test('a group never runs past the end of a paragraph', () {
      expect(
        groupsOf('kurz hier dann da', maxChars: 40, blocks: [0, 0, 1, 1]),
        ['kurz hier', 'dann da'],
      );
    });

    test('at most four words go into one group', () {
      expect(groupsOf('a b c d e f', maxChars: 40), ['a b c d', 'e f']);
      expect(groupsOf('a b c d e f', maxChars: 40, maxWords: 2), [
        'a b',
        'c d',
        'e f',
      ]);
    });

    test('a group does not end on an article or preposition', () {
      // "Er sah den" would fit, but "den" belongs to "Hund".
      expect(groupsOf('Er sah den Hund', maxChars: 10), ['Er sah', 'den Hund']);
      expect(groupsOf('She went to the market', maxChars: 13), [
        'She went',
        'to the market',
      ]);
    });

    test('a group of only function words is kept', () {
      expect(groupsOf('in der Schweiz', maxChars: 6), ['in der', 'Schweiz']);
    });

    test('every word belongs to exactly one group, in order', () {
      const text =
          'Am Anfang war das Wort, und das Wort war bei Gott. '
          'Dasselbe war im Anfang bei Gott.';
      final words = text.split(' ');
      final groups = rsvpGroups(words, maxChars: 14);
      var next = 0;
      for (final g in groups) {
        expect(g.start, next);
        expect(g.end, greaterThan(g.start));
        next = g.end;
      }
      expect(next, words.length);
    });
  });

  group('rsvpGroupDelay', () {
    test('a group of one word lasts as long as that word', () {
      for (final word in ['Haus', 'Haus.', 'Haus,', 'Donaudampfschiff']) {
        expect(rsvpGroupDelay([word], wpm: 300), rsvpDelay(word, wpm: 300));
      }
      expect(
        rsvpGroupDelay(['Ende'], wpm: 300, paragraphEnd: true),
        rsvpDelay('Ende', wpm: 300, paragraphEnd: true),
      );
    });

    test('a group lasts as long as its words one after another', () {
      expect(
        rsvpGroupDelay(['es', 'war', 'kalt'], wpm: 300),
        const Duration(milliseconds: 600),
      );
    });

    test('only the last word decides the pause after the group', () {
      expect(
        rsvpGroupDelay(['es', 'war.'], wpm: 300),
        const Duration(milliseconds: 800),
      );
      expect(
        rsvpGroupDelay(['es', 'war'], wpm: 300, paragraphEnd: true),
        const Duration(milliseconds: 1200),
      );
    });

    test('long words in a group still count longer', () {
      expect(
        rsvpGroupDelay(['ein', 'Wörterbuch'], wpm: 300),
        const Duration(milliseconds: 460),
      );
    });
  });

  group('rsvpAnchorIndex', () {
    test('a single word is anchored at its optimal recognition point', () {
      for (final word in ['a', 'Haus', 'Fenster', '„Donaudampfschiff“']) {
        expect(rsvpAnchorIndex(word), orpIndex(word));
      }
    });

    test('a group is anchored about a third of the way in', () {
      // 0.35 × 10 = 3.5 → index 4 ("a" of "war").
      expect(rsvpAnchorIndex('es war so k'), 4);
    });

    test('the anchor of a group can sit elsewhere, within 30 to 50 %', () {
      const text = 'es war so';
      // 0.5 × 8 = 4 → "a"; the default 0.35 gives 3 → "w".
      expect(rsvpAnchorIndex(text), 3);
      expect(rsvpAnchorIndex(text, groupRatio: 0.5), 4);
      expect(rsvpAnchorIndex(text, groupRatio: 0.9), 4);
      expect(rsvpAnchorIndex(text, groupRatio: 0), 3);
      expect(rsvpAnchorIndex('Fenster', groupRatio: 0.5), orpIndex('Fenster'));
    });

    test('a group is never anchored on a space or a mark', () {
      // 0.35 × 7 ≈ 2: the space; the next letter is taken.
      expect(rsvpAnchorIndex('ab cdefg'), 3);
      expect(rsvpAnchorIndex('ab, cd ef'), 4);
    });
  });
}
