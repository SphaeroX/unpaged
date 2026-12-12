// HTML fixtures are split into adjacent strings at tag boundaries, where
// no whitespace belongs.
// ignore_for_file: missing_whitespace_between_adjacent_strings

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:unpaged/features/ebook/domain/ebook_document.dart';
import 'package:unpaged/features/ebook/domain/mobi_parser.dart';
import 'package:unpaged/features/markdown/domain/markdown_document.dart';

import '../../helpers/ebook_files.dart';
import '../../helpers/mobi_builder.dart';

void main() {
  group('MOBI 6', () {
    test('title and author from EXTH, text from the records', () {
      final doc = parseMobi(
        mobi6(
          '<html><head><guide></guide></head><body>'
          '<h2>Start</h2><p>Some <i>text</i>.</p><mbp:pagebreak/>'
          '<p>${'Long. ' * 1000}</p></body></html>',
          exth: {
            100: ['Ada Lovelace', 'Charles Babbage'],
            503: ['Real Title'],
          },
        ),
      );
      expect(doc.title, 'Real Title');
      expect(doc.author, 'Ada Lovelace, Charles Babbage');
      expect(doc.blocks.take(2).map((b) => b.text), ['Start', 'Some text.']);
      expect(doc.blocks[1].inlines[1], const MdInline('text', italic: true));
      // Text spread over several records.
      expect(doc.blocks[2].text, startsWith('Long. Long.'));
      expect(doc.blocks[2].text.length, greaterThan(5000));
    });

    test('without EXTH the full name is the title', () {
      final doc = parseMobi(mobi6('<p>x</p>'));
      expect(doc.title, 'Full Name');
      expect(doc.author, isNull);
    });

    test('PalmDOC compression and trailing entries', () {
      final doc = parseMobi(
        mobi6(
          '<p>Grüße ${'aus Köln ' * 600}</p>',
          compression: 2,
          extraFlags: 0x2,
          trailer: [0x55, ...backwardInt(2)],
        ),
      );
      expect(doc.blocks.single.text, startsWith('Grüße aus Köln aus Köln'));
      expect(doc.blocks.single.text, endsWith('aus Köln'));
    });

    test('Windows-1252 text', () {
      final doc = parseMobi(
        mobi6(
          '<p>Café \u0080</p>'.replaceAll('\u0080', '\u0080'),
          encoding: 1252,
        ),
      );
      // 0x80 is the euro sign in Windows-1252.
      expect(doc.blocks.single.text, 'Café €');
    });

    test('filepos links jump to the position they name', () {
      const before = '<p>Go <a filepos=0000000000>there</a></p><p>Filler</p>';
      const target = before.length;
      final html =
          '<p>Go <a filepos=${target.toString().padLeft(10, '0')}>there</a></p>'
          '<p>Filler</p><p>Target</p>';
      final doc = parseMobi(mobi6(html));
      final link = doc.blocks.first.inlines.last.link!;
      expect(doc.blocks[doc.indexOfLink(link)!].text, 'Target');
    });

    test('pictures by record index', () {
      final doc = parseMobi(
        mobi6(
          '<p>a</p><img recindex="00002" alt="Two"/><img recindex="00009"/>',
          images: [
            Uint8List.fromList([1, 2, 3]),
            tinyPng,
          ],
        ),
      );
      final image = doc.blocks.singleWhere(
        (b) => b.kind == EbookBlockKind.image,
      );
      expect(image.text, 'Two');
      expect(doc.images[image.image], tinyPng);
    });

    test('the cover named in EXTH comes first, unless the text shows it', () {
      final doc = parseMobi(
        mobi6(
          '<p>Text</p><img recindex="00001"/>',
          images: [tinyPng, tinyPng],
          exth: {
            201: [1], // second picture
          },
        ),
      );
      expect(doc.blocks.map((b) => (b.kind, b.image)), [
        (EbookBlockKind.image, 'img2'),
        (EbookBlockKind.paragraph, null),
        (EbookBlockKind.image, 'img1'),
      ]);
      expect(
        parseMobi(
          mobi6(
            '<p>Text</p><img recindex="00001"/>',
            images: [tinyPng],
            exth: {
              201: [0],
            },
          ),
        ).blocks.map((b) => b.kind),
        [EbookBlockKind.paragraph, EbookBlockKind.image],
      );
    });

    test('table of contents from the NCX index', () {
      const html = '<h1>One</h1><p>a</p><h1>Two</h1><p>b</p>';
      final two = html.indexOf('<h1>Two');
      final labels = ['One', 'Two'];
      final offsets = cncxOffsets(labels);
      final doc = parseMobi(
        mobi6(
          html,
          ncxTags: ncxTags,
          ncxLabels: labels,
          ncxEntries: [
            (
              '0',
              {
                1: [0],
                2: [two],
                3: [offsets[0]],
                4: [0],
              },
            ),
            (
              '1',
              {
                1: [two],
                2: [10],
                3: [offsets[1]],
                4: [1],
              },
            ),
          ],
        ),
      );
      expect(doc.toc, const [TocEntry('One', 0), TocEntry('Two', 2, depth: 1)]);
    });

    test('copy-protected files are refused as such', () {
      expect(
        () => parseMobi(mobi6('<p>x</p>', encryption: 2)),
        throwsA(
          isA<EbookFormatException>().having((e) => e.drm, 'drm', isTrue),
        ),
      );
    });

    test('other files are refused', () {
      expect(
        () => parseMobi(Uint8List.fromList(List.filled(100, 65))),
        throwsA(isA<EbookFormatException>()),
      );
    });
  });

  group('KF8 (AZW3)', () {
    Uint8List book({
      List<(String, Map<int, List<int>>)> ncx = const [],
      List<String> labels = const [],
    }) => kf8(
      [
        (
          '<html><head></head><body><div aid="0">@@</div></body></html>',
          '<h1>First</h1><p class="k">Hello <a href="kindle:pos:fid:0001:off:0000000000">next</a></p>'
              '<img src="kindle:embed:0001?mime=image/png" alt="Pic"/>',
        ),
        (
          '<html><head></head><body><div aid="1">@@</div></body></html>',
          '<p>World</p>',
        ),
      ],
      css: '.k { font-style: italic }',
      images: [tinyPng],
      ncxEntries: ncx,
      ncxLabels: labels,
      exth: {
        100: ['Author'],
        503: ['KF8 Book'],
      },
    );

    test('files are put together from skeletons and fragments', () {
      final doc = parseMobi(book());
      expect(doc.title, 'KF8 Book');
      expect(doc.blocks.map((b) => (b.kind, b.text)), [
        (EbookBlockKind.heading, 'First'),
        (EbookBlockKind.paragraph, 'Hello next'),
        (EbookBlockKind.image, 'Pic'),
        (EbookBlockKind.paragraph, 'World'),
      ]);
      // The style sheet of the second flow applies.
      expect(
        doc.blocks[1].inlines.first,
        const MdInline('Hello ', italic: true),
      );
      expect(doc.images[doc.blocks[2].image], tinyPng);
    });

    test('kindle:pos links jump into the right file', () {
      final doc = parseMobi(book());
      final link = doc.blocks[1].inlines.last.link!;
      expect(doc.blocks[doc.indexOfLink(link)!].text, 'World');
    });

    test('table of contents from the NCX with position fids', () {
      final labels = ['First', 'World'];
      final offsets = cncxOffsets(labels);
      final doc = parseMobi(
        book(
          labels: labels,
          ncx: [
            (
              '0',
              {
                3: [offsets[0]],
                4: [0],
                6: [0, 0],
              },
            ),
            (
              '1',
              {
                3: [offsets[1]],
                4: [0],
                6: [1, 0],
              },
            ),
          ],
        ),
      );
      expect(doc.toc, const [TocEntry('First', 0), TocEntry('World', 3)]);
    });
  });
}
