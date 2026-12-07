import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:markdown/markdown.dart' as md;

/// A run of text with one formatting inside a paragraph, heading or cell.
@immutable
class MdInline {
  const new(
    this.text, {
    this.bold = false,
    this.italic = false,
    this.strike = false,
    this.code = false,
    this.image = false,
    this.link,
  });

  final String text;
  final bool bold;
  final bool italic;
  final bool strike;

  /// Inline code, shown in a monospaced font.
  final bool code;

  /// An image; [text] is its description. Images are never loaded.
  final bool image;

  /// Link target: a web address or `#anchor` inside the document.
  final String? link;

  MdInline withText(String text) => MdInline(
    text,
    bold: bold,
    italic: italic,
    strike: strike,
    code: code,
    image: image,
    link: link,
  );

  MdInline copyWith({
    bool? bold,
    bool? italic,
    bool? strike,
    bool? code,
    String? link,
  }) => MdInline(
    text,
    bold: bold ?? this.bold,
    italic: italic ?? this.italic,
    strike: strike ?? this.strike,
    code: code ?? this.code,
    image: image,
    link: link ?? this.link,
  );

  bool sameStyle(MdInline other) =>
      other.bold == bold &&
      other.italic == italic &&
      other.strike == strike &&
      other.code == code &&
      other.image == image &&
      other.link == link;

  @override
  bool operator ==(Object other) =>
      other is MdInline && other.text == text && sameStyle(other);

  @override
  int get hashCode =>
      Object.hash(text, bold, italic, strike, code, image, link);

  @override
  String toString() {
    final flags = [
      if (bold) 'bold',
      if (italic) 'italic',
      if (strike) 'strike',
      if (code) 'code',
      if (image) 'image',
      if (link != null) 'link: $link',
    ];
    return 'MdInline(${jsonEncode(text)}${flags.map((f) => ', $f').join()})';
  }
}

/// A block of a Markdown document.
@immutable
sealed class MdBlock {
  const new();
}

class MdHeading extends MdBlock {
  const new({required this.level, required this.inlines, required this.anchor});

  /// 1 (largest) to 6.
  final int level;
  final List<MdInline> inlines;

  /// Name for links like `#installation`, formed as on GitHub.
  final String anchor;
}

class MdParagraph extends MdBlock {
  const new(this.inlines);

  final List<MdInline> inlines;
}

class MdCodeBlock extends MdBlock {
  const new(this.code, {this.language});

  final String code;

  /// Language named after the opening fence, if any.
  final String? language;
}

class MdQuote extends MdBlock {
  const new(this.blocks, {this.label});

  final List<MdBlock> blocks;

  /// Title of an alert (`> [!NOTE]`), e.g. "Note"; `null` for a plain quote.
  final String? label;
}

class MdList extends MdBlock {
  const new(this.items, {this.ordered = false, this.start = 1});

  final List<MdListItem> items;
  final bool ordered;

  /// Number of the first item of an ordered list.
  final int start;
}

@immutable
class MdListItem {
  const new(this.blocks, {this.checked});

  final List<MdBlock> blocks;

  /// Task list item: done or not; `null` for an ordinary item.
  final bool? checked;
}

enum MdAlign { start, left, center, right }

@immutable
class MdCell {
  const new(this.inlines, {this.align = MdAlign.start});

  final List<MdInline> inlines;
  final MdAlign align;
}

class MdTable extends MdBlock {
  const new({required this.header, required this.rows});

  final List<MdCell> header;

  /// Every row has as many cells as [header].
  final List<List<MdCell>> rows;
}

class MdRule extends MdBlock {
  const new();
}

/// A parsed Markdown file: its top-level blocks in reading order.
@immutable
class MarkdownDocument {
  const new(this.blocks, {this.anchors = const {}});

  final List<MdBlock> blocks;

  /// Anchor name → index of the top-level block that holds it.
  final Map<String, int> anchors;

  /// Index of the block a link like `#usage` points to, if it exists.
  int? indexOfAnchor(String link) {
    var name = link.startsWith('#') ? link.substring(1) : link;
    if (!_brokenEscape.hasMatch(name)) {
      try {
        name = Uri.decodeComponent(name);
      } on FormatException {
        // Not valid UTF-8 behind the escapes; use the name as written.
      }
    }
    return anchors[name] ?? anchors[name.toLowerCase()];
  }
}

/// A `%` that does not start a percent escape.
final _brokenEscape = RegExp('%(?![0-9a-fA-F]{2})');

/// The text of a Markdown file: UTF-8 (a byte order mark is dropped), or
/// Latin-1 if the bytes are not valid UTF-8.
String decodeMarkdown(List<int> bytes) {
  final hasBom =
      bytes.length >= 3 &&
      bytes[0] == 0xEF &&
      bytes[1] == 0xBB &&
      bytes[2] == 0xBF;
  final content = hasBom ? bytes.sublist(3) : bytes;
  try {
    return utf8.decode(content);
  } on FormatException {
    return latin1.decode(content);
  }
}

/// The readable text of [block] without any formatting; nested blocks,
/// list items and table rows are separated by line breaks.
String blockText(MdBlock block) => switch (block) {
  MdHeading(:final inlines) || MdParagraph(:final inlines) => _text(inlines),
  MdCodeBlock(:final code) => code,
  MdQuote(:final blocks, :final label) => [
    ?label,
    ...blocks.map(blockText),
  ].join('\n'),
  MdList(:final items) => [
    for (final item in items) ...item.blocks.map(blockText),
  ].join('\n'),
  MdTable(:final header, :final rows) => [
    for (final row in [header, ...rows])
      row.map((c) => _text(c.inlines)).join(' '),
  ].join('\n'),
  MdRule() => '',
};

String _text(List<MdInline> inlines) => inlines.map((i) => i.text).join();

/// Parses Markdown (CommonMark with the GitHub extensions: tables, task
/// lists, strikethrough, autolinks, footnotes, alerts) into blocks.
MarkdownDocument parseMarkdown(String source) {
  final text = _withoutFrontMatter(source.replaceAll('\r\n', '\n'));
  final nodes = md.Document(
    blockSyntaxes: md.ExtensionSet.gitHubWeb.blockSyntaxes,
    inlineSyntaxes: [
      _RawHtmlSyntax(),
      md.StrikethroughSyntax(),
      md.EmojiSyntax(),
      md.AutolinkExtensionSyntax(),
    ],
    encodeHtml: false,
  ).parse(text);
  return _Converter().convert(nodes);
}

/// YAML front matter (`---` … `---` at the very top) is metadata for other
/// tools, not content.
final _frontMatter = RegExp(
  r'^---[ \t]*\n(?=[A-Za-z_][\w .-]*:)[\s\S]*?\n(?:---|\.\.\.)[ \t]*(?:\n|$)',
);

String _withoutFrontMatter(String text) {
  final start = text.startsWith('﻿') ? text.substring(1) : text;
  return start.replaceFirst(_frontMatter, '');
}

/// Marks inline HTML tags as such, so that they can be told apart from
/// text that only looks like a tag (`&lt;div&gt;`).
class _RawHtmlSyntax extends md.InlineHtmlSyntax {
  @override
  bool onMatch(md.InlineParser parser, Match match) {
    parser.addNode(md.Element.text(_htmlTag, match[0]!));
    return true;
  }
}

const _htmlTag = 'html';

final _lineBreakTag = RegExp(r'^<br\s*/?>$', caseSensitive: false);
final _htmlComment = RegExp(r'<!--[\s\S]*?-->');
final _anyTag = RegExp('</?[a-zA-Z][^>]*>');
final _whitespace = RegExp(r'\s+');
final _notInSlug = RegExp(r'[^\p{L}\p{N} _-]', unicode: true);

const _blockTags = {
  'h1',
  'h2',
  'h3',
  'h4',
  'h5',
  'h6',
  'p',
  'pre',
  'blockquote',
  'ul',
  'ol',
  'table',
  'hr',
  'div',
  'section',
};

const _htmlEntities = {
  '&amp;': '&',
  '&lt;': '<',
  '&gt;': '>',
  '&quot;': '"',
  '&#39;': "'",
  '&nbsp;': ' ',
};

/// Turns the syntax tree of `package:markdown` into [MdBlock]s.
class _Converter {
  final _anchors = <String, int>{};
  final _slugCount = <String, int>{};

  /// Index of the top-level block being converted.
  int _top = 0;

  MarkdownDocument convert(List<md.Node> nodes) {
    final blocks = <MdBlock>[];
    for (final node in nodes) {
      if (node is md.Element && node.tag == 'section') {
        // Footnotes, collected at the end by the parser.
        blocks.add(const MdRule());
      }
      _top = blocks.length;
      blocks.addAll(_blocks([node]));
    }
    return MarkdownDocument(
      List.unmodifiable(blocks),
      anchors: Map.unmodifiable(_anchors),
    );
  }

  /// Converts sibling nodes. Inline nodes between blocks (the text of a
  /// tight list item) are gathered into paragraphs if [inlineText] is set;
  /// otherwise bare text is an HTML block.
  List<MdBlock> _blocks(List<md.Node> nodes, {bool inlineText = false}) {
    final blocks = <MdBlock>[];
    final pending = <md.Node>[];
    void flush() {
      if (pending.isEmpty) return;
      final inlines = _inlines(pending);
      if (inlines.isNotEmpty) blocks.add(MdParagraph(inlines));
      pending.clear();
    }

    for (final node in nodes) {
      if (node is md.Element && _blockTags.contains(node.tag)) {
        flush();
        blocks.addAll(_block(node));
      } else if (inlineText) {
        pending.add(node);
      } else if (node is md.Text) {
        final text = _htmlText(node.text);
        if (text.isNotEmpty) blocks.add(MdParagraph([MdInline(text)]));
      } else {
        pending.add(node);
      }
    }
    flush();
    return blocks;
  }

  List<MdBlock> _block(md.Element e) {
    final children = e.children ?? const <md.Node>[];
    switch (e.tag) {
      case 'h1' || 'h2' || 'h3' || 'h4' || 'h5' || 'h6':
        final inlines = _inlines(children);
        final anchor = _slug(_text(inlines));
        _anchors.putIfAbsent(anchor, () => _top);
        return [
          MdHeading(
            level: int.parse(e.tag.substring(1)),
            inlines: inlines,
            anchor: anchor,
          ),
        ];
      case 'p':
        final inlines = _inlines(children);
        return [if (inlines.isNotEmpty) MdParagraph(inlines)];
      case 'pre':
        final code = children.whereType<md.Element>().firstOrNull;
        final language = code?.attributes['class'];
        var text = e.textContent;
        if (text.endsWith('\n')) text = text.substring(0, text.length - 1);
        return [
          MdCodeBlock(
            text,
            language: language != null && language.startsWith('language-')
                ? language.substring('language-'.length)
                : null,
          ),
        ];
      case 'blockquote':
        return [MdQuote(_blocks(children))];
      case 'div' when (e.attributes['class'] ?? '').contains('markdown-alert'):
        final title = children.firstOrNull;
        final hasTitle =
            title is md.Element &&
            title.attributes['class'] == 'markdown-alert-title';
        return [
          MdQuote(
            _blocks(hasTitle ? children.sublist(1) : children),
            label: hasTitle ? title.textContent.trim() : null,
          ),
        ];
      case 'ul' || 'ol':
        return [
          MdList(
            [for (final item in children.whereType<md.Element>()) _item(item)],
            ordered: e.tag == 'ol',
            start: int.tryParse(e.attributes['start'] ?? '') ?? 1,
          ),
        ];
      case 'table':
        return [_table(e)];
      case 'hr':
        return const [MdRule()];
      default:
        return _blocks(children, inlineText: true);
    }
  }

  MdListItem _item(md.Element li) {
    final id = li.attributes['id'];
    if (id != null) _anchors.putIfAbsent(id, () => _top);
    var children = li.children ?? const <md.Node>[];
    bool? checked;
    bool isCheckbox(md.Node? n) => n is md.Element && n.tag == 'input';
    final first = children.firstOrNull;
    if (isCheckbox(first)) {
      checked = (first! as md.Element).attributes.containsKey('checked');
      children = children.sublist(1);
    } else if (first is md.Element &&
        first.tag == 'p' &&
        isCheckbox(first.children?.firstOrNull)) {
      final box = first.children!.first as md.Element;
      checked = box.attributes.containsKey('checked');
      children = [
        md.Element('p', first.children!.sublist(1)),
        ...children.skip(1),
      ];
    }
    return MdListItem(_blocks(children, inlineText: true), checked: checked);
  }

  MdTable _table(md.Element table) {
    List<MdCell> cells(md.Element row) => [
      for (final cell
          in (row.children ?? const <md.Node>[]).whereType<md.Element>())
        MdCell(
          _inlines(cell.children ?? const []),
          align: switch (cell.attributes['align']) {
            'left' => MdAlign.left,
            'center' => MdAlign.center,
            'right' => MdAlign.right,
            _ => MdAlign.start,
          },
        ),
    ];

    final rows = <List<MdCell>>[];
    void collect(md.Node node) {
      if (node is! md.Element) return;
      if (node.tag == 'tr') {
        rows.add(cells(node));
      } else {
        (node.children ?? const <md.Node>[]).forEach(collect);
      }
    }

    collect(table);
    final header = rows.isEmpty ? const <MdCell>[] : rows.first;
    return MdTable(
      header: header,
      rows: [
        for (final row in rows.skip(1))
          [
            for (var i = 0; i < header.length; i++)
              if (i < row.length)
                row[i]
              else
                MdCell(const [], align: header[i].align),
          ],
      ],
    );
  }

  /// Flattens inline nodes into runs of equally formatted text.
  List<MdInline> _inlines(List<md.Node> nodes) {
    final out = <MdInline>[];
    void add(MdInline span) {
      if (span.text.isEmpty && !span.image) return;
      if (out.isNotEmpty && out.last.sameStyle(span) && !span.image) {
        out.last = out.last.withText(out.last.text + span.text);
      } else {
        out.add(span);
      }
    }

    void walk(md.Node node, MdInline style) {
      if (node is md.Text) {
        // A line break inside a paragraph is only a space.
        add(style.withText(node.text.replaceAll('\n', ' ')));
        return;
      }
      if (node is! md.Element) return;
      void children(MdInline style) {
        for (final child in node.children ?? const <md.Node>[]) {
          walk(child, style);
        }
      }

      switch (node.tag) {
        case 'br':
          add(style.withText('\n'));
        case _htmlTag:
          if (_lineBreakTag.hasMatch(node.textContent)) {
            add(style.withText('\n'));
          }
        case 'img':
          add(
            MdInline(
              (node.attributes['alt'] ?? '').trim(),
              image: true,
              link: style.link,
            ),
          );
        case 'input':
          break;
        case 'code':
          add(style.copyWith(code: true).withText(node.textContent));
        case 'sup' when node.attributes['class'] == 'footnote-ref':
          final target = (node.children ?? const <md.Node>[])
              .whereType<md.Element>()
              .firstOrNull;
          add(
            MdInline('[${node.textContent}]', link: target?.attributes['href']),
          );
        case 'a' when node.attributes['class'] == 'footnote-backref':
          break;
        case 'a':
          children(style.copyWith(link: node.attributes['href']));
        case 'strong':
          children(style.copyWith(bold: true));
        case 'em':
          children(style.copyWith(italic: true));
        case 'del':
          children(style.copyWith(strike: true));
        default:
          children(style);
      }
    }

    for (final node in nodes) {
      walk(node, const MdInline(''));
    }
    // Blanks at the edges come from line breaks in the source.
    bool plain(MdInline span) => !span.code && !span.image;
    if (out.isNotEmpty && plain(out.first)) {
      out.first = out.first.withText(out.first.text.trimLeft());
      if (out.first.text.isEmpty) out.removeAt(0);
    }
    if (out.isNotEmpty && plain(out.last)) {
      out.last = out.last.withText(out.last.text.trimRight());
      if (out.last.text.isEmpty) out.removeLast();
    }
    return out;
  }

  /// The text of an HTML block: comments and tags removed.
  static String _htmlText(String html) {
    var text = html.replaceAll(_htmlComment, ' ').replaceAll(_anyTag, ' ');
    _htmlEntities.forEach((entity, char) {
      text = text.replaceAll(entity, char);
    });
    return text.replaceAll(_whitespace, ' ').trim();
  }

  /// Anchor of a heading as GitHub forms it: lower case, punctuation
  /// dropped, blanks as hyphens; repeated headings get `-1`, `-2`, …
  String _slug(String heading) {
    final base = heading
        .toLowerCase()
        .replaceAll(_notInSlug, '')
        .trim()
        .replaceAll(' ', '-');
    final seen = _slugCount.update(base, (n) => n + 1, ifAbsent: () => 0);
    return seen == 0 ? base : '$base-$seen';
  }
}
