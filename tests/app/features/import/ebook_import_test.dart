import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:unpaged/core/database/app_database.dart';
import 'package:unpaged/core/files/book_file_store.dart';
import 'package:unpaged/core/files/book_format.dart';
import 'package:unpaged/core/files/pdf_source.dart';
import 'package:unpaged/core/pdf/pdf_adapter.dart';
import 'package:unpaged/features/ebook/domain/ebook_document.dart';
import 'package:unpaged/features/import/domain/import_service.dart';

import '../../helpers/ebook_files.dart';
import '../../helpers/mobi_builder.dart';

class _MockAdapter extends Mock implements PdfAdapter;

class _BytesSource implements PdfSource {
  new(this.name, this.bytes);

  @override
  final String name;
  final Uint8List bytes;

  @override
  Future<Uint8List> readBytes() async => bytes;
}

void main() {
  late AppDatabase db;
  late Directory dir;
  late BookFileStore store;
  late _MockAdapter adapter;
  late ImportService service;

  final epub = simpleEpub(
    ['<h1>One</h1><p>Text</p>'],
    metadata:
        '<dc:title>The Real Title</dc:title><dc:creator>Jane Doe</dc:creator>',
  );

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    dir = Directory.systemTemp.createTempSync('unpaged_ebook_import');
    store = BookFileStore(dir);
    adapter = _MockAdapter();
    service = ImportService(db: db, store: store, adapter: adapter);
  });

  tearDown(() async {
    await db.close();
    dir.deleteSync(recursive: true);
  });

  test('an EPUB is copied and named after its metadata', () async {
    final result = await service.importFile(
      _BytesSource('file_name.epub', epub),
    );

    final book = (result as ImportSuccess).book;
    final sha = sha256.convert(epub).toString();
    expect(book.id, sha);
    expect(book.title, 'The Real Title');
    expect(book.author, 'Jane Doe');
    expect(book.format, BookFormat.epub);
    expect(book.reflowStatus, ReflowStatus.done);
    expect(store.fileFor(sha, BookFormat.epub).readAsBytesSync(), epub);
    verifyZeroInteractions(adapter);
  });

  test('a MOBI file is imported the same way', () async {
    final mobi = mobi6(
      '<p>x</p>',
      exth: {
        100: ['Kim'],
        503: ['Kindle Title'],
      },
    );

    final book = (await service.importFile(
      _BytesSource('k.azw3', mobi),
    ) as ImportSuccess).book;

    expect(book.title, 'Kindle Title');
    expect(book.author, 'Kim');
    expect(book.format, BookFormat.mobi);
    expect(store.fileFor(book.id, BookFormat.mobi).existsSync(), isTrue);
  });

  test('without a title in the metadata the file name is used', () async {
    final noTitle = simpleEpub(['<p>x</p>'], metadata: '');

    final book = (await service.importFile(
      _BytesSource('My_Book.epub', noTitle),
    ) as ImportSuccess).book;

    expect(book.title, 'My Book');
    expect(book.author, isNull);
  });

  test('the same eBook twice is a duplicate', () async {
    await service.importFile(_BytesSource('a.epub', epub));

    final result = await service.importFile(_BytesSource('b.epub', epub));

    expect(result, isA<ImportDuplicate>());
    expect(await db.select(db.books).get(), hasLength(1));
  });

  test(
    'broken and copy-protected eBooks are refused, nothing is kept',
    () async {
      final broken = await service.importFile(
        _BytesSource('x.epub', Uint8List.fromList([1, 2, 3])),
      );
      final drm = await service.importFile(
        _BytesSource('y.mobi', mobi6('<p>x</p>', encryption: 2)),
      );

      expect((broken as ImportFailure).format, BookFormat.epub);
      expect(broken.drm, isFalse);
      expect((drm as ImportFailure).format, BookFormat.mobi);
      expect(drm.drm, isTrue);
      expect(await db.select(db.books).get(), isEmpty);
      expect(Directory('${dir.path}/books').existsSync(), isFalse);
    },
  );

  test('a custom parser decides what is accepted', () async {
    service = ImportService(
      db: db,
      store: store,
      adapter: adapter,
      parseEbook: (bytes, format) async =>
          const EbookDocument(blocks: [], title: 'Parsed'),
    );

    final book = (await service.importFile(
      _BytesSource('z.epub', Uint8List(4)),
    ) as ImportSuccess).book;

    expect(book.title, 'Parsed');
  });

  test('deleting an eBook removes its copy', () async {
    final book = (await service.importFile(
      _BytesSource('a.epub', epub),
    ) as ImportSuccess).book;

    await service.deleteBook(book.id);

    expect(await db.select(db.books).get(), isEmpty);
    expect(store.fileFor(book.id, BookFormat.epub).existsSync(), isFalse);
  });

  test('titles drop eBook extensions', () {
    expect(ImportService.titleFromFileName('Some_Novel.epub'), 'Some Novel');
    expect(ImportService.titleFromFileName('k.azw3'), 'k');
  });
}
