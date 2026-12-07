import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:unpaged/core/files/book_file_store.dart';
import 'package:unpaged/core/files/book_format.dart';

void main() {
  late Directory dir;
  late BookFileStore store;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('unpaged_store');
    store = BookFileStore(dir);
  });

  tearDown(() => dir.deleteSync(recursive: true));

  test('PDFs stay at books/<id>.pdf', () {
    expect(store.fileFor('abc').path, endsWith('abc.pdf'));
  });

  test('Markdown files are stored as books/<id>.md', () async {
    final file = await store.write(
      'abc',
      Uint8List.fromList([35, 32, 72]),
      BookFormat.markdown,
    );

    expect(file.path, endsWith('abc.md'));
    expect(file.parent.path, endsWith('books'));
    expect(store.fileFor('abc', BookFormat.markdown).readAsBytesSync(), [
      35,
      32,
      72,
    ]);
  });

  test('delete removes the copy whatever its format', () async {
    await store.write('abc', Uint8List(1), BookFormat.markdown);
    await store.write('def', Uint8List(1));

    await store.delete('abc');
    await store.delete('def');

    expect(store.fileFor('abc', BookFormat.markdown).existsSync(), isFalse);
    expect(store.fileFor('def').existsSync(), isFalse);
  });

  group('BookFormat.fromFileName', () {
    test('recognises Markdown and PDF by extension, ignoring case', () {
      expect(BookFormat.fromFileName('README.md'), BookFormat.markdown);
      expect(BookFormat.fromFileName('notes.MARKDOWN'), BookFormat.markdown);
      expect(BookFormat.fromFileName('a.mdown'), BookFormat.markdown);
      expect(BookFormat.fromFileName('a.mkd'), BookFormat.markdown);
      expect(BookFormat.fromFileName('Paper.PDF'), BookFormat.pdf);
    });

    test('other names have no known format', () {
      expect(BookFormat.fromFileName('photo.png'), isNull);
      expect(BookFormat.fromFileName('md'), isNull);
    });
  });
}
