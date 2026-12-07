import 'package:flutter_test/flutter_test.dart';
import 'package:unpaged/features/markdown/domain/markdown_document.dart';
import 'package:unpaged/features/markdown/domain/markdown_search.dart';

void main() {
  final doc = parseMarkdown(
    'Intro with a cat.\n\n# Animals\n\n- a **cat** naps\n- a dog\n\n'
    '## Plants\n\n```\ncatalog\n```\n',
  );

  test('finds matches in every kind of block, in reading order', () {
    final hits = searchMarkdown(doc, 'CAT');

    expect(hits.map((h) => h.blockId), ['m0', 'm2', 'm4']);
    expect(hits[1].snippet.match, 'cat');
    expect(hits[1].snippet.before, 'a ');
  });

  test('respects the hit limit', () {
    expect(searchMarkdown(doc, 'a', limit: 2), hasLength(2));
  });

  test('blocks are named after the heading they stand under', () {
    expect(sectionTitle(doc, 0), isNull);
    expect(sectionTitle(doc, 1), 'Animals');
    expect(sectionTitle(doc, 2), 'Animals');
    expect(sectionTitle(doc, 4), 'Plants');
  });

  test('block ids map back to indexes', () {
    expect(markdownBlockIndex(doc, 'm2'), 2);
    expect(markdownBlockIndex(doc, 'm99'), 0);
    expect(markdownBlockIndex(doc, null), 0);
    expect(markdownBlockIndex(doc, 'p1b3'), 0);
  });
}
