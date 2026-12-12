import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:unpaged/core/database/app_database.dart';
import 'package:unpaged/core/files/book_file_store.dart';
import 'package:unpaged/core/files/book_format.dart';
import 'package:unpaged/core/files/pdf_source.dart';
import 'package:unpaged/core/pdf/pdf_adapter.dart';
import 'package:unpaged/features/ebook/domain/ebook_document.dart';
import 'package:unpaged/features/ebook/domain/ebook_parser.dart';
import 'package:unpaged/features/markdown/domain/markdown_document.dart';
import 'package:unpaged/features/reflow/data/reflow_store.dart';

sealed class ImportResult {
  const new();
}

class ImportSuccess extends ImportResult {
  const new(this.book);
  final Book book;
}

class ImportDuplicate extends ImportResult {
  const new(this.book);
  final Book book;
}

class ImportFailure extends ImportResult {
  const new(this.reason, {this.format = BookFormat.pdf, this.drm = false});
  final String reason;

  /// What the file was taken for (files of unknown kind count as PDFs).
  final BookFormat format;

  /// The eBook is copy-protected and can never be opened.
  final bool drm;
}

/// Copies PDFs, Markdown files and eBooks (EPUB, MOBI) into the app,
/// deduplicated by SHA-256, and removes them.
class ImportService {
  new({
    required this.db,
    required this.store,
    required this.adapter,
    this.reflowStore,
    EbookParser? parseEbook,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now,
       _parseEbook = parseEbook ?? parseEbookInBackground;

  /// Cached reflow results, removed together with the book.
  final ReflowStore? reflowStore;

  final AppDatabase db;
  final BookFileStore store;
  final PdfAdapter adapter;
  final DateTime Function() _clock;
  final EbookParser _parseEbook;

  /// Imports [source] as what its file name says it is; anything that is
  /// not named like a Markdown file or an eBook is treated as a PDF.
  Future<ImportResult> importFile(PdfSource source) =>
      switch (BookFormat.fromFileName(source.name)) {
        BookFormat.markdown => importMarkdown(source),
        final format? when format.isEbook => importEbook(source, format),
        _ => importPdf(source),
      };

  /// eBooks are read once to check them and to take title and author from
  /// their metadata; they need no further preparation.
  Future<ImportResult> importEbook(PdfSource source, BookFormat format) async {
    final Uint8List bytes;
    try {
      bytes = await source.readBytes();
    } on Object catch (e) {
      return ImportFailure('unreadable: $e', format: format);
    }
    final id = sha256.convert(bytes).toString();
    final existing = await db.bookById(id);
    if (existing != null) return ImportDuplicate(existing);

    final EbookDocument doc;
    try {
      doc = await _parseEbook(bytes, format);
    } on EbookFormatException catch (e) {
      return ImportFailure(e.reason, format: format, drm: e.drm);
    } on Object catch (e) {
      return ImportFailure('unreadable: $e', format: format);
    }

    await store.write(id, bytes, format);
    final title = doc.title?.trim();
    await db
        .into(db.books)
        .insert(
          BooksCompanion.insert(
            id: id,
            title: title == null || title.isEmpty
                ? titleFromFileName(source.name)
                : title,
            author: Value(doc.author),
            pageCount: 0,
            importedAt: _clock(),
            format: Value(format),
            reflowStatus: const Value(ReflowStatus.done),
            reflowProgress: const Value(1),
          ),
        );
    return ImportSuccess((await db.bookById(id))!);
  }

  /// Markdown files need no preparation: the copy is shown as it is.
  Future<ImportResult> importMarkdown(PdfSource source) async {
    const format = BookFormat.markdown;
    final Uint8List bytes;
    try {
      bytes = await source.readBytes();
    } on Object catch (e) {
      return ImportFailure('unreadable: $e', format: format);
    }
    if (!_looksLikeText(bytes)) {
      return const ImportFailure('not a text file', format: format);
    }

    final id = sha256.convert(bytes).toString();
    final existing = await db.bookById(id);
    if (existing != null) return ImportDuplicate(existing);

    await store.write(id, bytes, format);
    await db
        .into(db.books)
        .insert(
          BooksCompanion.insert(
            id: id,
            title: titleFromFileName(source.name),
            pageCount: 0,
            importedAt: _clock(),
            format: const Value(format),
            reflowStatus: const Value(ReflowStatus.done),
            reflowProgress: const Value(1),
          ),
        );
    return ImportSuccess((await db.bookById(id))!);
  }

  Future<ImportResult> importPdf(PdfSource source) async {
    final Uint8List bytes;
    try {
      bytes = await source.readBytes();
    } on Object catch (e) {
      return ImportFailure('unreadable: $e');
    }
    if (!_looksLikePdf(bytes)) return const ImportFailure('not a PDF');

    final id = sha256.convert(bytes).toString();
    final existing = await db.bookById(id);
    if (existing != null) return ImportDuplicate(existing);

    final file = await store.write(id, bytes);
    final PdfInfo info;
    try {
      info = await adapter.inspect(file.path);
    } on PdfOpenException catch (e) {
      await store.delete(id);
      return ImportFailure(e.reason);
    }

    await db
        .into(db.books)
        .insert(
          BooksCompanion.insert(
            id: id,
            title: titleFromFileName(source.name),
            pageCount: info.pageCount,
            importedAt: _clock(),
          ),
        );
    return ImportSuccess((await db.bookById(id))!);
  }

  Future<void> deleteBook(String id) async {
    await (db.delete(db.books)..where((b) => b.id.equals(id))).go();
    await (db.delete(
      db.readingPositions,
    )..where((p) => p.bookId.equals(id))).go();
    await (db.delete(db.annotations)..where((a) => a.bookId.equals(id))).go();
    await store.delete(id);
    await reflowStore?.delete(id);
  }

  static bool _looksLikePdf(Uint8List bytes) {
    final head = String.fromCharCodes(bytes.take(1024));
    return head.contains('%PDF');
  }

  /// Text without NUL bytes (which only binary files have) and with more
  /// than blanks in it.
  static bool _looksLikeText(Uint8List bytes) =>
      !bytes.take(8192).contains(0) && decodeMarkdown(bytes).trim().isNotEmpty;

  /// `My_Paper-v2.pdf` → `My Paper-v2`; Markdown and eBook extensions go
  /// as well.
  static String titleFromFileName(String name) {
    final base = BookFormat.fromFileName(name) == null
        ? name
        : name.substring(0, name.lastIndexOf('.'));
    final title = base.replaceAll('_', ' ').trim();
    return title.isEmpty ? name : title;
  }
}

final importServiceProvider = Provider<ImportService>(
  (ref) => ImportService(
    db: ref.watch(databaseProvider),
    store: ref.watch(bookFileStoreProvider),
    adapter: ref.watch(pdfAdapterProvider),
    reflowStore: ref.watch(reflowStoreProvider),
    parseEbook: ref.watch(ebookParserProvider),
  ),
);
