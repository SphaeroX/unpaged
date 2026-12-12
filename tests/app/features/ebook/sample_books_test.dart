import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:unpaged/features/ebook/domain/ebook_document.dart';
import 'package:unpaged/features/ebook/domain/epub_parser.dart';
import 'package:unpaged/features/ebook/domain/mobi_parser.dart';

/// Real books, if a developer put some into the project root as
/// `ebook.epub` / `ebook.mobi` (they are not part of the repository, see
/// `docs/testing.md`). Without them these tests are skipped.
void main() {
  void checkBook(EbookDocument doc) {
    expect(doc.title, isNotNull);
    expect(doc.blocks.length, greaterThan(50));
    expect(doc.toc, isNotEmpty);
    for (final entry in doc.toc) {
      expect(entry.blockIndex, inInclusiveRange(0, doc.blocks.length - 1));
    }
    expect(doc.images, isNotEmpty);
    for (final b in doc.blocks.where((b) => b.kind == EbookBlockKind.image)) {
      expect(doc.images, contains(b.image));
    }
    // Text blocks carry text; nothing is left as raw markup.
    for (final b in doc.blocks.where((b) => b.hasText)) {
      expect(b.text.trim(), isNotEmpty);
      expect(b.text, isNot(contains('<p')));
    }
    if (Platform.environment['SHOW_BOOK'] != null) {
      // Printing the book on request is the point of SHOW_BOOK.
      // ignore: avoid_print
      print('${doc.title} / ${doc.author}: ${doc.blocks.length} blocks');
      // ignore: avoid_print, see above
      doc.toc.take(20).forEach(print);
      // ignore: avoid_print, see above
      doc.blocks.take(60).forEach(print);
    }
  }

  final epub = File('ebook.epub');
  test(
    'the sample EPUB',
    () => checkBook(parseEpub(epub.readAsBytesSync())),
    skip: epub.existsSync() ? false : 'no ebook.epub in the project root',
  );

  final mobi = File('ebook.mobi');
  test(
    'the sample MOBI',
    () => checkBook(parseMobi(mobi.readAsBytesSync())),
    skip: mobi.existsSync() ? false : 'no ebook.mobi in the project root',
  );
}
