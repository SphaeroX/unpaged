import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:unpaged/core/files/book_file_store.dart';
import 'package:unpaged/core/files/book_format.dart';

void main() {
  test('EPUB and Kindle files are recognised by extension', () {
    expect(BookFormat.fromFileName('Novel.EPUB'), BookFormat.epub);
    for (final name in ['a.mobi', 'b.azw3', 'c.AZW', 'd.prc']) {
      expect(BookFormat.fromFileName(name), BookFormat.mobi, reason: name);
    }
  });

  test('eBooks are stored as books/<id>.epub and books/<id>.mobi', () {
    final store = BookFileStore(Directory('root'));
    expect(store.fileFor('x', BookFormat.epub).path, endsWith('x.epub'));
    expect(store.fileFor('x', BookFormat.mobi).path, endsWith('x.mobi'));
  });

  test('only EPUB and MOBI are eBooks', () {
    expect(BookFormat.values.where((f) => f.isEbook), [
      BookFormat.epub,
      BookFormat.mobi,
    ]);
  });
}
