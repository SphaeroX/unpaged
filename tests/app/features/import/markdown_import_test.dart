import 'dart:convert';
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
import 'package:unpaged/features/import/domain/import_service.dart';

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

  final mdBytes = Uint8List.fromList(utf8.encode('# Notes\n\nHello %PDF.\n'));
  final sha = sha256.convert(mdBytes).toString();

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    dir = Directory.systemTemp.createTempSync('unpaged_md_import');
    store = BookFileStore(dir);
    adapter = _MockAdapter();
    when(() => adapter.inspect(any()))
        .thenAnswer((_) async => const PdfInfo(pageCount: 12));
    service = ImportService(db: db, store: store, adapter: adapter);
  });

  tearDown(() async {
    await db.close();
    dir.deleteSync(recursive: true);
  });

  test('copies a Markdown file and adds it as a ready Markdown book', () async {
    final result = await service.importFile(
      _BytesSource('Release_Notes.md', mdBytes),
    );

    expect(result, isA<ImportSuccess>());
    expect(store.fileFor(sha, BookFormat.markdown).readAsBytesSync(), mdBytes);
    final book = (await db.select(db.books).get()).single;
    expect(book.id, sha);
    expect(book.title, 'Release Notes');
    expect(book.format, BookFormat.markdown);
    expect(book.reflowStatus, ReflowStatus.done);
    verifyNever(() => adapter.inspect(any()));
  });

  test('the same Markdown file twice is a duplicate', () async {
    await service.importFile(_BytesSource('a.md', mdBytes));

    final result = await service.importFile(
      _BytesSource('b.markdown', mdBytes),
    );

    expect(result, isA<ImportDuplicate>());
    expect(await db.select(db.books).get(), hasLength(1));
  });

  test('binary or empty content is not accepted as Markdown', () async {
    final binary = await service.importFile(
      _BytesSource('x.md', Uint8List.fromList([80, 75, 3, 4, 0, 0, 0, 8])),
    );
    final empty = await service.importFile(
      _BytesSource('y.md', Uint8List.fromList(utf8.encode(' \n\n'))),
    );

    expect((binary as ImportFailure).format, BookFormat.markdown);
    expect(empty, isA<ImportFailure>());
    expect(await db.select(db.books).get(), isEmpty);
    expect(Directory('${dir.path}/books').existsSync(), isFalse);
  });

  test('importFile still imports PDFs', () async {
    final pdf = Uint8List.fromList(utf8.encode('%PDF-1.4 fake'));

    final result = await service.importFile(_BytesSource('Paper.pdf', pdf));

    final book = (result as ImportSuccess).book;
    expect(book.format, BookFormat.pdf);
    expect(book.pageCount, 12);
    expect(book.reflowStatus, ReflowStatus.pending);
  });

  test('files of an unknown kind fail as before', () async {
    final result = await service.importFile(
      _BytesSource('photo.png', Uint8List.fromList([1, 2, 3])),
    );

    expect((result as ImportFailure).format, BookFormat.pdf);
  });

  test('deleting a Markdown book removes its copy', () async {
    await service.importFile(_BytesSource('a.md', mdBytes));

    await service.deleteBook(sha);

    expect(await db.select(db.books).get(), isEmpty);
    expect(store.fileFor(sha, BookFormat.markdown).existsSync(), isFalse);
  });

  test('the title drops Markdown extensions', () {
    expect(ImportService.titleFromFileName('READ_ME.md'), 'READ ME');
    expect(ImportService.titleFromFileName('notes.Markdown'), 'notes');
  });
}
