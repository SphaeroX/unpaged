import 'package:unpaged/features/markdown/domain/markdown_document.dart';
import 'package:unpaged/features/search/domain/text_search.dart';

/// Id of the top-level block at [index], as stored in reading positions
/// and search hits.
String markdownBlockId(int index) => 'm$index';

/// Index of the block with [blockId]; the start of the document if the id
/// is unknown.
int markdownBlockIndex(MarkdownDocument doc, String? blockId) {
  if (blockId == null || !blockId.startsWith('m')) return 0;
  final index = int.tryParse(blockId.substring(1));
  return index != null && index >= 0 && index < doc.blocks.length ? index : 0;
}

/// Searches the text of all blocks in reading order.
List<SearchHit> searchMarkdown(
  MarkdownDocument doc,
  String query, {
  int limit = searchHitLimit,
}) {
  final hits = <SearchHit>[];
  for (var i = 0; i < doc.blocks.length; i++) {
    final text = blockText(doc.blocks[i]);
    for (final m in findMatches(text, query)) {
      hits.add(
        SearchHit(
          page: i + 1,
          blockId: markdownBlockId(i),
          match: m,
          snippet: snippetAround(text, m),
        ),
      );
      if (hits.length >= limit) return hits;
    }
  }
  return hits;
}

/// The heading the block at [index] stands under (or is), if any.
String? sectionTitle(MarkdownDocument doc, int index) {
  for (var i = index.clamp(-1, doc.blocks.length - 1); i >= 0; i--) {
    final block = doc.blocks[i];
    if (block is MdHeading) return blockText(block);
  }
  return null;
}
