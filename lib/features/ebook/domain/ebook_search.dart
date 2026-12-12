import 'package:unpaged/features/ebook/domain/ebook_document.dart';
import 'package:unpaged/features/search/domain/text_search.dart';

/// Searches the text of all blocks in reading order (pictures excluded).
List<SearchHit> searchEbook(
  EbookDocument doc,
  String query, {
  int limit = searchHitLimit,
}) {
  final hits = <SearchHit>[];
  for (var i = 0; i < doc.blocks.length; i++) {
    final block = doc.blocks[i];
    if (block.kind == EbookBlockKind.image) continue;
    final text = block.text;
    for (final m in findMatches(text, query)) {
      hits.add(
        SearchHit(
          page: 1,
          blockId: ebookBlockId(i),
          match: m,
          snippet: snippetAround(text, m),
        ),
      );
      if (hits.length >= limit) return hits;
    }
  }
  return hits;
}
