import 'package:flutter_test/flutter_test.dart';
import 'package:unpaged/features/rsvp/domain/rsvp.dart';

void main() {
  group('rsvpWords', () {
    test('splits all texts on whitespace, in order', () {
      expect(rsvpWords(['Ein  kurzer\nSatz.', '', '  Noch einer ']), [
        'Ein',
        'kurzer',
        'Satz.',
        'Noch',
        'einer',
      ]);
    });

    test('no text gives no words', () {
      expect(rsvpWords(['   ', '']), isEmpty);
    });
  });

  group('rsvpPassageWords', () {
    test('knows for each word the block it comes from', () {
      final read = rsvpPassageWords([
        (block: 0, text: 'Intro'),
        (block: 2, text: 'The quick  fox.'),
      ]);

      expect(read.words, ['Intro', 'The', 'quick', 'fox.']);
      expect(read.blocks, [0, 2, 2, 2]);
    });
  });

  group('orpIndex', () {
    test('lies slightly left of the middle, growing with the length', () {
      expect(orpIndex('a'), 0);
      expect(orpIndex('an'), 1);
      expect(orpIndex('Haus'), 1);
      expect(orpIndex('Fenster'), 2);
      expect(orpIndex('Bibliothek'), 3);
      expect(orpIndex('Donaudampfschiff'), 4);
    });

    test('ignores punctuation around the word', () {
      expect(orpIndex('„Haus“,'), 2);
      expect(orpIndex('(Fenster).'), 3);
      expect(orpIndex('Wort.'), 1);
    });

    test('counts letters of any script and digits', () {
      expect(orpIndex('Größe'), 1);
      expect(orpIndex('2026'), 1);
    });

    test('a word without letters is anchored at its first character', () {
      expect(orpIndex('—'), 0);
      expect(orpIndex('...'), 0);
    });
  });

  group('rsvpDelay', () {
    test('a plain word lasts one beat of the reading speed', () {
      expect(rsvpDelay('Haus', wpm: 300), const Duration(milliseconds: 200));
      expect(rsvpDelay('Haus', wpm: 600), const Duration(milliseconds: 100));
    });

    test('the end of a sentence pauses twice as long', () {
      expect(rsvpDelay('Haus.', wpm: 300), const Duration(milliseconds: 400));
      expect(rsvpDelay('Haus?“', wpm: 300), const Duration(milliseconds: 400));
    });

    test('a comma or colon pauses one and a half beats', () {
      expect(rsvpDelay('Haus,', wpm: 300), const Duration(milliseconds: 300));
      expect(rsvpDelay('Haus:', wpm: 300), const Duration(milliseconds: 300));
    });

    test('long words stay a little longer', () {
      expect(
        rsvpDelay('Bibliothekar', wpm: 300),
        const Duration(milliseconds: 260),
      );
    });
  });
}
