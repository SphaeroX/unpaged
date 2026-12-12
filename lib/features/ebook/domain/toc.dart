import 'package:unpaged/features/ebook/domain/ebook_document.dart';

/// A table-of-contents entry as the book states it: title, link target
/// (`chapter.xhtml#id`, as in [EbookDocument.anchors]) and nesting depth.
class RawTocEntry {
  const new(this.title, this.target, this.depth);

  final String title;
  final String target;
  final int depth;
}

/// Turns [raw] entries into [TocEntry]s at their blocks; entries whose
/// target is unknown are dropped. Without entries, the headings of levels
/// 1 to 3 form the table of contents.
List<TocEntry> resolveToc(
  List<RawTocEntry> raw,
  Map<String, int> anchors,
  List<EbookBlock> blocks,
) {
  final last = blocks.isEmpty ? 0 : blocks.length - 1;
  final entries = <TocEntry>[
    for (final entry in raw)
      if (anchors[entry.target] ?? anchors[entry.target.split('#').first]
          case final index?)
        TocEntry(entry.title, index.clamp(0, last), depth: entry.depth),
  ];
  if (entries.isNotEmpty) return List.unmodifiable(entries);

  final headings = [
    for (final (i, b) in blocks.indexed)
      if (b.kind == EbookBlockKind.heading && b.level <= 3 && b.text.isNotEmpty)
        (i, b),
  ];
  if (headings.isEmpty) return const [];
  final top = headings.map((h) => h.$2.level).reduce((a, b) => a < b ? a : b);
  return List.unmodifiable([
    for (final (i, b) in headings)
      TocEntry(b.text.replaceAll('\n', ' '), i, depth: b.level - top),
  ]);
}
