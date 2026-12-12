// HTML fixtures are split into adjacent strings at tag boundaries, where
// no whitespace belongs.
// ignore_for_file: missing_whitespace_between_adjacent_strings
// ignore_for_file: no_adjacent_strings_in_list

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:unpaged/features/ebook/domain/ebook_document.dart';
import 'package:unpaged/features/ebook/domain/epub_parser.dart';
import 'package:unpaged/features/markdown/domain/markdown_document.dart';

import '../../helpers/ebook_files.dart';

void main() {
  test('reads title, authors and the chapters in spine order', () {
    final doc = parseEpub(
      simpleEpub(
        ['<h1>One</h1><p>First text.</p>', '<h1>Two</h1><p>Second.</p>'],
        metadata:
            '<dc:title>  The Book </dc:title>'
            '<dc:creator>Ada Lovelace</dc:creator>'
            '<dc:creator>Charles Babbage</dc:creator>',
      ),
    );
    expect(doc.title, 'The Book');
    expect(doc.author, 'Ada Lovelace, Charles Babbage');
    expect(doc.blocks.map((b) => b.text), [
      'One',
      'First text.',
      'Two',
      'Second.',
    ]);
    expect(doc.anchors['OEBPS/Text/ch2.xhtml'], 2);
  });

  test('a self-closed title in the head does not swallow the chapter', () {
    final doc = parseEpub(simpleEpub(['<p>Visible</p><div/><p>Too</p>']));
    expect(doc.blocks.map((b) => b.text), ['Visible', 'Too']);
  });

  test('table of contents from the EPUB 3 navigation document', () {
    final doc = parseEpub(
      simpleEpub(
        ['<h1>Intro</h1>', '<h1>Main</h1><p>x</p><h2 id="sub">Detail</h2>'],
        extra: {
          'nav.xhtml': xhtml('''
            <nav epub:type="landmarks"><ol><li><a href="Text/ch1.xhtml">Start</a></li></ol></nav>
            <nav epub:type="toc"><ol>
              <li><a href="Text/ch1.xhtml">Intro</a></li>
              <li><a href="Text/ch2.xhtml">Main <i>part</i></a>
                <ol><li><a href="Text/ch2.xhtml#sub">Detail</a></li></ol>
              </li>
              <li><span>Heading without link</span></li>
            </ol></nav>'''),
        },
        extraItems:
            '<item id="nav" href="nav.xhtml" properties="nav" '
            'media-type="application/xhtml+xml"/>',
      ),
    );
    expect(doc.toc, const [
      TocEntry('Intro', 0),
      TocEntry('Main part', 1),
      TocEntry('Detail', 3, depth: 1),
    ]);
    expect(doc.sectionTitle(2), 'Main part');
  });

  test('table of contents from the EPUB 2 NCX', () {
    final doc = parseEpub(
      simpleEpub(
        ['<p>a</p>', '<p>b</p><p id="x">c</p>'],
        spineAttributes: 'toc="ncx"',
        extra: {
          'toc.ncx': '''
<?xml version="1.0"?>
<ncx xmlns="http://www.daisy.org/z3986/2005/ncx/" version="2005-1">
  <navMap>
    <navPoint id="p1"><navLabel><text>First</text></navLabel><content src="Text/ch1.xhtml"/>
      <navPoint id="p2"><navLabel><text>Inner</text></navLabel><content src="Text/ch2.xhtml#x"/></navPoint>
    </navPoint>
  </navMap>
</ncx>''',
        },
        extraItems: '<item id="ncx" href="toc.ncx" media-type="application/x-dtbncx+xml"/>',
      ),
    );
    expect(doc.toc, const [
      TocEntry('First', 0),
      TocEntry('Inner', 2, depth: 1),
    ]);
  });

  test('without a table of contents the headings form one', () {
    final doc = parseEpub(
      simpleEpub(['<h1>A</h1><p>t</p><h2>B</h2><h4>too deep</h4>']),
    );
    expect(doc.toc, const [TocEntry('A', 0), TocEntry('B', 2, depth: 1)]);
  });

  test('pictures are taken from the book, paths relative to the chapter', () {
    final doc = parseEpub(
      simpleEpub(
        [
          '<p><img src="../Images/a%20b.png" alt="Pic"/></p>'
              '<img src="../Images/missing.png" alt="Lost"/>'
              '<svg xmlns:xlink="http://www.w3.org/1999/xlink">'
              '<image xlink:href="../Images/a%20b.png"/></svg>',
        ],
        extra: {'Images/a b.png': tinyPng, 'Images/unused.png': tinyPng},
      ),
    );
    expect(doc.blocks.map((b) => (b.kind, b.image, b.text)), [
      (EbookBlockKind.image, 'OEBPS/Images/a b.png', 'Pic'),
      (EbookBlockKind.paragraph, null, 'Lost'),
      (EbookBlockKind.image, 'OEBPS/Images/a b.png', ''),
    ]);
    // Only pictures that are shown are kept.
    expect(doc.images.keys, ['OEBPS/Images/a b.png']);
    expect(doc.images.values.single, tinyPng);
  });

  test('links inside the book point to blocks; web links stay', () {
    final doc = parseEpub(
      simpleEpub([
        '<p>See <a href="ch2.xhtml#n1">note</a>, <a href="#top">top</a> and '
            '<a href="https://example.org/">site</a>.</p>',
        '<p>x</p><p id="n1">Note</p>',
      ]),
    );
    final links = doc.blocks.first.inlines
        .map((i) => i.link)
        .whereType<String>()
        .toList();
    expect(links, [
      '#OEBPS/Text/ch2.xhtml#n1',
      '#OEBPS/Text/ch1.xhtml#top',
      'https://example.org/',
    ]);
    expect(doc.indexOfLink(links.first), 2);
    // Unknown ids fall back to the start of their chapter.
    expect(doc.indexOfLink(links[1]), 0);
  });

  test('class styles of the book’s style sheets are applied', () {
    final doc = parseEpub(
      simpleEpub(
        ['<p class="c">Title</p><p>A <span class="k">word</span></p>'],
        extra: {
          'Styles/s.css': '.c { text-align: center } .k {font-style:italic}',
        },
        extraItems:
            '<item id="css" href="Styles/s.css" media-type="text/css"/>',
      ),
    );
    expect(doc.blocks.first.center, isTrue);
    expect(doc.blocks.last.inlines.last, const MdInline('word', italic: true));
  });

  test('files that are not EPUBs are refused', () {
    expect(
      () => parseEpub(Uint8List.fromList(utf8.encode('just text'))),
      throwsA(isA<EbookFormatException>()),
    );
    expect(
      () => parseEpub(buildZip({'mimetype': 'application/epub+zip'})),
      throwsA(isA<EbookFormatException>()),
    );
  });

  test(
    'copy-protected books are refused as such; obfuscated fonts are fine',
    () {
      String encryption(String uri) =>
          '''
<encryption xmlns="urn:oasis:names:tc:opendocument:xmlns:container"
            xmlns:enc="http://www.w3.org/2001/04/xmlenc#">
          <enc:EncryptedData>
            <enc:EncryptionMethod Algorithm="$uri"/>
            <enc:CipherData><enc:CipherReference URI="OEBPS/Text/ch1.xhtml"/></enc:CipherData>
          </enc:EncryptedData></encryption>''';
      Uint8List withEncryption(String algorithm) {
        final epub = simpleEpub(['<p>x</p>']);
        return buildZip({
          ...unzip(epub),
          'META-INF/encryption.xml': encryption(algorithm),
        });
      }

      expect(
        () => parseEpub(
          withEncryption('http://www.w3.org/2001/04/xmlenc#aes128-cbc'),
        ),
        throwsA(
          isA<EbookFormatException>().having((e) => e.drm, 'drm', isTrue),
        ),
      );
      expect(
        parseEpub(withEncryption('http://www.idpf.org/2008/embedding')).blocks,
        hasLength(1),
      );
    },
  );
}
