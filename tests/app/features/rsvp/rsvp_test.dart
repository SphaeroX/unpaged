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
      expect(read.starts, [0, 0, 4, 11]);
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

    test('the end of a paragraph pauses three beats', () {
      expect(
        rsvpDelay('Haus.', wpm: 300, paragraphEnd: true),
        const Duration(milliseconds: 600),
      );
      expect(
        rsvpDelay('Haus', wpm: 300, paragraphEnd: true),
        const Duration(milliseconds: 600),
      );
    });

    test('the pause scale stretches or shrinks only the extra time', () {
      expect(
        rsvpDelay('Haus.', wpm: 300, pauseScale: 0.5),
        const Duration(milliseconds: 300),
      );
      expect(
        rsvpDelay('Haus.', wpm: 300, pauseScale: 1.5),
        const Duration(milliseconds: 500),
      );
      expect(
        rsvpDelay('Ende', wpm: 300, paragraphEnd: true, pauseScale: 0.5),
        const Duration(milliseconds: 400),
      );
      expect(
        rsvpDelay('Haus', wpm: 300, pauseScale: 1.5),
        const Duration(milliseconds: 200),
      );
      expect(
        rsvpGroupDelay(['es', 'war.'], wpm: 300, pauseScale: 1.5),
        const Duration(milliseconds: 1000),
      );
    });

    test('long words stay a little longer', () {
      expect(
        rsvpDelay('Bibliothekar', wpm: 300),
        const Duration(milliseconds: 260),
      );
    });
  });

  group('focus breaks', () {
    const due = rsvpFocusBreakEvery;
    const early = Duration(seconds: 59);

    test('come after about a minute of reading, at the end of a sentence', () {
      expect(rsvpFocusBreakDue(due, 'Haus.'), isTrue);
      expect(rsvpFocusBreakDue(early, 'Haus.'), isFalse);
    });

    test('never cut a sentence', () {
      expect(rsvpFocusBreakDue(due, 'Haus'), isFalse);
      expect(rsvpFocusBreakDue(due, 'Haus,'), isFalse);
    });

    test('may come at the end of a paragraph without a full stop', () {
      expect(rsvpFocusBreakDue(due, 'Kapitel', paragraphEnd: true), isTrue);
    });

    test('can come at another interval', () {
      const every = Duration(minutes: 2);
      expect(rsvpFocusBreakDue(due, 'Haus.', every: every), isFalse);
      expect(rsvpFocusBreakDue(every, 'Haus.', every: every), isTrue);
    });

    test('are short', () {
      expect(rsvpFocusBreakLength, const Duration(milliseconds: 2500));
    });
  });

  group('rsvpSentenceStart', () {
    const words = ['Es', 'regnet.', 'Wir', 'bleiben', 'hier.'];

    test('finds the first word of the sentence of a word', () {
      expect(rsvpSentenceStart(words, 4), 2);
      expect(rsvpSentenceStart(words, 2), 2);
      expect(rsvpSentenceStart(words, 1), 0);
    });

    test('looks back at most 40 words', () {
      final long = List.filled(100, 'wort');
      expect(rsvpSentenceStart(long, 99), 60);
    });
  });

  group('rsvpSentenceRange', () {
    const words = ['Kapitel', 'Es', 'regnet.', 'Wir', 'bleiben', 'hier.'];
    const blocks = [0, 1, 1, 1, 1, 1];

    test('spans the sentence of a word', () {
      expect(rsvpSentenceRange(words, blocks, 4), (3, 5));
      expect(rsvpSentenceRange(words, blocks, 2), (1, 2));
    });

    test('stays inside the block of the word', () {
      expect(rsvpSentenceRange(words, blocks, 0), (0, 0));
      expect(rsvpSentenceRange(words, blocks, 1), (1, 2));
    });

    test('without blocks only sentence ends count', () {
      expect(rsvpSentenceRange(words, null, 1), (0, 2));
    });
  });
}
