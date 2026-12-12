// HTML fixtures are split into adjacent strings at tag boundaries, where
// no whitespace belongs.
// ignore_for_file: missing_whitespace_between_adjacent_strings

import 'package:flutter_test/flutter_test.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html;
import 'package:unpaged/features/ebook/domain/css_styles.dart';
import 'package:unpaged/features/ebook/domain/ebook_document.dart';
import 'package:unpaged/features/ebook/domain/html_blocks.dart';
import 'package:unpaged/features/markdown/domain/markdown_document.dart';

/// Converts one chapter; anchors are collected into [anchors] if given.
List<EbookBlock> convert(
  String body, {
  Map<String, int>? anchors,
  CssStyles styles = CssStyles.none,
  String? Function(dom.Element)? link,
  String? Function(dom.Element)? image,
  String key = 'ch1.xhtml',
}) {
  final blocks = <EbookBlock>[];
  HtmlBlockConverter(
    blocks: blocks,
    anchors: anchors ?? {},
    styles: styles,
    resolveLink: link,
    resolveImage: image,
  ).addChapter(html.parse('<html><body>$body</body></html>'), key);
  return blocks;
}

void main() {
  test('paragraphs and headings, with blanks collapsed as in HTML', () {
    final blocks = convert('''
      <h1>  Chapter
        One </h1>
      <p>It was   a
         dark night.</p>
      <p>   </p>
      <h3>Part</h3>
    ''');
    expect(blocks.map((b) => (b.kind, b.level, b.text)), [
      (EbookBlockKind.heading, 1, 'Chapter One'),
      (EbookBlockKind.paragraph, 0, 'It was a dark night.'),
      (EbookBlockKind.heading, 3, 'Part'),
    ]);
  });

  test('inline formatting becomes runs', () {
    final blocks = convert(
      '<p>A <b>bold</b> and <i>slanted</i> <em>word</em>, '
      '<strike>gone</strike>, <tt>x = 1</tt> and <strong> spaced </strong>'
      ' text.</p>',
    );
    expect(blocks.single.inlines, const [
      MdInline('A '),
      MdInline('bold', bold: true),
      MdInline(' and '),
      MdInline('slanted', italic: true),
      MdInline(' '),
      MdInline('word', italic: true),
      MdInline(', '),
      MdInline('gone', strike: true),
      MdInline(', '),
      MdInline('x = 1', code: true),
      MdInline(' and '),
      MdInline('spaced ', bold: true),
      MdInline('text.'),
    ]);
  });

  test('a line break stays a line break', () {
    final blocks = convert('<p>Roses are red,<br/>  violets blue.</p>');
    expect(blocks.single.text, 'Roses are red,\nviolets blue.');
  });

  test('text directly in divs and the body forms paragraphs', () {
    final blocks = convert('Loose text<div>In a <span>div</span></div>tail');
    expect(blocks.map((b) => b.text), ['Loose text', 'In a div', 'tail']);
  });

  test('lists: one block per item, with depth and number', () {
    final blocks = convert('''
      <ol start="3"><li>Third</li><li>Fourth
        <ul><li>Inner</li></ul></li></ol>
    ''');
    expect(blocks.map((b) => (b.kind, b.indent, b.marker, b.text)), [
      (EbookBlockKind.listItem, 1, '3.', 'Third'),
      (EbookBlockKind.listItem, 1, '4.', 'Fourth'),
      (EbookBlockKind.listItem, 2, null, 'Inner'),
    ]);
  });

  test('more paragraphs in one list item continue without a marker', () {
    final blocks = convert('<ul><li><p>First</p><p>More</p></li></ul>');
    expect(blocks.map((b) => (b.marker, b.continued, b.text)), [
      (null, false, 'First'),
      (null, true, 'More'),
    ]);
  });

  test('quotes are marked with their depth', () {
    final blocks = convert(
      '<blockquote><p>Said</p><blockquote>Deeper</blockquote></blockquote>',
    );
    expect(blocks.map((b) => (b.quoteDepth, b.text)), [
      (1, 'Said'),
      (2, 'Deeper'),
    ]);
  });

  test('images are blocks of their own, text around them goes on', () {
    final blocks = convert(
      '<p>Before <img src="a.png" alt="A cat"/> after</p>'
      '<p><img src="missing.png" alt="Gone"/></p>',
      image: (e) => e.attributes['src'] == 'a.png' ? 'img/a.png' : null,
    );
    expect(blocks.map((b) => (b.kind, b.image, b.text)), [
      (EbookBlockKind.paragraph, null, 'Before'),
      (EbookBlockKind.image, 'img/a.png', 'A cat'),
      (EbookBlockKind.paragraph, null, 'after'),
      // An image that is not in the book shows its description.
      (EbookBlockKind.paragraph, null, 'Gone'),
    ]);
  });

  test('SVG cover pages show their image', () {
    final blocks = convert(
      '<svg><image width="600" xlink:href="cover.jpg"/></svg>',
      image: (e) => 'img/${imageSource(e)}',
    );
    expect(blocks.single.image, 'img/cover.jpg');
  });

  test('ids anywhere point to the block that holds them', () {
    final anchors = <String, int>{};
    convert(
      '<h2 id="top">Title</h2><p>One <a id="mid"/>two</p>'
      '<div id="wrap"><p>Three</p></div><span id="end"></span>',
      anchors: anchors,
    );
    expect(anchors, {
      'ch1.xhtml': 0,
      'ch1.xhtml#top': 0,
      'ch1.xhtml#mid': 1,
      'ch1.xhtml#wrap': 2,
      'ch1.xhtml#end': 3,
    });
  });

  test('links are resolved by the caller', () {
    final blocks = convert(
      '<p>See <a href="ch2.xhtml#n1">note</a> or <a href="x">this</a>.</p>',
      link: (a) => a.attributes['href'] == 'x' ? null : '#ch2.xhtml#n1',
    );
    expect(blocks.single.inlines, const [
      MdInline('See '),
      MdInline('note', link: '#ch2.xhtml#n1'),
      MdInline(' or this.'),
    ]);
  });

  test('styles of classes and style attributes are applied', () {
    final styles = CssStyles.parse('''
      .kursiv { font-style: italic }
      span.fett, .stark { font-weight: bold; }
      p.mitte { text-align: center }
      .weg { display: none }
    ''');
    final blocks = convert(
      '<p class="mitte">A <span class="kursiv">b</span> '
      '<span class="fett">c</span> <span style="font-weight:700">d</span>'
      '<span class="weg">hidden</span></p><div class="weg"><p>no</p></div>',
      styles: styles,
    );
    expect(blocks.single.center, isTrue);
    expect(blocks.single.inlines, const [
      MdInline('A '),
      MdInline('b', italic: true),
      MdInline(' '),
      MdInline('c', bold: true),
      MdInline(' '),
      MdInline('d', bold: true),
    ]);
  });

  test('code, tables and rules', () {
    final blocks = convert('''
      <pre>line 1
  line 2</pre>
      <hr/>
      <table><tr><th>A</th><th>B</th></tr><tr><td>1</td><td><i>2</i></td></tr></table>
    ''');
    expect(blocks.map((b) => b.kind), [
      EbookBlockKind.code,
      EbookBlockKind.rule,
      EbookBlockKind.table,
    ]);
    expect(blocks[0].code, 'line 1\n  line 2');
    final table = blocks[2].table!;
    expect(table.header.map((c) => c.inlines), [
      [const MdInline('A')],
      [const MdInline('B')],
    ]);
    expect(table.rows.single[1].inlines, [const MdInline('2', italic: true)]);
  });

  test('scripts, styles and the head are not content', () {
    final blocks = convert(
      '<style>p {}</style><script>var x;</script><p>Text</p>',
    );
    expect(blocks.map((b) => b.text), ['Text']);
  });
}
