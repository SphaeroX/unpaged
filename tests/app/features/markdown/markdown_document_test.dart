import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:unpaged/features/markdown/domain/markdown_document.dart';

void main() {
  group('blocks', () {
    test('headings carry their level and a GitHub-style anchor', () {
      final doc = parseMarkdown('# Über **uns**!\n\n### Step 2: Go\n');

      final first = doc.blocks[0] as MdHeading;
      expect(first.level, 1);
      expect(first.inlines, const [
        MdInline('Über '),
        MdInline('uns', bold: true),
        MdInline('!'),
      ]);
      expect(first.anchor, 'über-uns');
      final second = doc.blocks[1] as MdHeading;
      expect(second.level, 3);
      expect(second.anchor, 'step-2-go');
    });

    test('equal headings get numbered anchors', () {
      final doc = parseMarkdown('# Usage\n\n# Usage\n');

      expect((doc.blocks[0] as MdHeading).anchor, 'usage');
      expect((doc.blocks[1] as MdHeading).anchor, 'usage-1');
      expect(doc.indexOfAnchor('#usage-1'), 1);
      expect(doc.indexOfAnchor('usage'), 0);
      expect(doc.indexOfAnchor('#missing'), isNull);
    });

    test('a paragraph joins soft line breaks and keeps hard ones', () {
      final doc = parseMarkdown('one\ntwo  \nthree<br>four\n');

      expect((doc.blocks.single as MdParagraph).inlines, const [
        MdInline('one two\nthree\nfour'),
      ]);
    });

    test('fenced and indented code keep their text and language', () {
      final doc = parseMarkdown(
        '```dart\nvoid main() {\n  print("<b>");\n}\n```\n\n    plain\n',
      );

      final fenced = doc.blocks[0] as MdCodeBlock;
      expect(fenced.language, 'dart');
      expect(fenced.code, 'void main() {\n  print("<b>");\n}');
      final indented = doc.blocks[1] as MdCodeBlock;
      expect(indented.language, isNull);
      expect(indented.code, 'plain');
    });

    test('lists nest and know their numbering', () {
      final doc = parseMarkdown(
        '- a\n- b\n  1. x\n  2. y\n\n3. three\n4. four\n',
      );

      final bullets = doc.blocks[0] as MdList;
      expect(bullets.ordered, isFalse);
      expect(bullets.items, hasLength(2));
      expect(blockText(bullets.items[0].blocks.single), 'a');
      final nested = bullets.items[1].blocks[1] as MdList;
      expect(nested.ordered, isTrue);
      expect(nested.start, 1);
      expect(nested.items, hasLength(2));
      final numbered = doc.blocks[1] as MdList;
      expect(numbered.ordered, isTrue);
      expect(numbered.start, 3);
    });

    test('task list items know whether they are checked', () {
      final doc = parseMarkdown('- [ ] open\n- [x] done\n- plain\n');

      final items = (doc.blocks.single as MdList).items;
      expect(items.map((i) => i.checked), [false, true, null]);
      expect(blockText(items[0].blocks.single), 'open');
      expect(blockText(items[1].blocks.single), 'done');
    });

    test('block quotes contain blocks; alerts carry their label', () {
      final doc = parseMarkdown(
        '> quoted\n> > inner\n\n> [!WARNING]\n> Careful.\n',
      );

      final quote = doc.blocks[0] as MdQuote;
      expect(quote.label, isNull);
      expect(blockText(quote.blocks[0]), 'quoted');
      expect(quote.blocks[1], isA<MdQuote>());
      final alert = doc.blocks[1] as MdQuote;
      expect(alert.label, 'Warning');
      expect(blockText(alert.blocks.single), 'Careful.');
    });

    test('tables have a header, rows and column alignment', () {
      final doc = parseMarkdown(
        '| Name | Count |\n|:-----|------:|\n| a | **1** |\n| b | 2 |\n',
      );

      final table = doc.blocks.single as MdTable;
      expect(table.header.map((c) => c.inlines.single.text), ['Name', 'Count']);
      expect(table.header.map((c) => c.align), [MdAlign.left, MdAlign.right]);
      expect(table.rows, hasLength(2));
      expect(table.rows[0][1].inlines, const [MdInline('1', bold: true)]);
      expect(table.rows[1][1].align, MdAlign.right);
    });

    test('a line of dashes is a rule', () {
      final doc = parseMarkdown('a\n\n---\n\nb\n');

      expect(doc.blocks[1], isA<MdRule>());
    });

    test('front matter at the top is not shown', () {
      final doc = parseMarkdown(
        '---\ntitle: Notes\ntags: [a]\n---\n\n# Notes\n',
      );

      expect(doc.blocks.single, isA<MdHeading>());
    });

    test('HTML blocks show their text without tags or comments', () {
      final doc = parseMarkdown(
        '<div align="center">\n  <b>Hello</b> &amp; welcome\n</div>\n\n'
        '<!-- hidden -->\n\ntext\n',
      );

      expect(doc.blocks.map(blockText), ['Hello & welcome', 'text']);
    });

    test('footnotes end up in a numbered list that their mark links to', () {
      final doc = parseMarkdown('Claim[^a].\n\n[^a]: The source.\n');

      final paragraph = doc.blocks[0] as MdParagraph;
      expect(paragraph.inlines[1], const MdInline('[1]', link: '#fn-a'));
      final notes = doc.blocks.last as MdList;
      expect(notes.ordered, isTrue);
      expect(blockText(notes), 'The source.');
      expect(doc.indexOfAnchor('#fn-a'), doc.blocks.length - 1);
    });
  });

  group('inline', () {
    List<MdInline> inlines(String source) =>
        (parseMarkdown(source).blocks.single as MdParagraph).inlines;

    test('emphasis, strong, strike and code become flags', () {
      expect(inlines('a *i* **b** ***bi*** ~~s~~ `c`'), const [
        MdInline('a '),
        MdInline('i', italic: true),
        MdInline(' '),
        MdInline('b', bold: true),
        MdInline(' '),
        MdInline('bi', bold: true, italic: true),
        MdInline(' '),
        MdInline('s', strike: true),
        MdInline(' '),
        MdInline('c', code: true),
      ]);
    });

    test('links keep their target, also around formatted text', () {
      expect(
        inlines('[go **now**](https://example.com) or <https://a.b>'),
        const [
          MdInline('go ', link: 'https://example.com'),
          MdInline('now', bold: true, link: 'https://example.com'),
          MdInline(' or '),
          MdInline('https://a.b', link: 'https://a.b'),
        ],
      );
    });

    test('images are kept as their description', () {
      expect(inlines('See ![a diagram](pic.png).'), const [
        MdInline('See '),
        MdInline('a diagram', image: true),
        MdInline('.'),
      ]);
    });

    test('inline HTML tags vanish, entities and escaped brackets stay', () {
      expect(inlines(r'<kbd>Ctrl</kbd> &copy; &lt;div&gt; \<b\>'), const [
        MdInline('Ctrl © <div> <b>'),
      ]);
    });
  });

  test('blockText gives the readable text of nested blocks', () {
    final doc = parseMarkdown(
      '- one **two**\n  - three\n\n| a | b |\n|---|---|\n| c | d |\n',
    );

    expect(blockText(doc.blocks[0]), 'one two\nthree');
    expect(blockText(doc.blocks[1]), 'a b\nc d');
  });

  group('decodeMarkdown', () {
    test('reads UTF-8 and drops a byte order mark', () {
      expect(decodeMarkdown([0xEF, 0xBB, 0xBF, ...utf8.encode('# Ä')]), '# Ä');
    });

    test('falls back to Latin-1 for other encodings', () {
      expect(decodeMarkdown([0x23, 0x20, 0xC4]), '# Ä');
    });
  });
}
