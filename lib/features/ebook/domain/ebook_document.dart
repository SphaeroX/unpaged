import 'package:flutter/foundation.dart';
import 'package:unpaged/features/markdown/domain/markdown_document.dart';

/// Version of the eBook parsers. Raise it whenever the blocks they produce
/// change, so that highlights are anchored again (like `engineVersion`).
const ebookParserVersion = 1;

enum EbookBlockKind { heading, paragraph, listItem, code, image, table, rule }

/// One block of an EPUB or MOBI book, as the reader shows it. Lists and
/// quotes are flattened: every item and paragraph is a block of its own,
/// so that each can be selected and highlighted.
@immutable
class EbookBlock {
  const new(
    this.kind, {
    this.inlines = const [],
    this.level = 0,
    this.indent = 0,
    this.quoteDepth = 0,
    this.marker,
    this.continued = false,
    this.center = false,
    this.image,
    this.code = '',
    this.table,
  });

  final EbookBlockKind kind;

  /// Text runs of headings, paragraphs and list items; the description of
  /// an image.
  final List<MdInline> inlines;

  /// Heading level, 1 (largest) to 6.
  final int level;

  /// Nesting depth of lists (0 outside lists).
  final int indent;

  /// Nesting depth of quotes (0 outside quotes).
  final int quoteDepth;

  /// Number of an item of a numbered list ("3."); `null` for a bullet.
  final String? marker;

  /// A further paragraph of the list item above: no bullet or number.
  final bool continued;

  /// Centred text.
  final bool center;

  /// Key of the image in [EbookDocument.images].
  final String? image;

  /// Text of a code block.
  final String code;
  final MdTable? table;

  /// The plain text: what is searched, selected and highlighted.
  String get text => switch (kind) {
    EbookBlockKind.code => code,
    EbookBlockKind.table => blockText(table!),
    _ => inlines.map((i) => i.text).join(),
  };

  /// Whether the text can be highlighted (tables and pictures cannot).
  bool get hasText => switch (kind) {
    EbookBlockKind.heading ||
    EbookBlockKind.paragraph ||
    EbookBlockKind.listItem ||
    EbookBlockKind.code => true,
    _ => false,
  };

  @override
  String toString() {
    final short = text.length > 40 ? '${text.substring(0, 40)}…' : text;
    return 'EbookBlock($kind, $short)';
  }
}

/// An entry of the table of contents.
@immutable
class TocEntry {
  const new(this.title, this.blockIndex, {this.depth = 0});

  final String title;

  /// First block of the section.
  final int blockIndex;

  /// 0 for top-level entries.
  final int depth;

  @override
  bool operator ==(Object other) =>
      other is TocEntry &&
      other.title == title &&
      other.blockIndex == blockIndex &&
      other.depth == depth;

  @override
  int get hashCode => Object.hash(title, blockIndex, depth);

  @override
  String toString() => 'TocEntry($title, $blockIndex, depth: $depth)';
}

/// A parsed EPUB or MOBI book.
@immutable
class EbookDocument {
  const new({
    required this.blocks,
    this.title,
    this.author,
    this.anchors = const {},
    this.toc = const [],
    this.images = const {},
  });

  /// From the book's metadata, if it names one.
  final String? title;
  final String? author;

  final List<EbookBlock> blocks;

  /// Link target (`chapter.xhtml`, `chapter.xhtml#id`) → block index.
  final Map<String, int> anchors;
  final List<TocEntry> toc;

  /// Image key → encoded image (JPEG, PNG, GIF, …).
  final Map<String, Uint8List> images;

  /// Block an internal link (`#chapter.xhtml#id`) points to, if known.
  int? indexOfLink(String link) {
    final target = link.startsWith('#') ? link.substring(1) : link;
    final index = anchors[target] ?? anchors[target.split('#').first];
    return index?.clamp(0, blocks.isEmpty ? 0 : blocks.length - 1);
  }

  /// Title of the table-of-contents entry that holds block [index].
  String? sectionTitle(int index) {
    TocEntry? best;
    for (final entry in toc) {
      if (entry.blockIndex <= index &&
          (best == null || entry.blockIndex >= best.blockIndex)) {
        best = entry;
      }
    }
    return best?.title;
  }
}

/// Id of block [index], for reading positions and highlights.
String ebookBlockId(int index) => 'e$index';

/// Index of the block with [id]; 0 if it is unknown.
int ebookBlockIndex(EbookDocument doc, String? id) {
  if (id == null || !id.startsWith('e')) return 0;
  final index = int.tryParse(id.substring(1)) ?? 0;
  return doc.blocks.isEmpty ? 0 : index.clamp(0, doc.blocks.length - 1);
}

/// A file that cannot be read as an eBook.
class EbookFormatException implements Exception {
  const new(this.reason, {this.drm = false});

  final String reason;

  /// The book is copy-protected (DRM) and can never be opened.
  final bool drm;

  @override
  String toString() => 'EbookFormatException($reason${drm ? ', DRM' : ''})';
}
