import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:unpaged/core/files/book_format.dart';
import 'package:unpaged/features/ebook/domain/ebook_document.dart';
import 'package:unpaged/features/ebook/domain/epub_parser.dart';
import 'package:unpaged/features/ebook/domain/mobi_parser.dart';

/// Reads an eBook of [format] (EPUB or MOBI); throws
/// [EbookFormatException] if it cannot.
EbookDocument parseEbook(Uint8List bytes, BookFormat format) =>
    switch (format) {
      BookFormat.epub => parseEpub(bytes),
      BookFormat.mobi => parseMobi(bytes),
      _ => throw EbookFormatException('$format is not an eBook format'),
    };

/// [parseEbook] in a background isolate, so that large books do not stall
/// the interface.
Future<EbookDocument> parseEbookInBackground(
  Uint8List bytes,
  BookFormat format,
) => Isolate.run(() => parseEbook(bytes, format));

/// Reads an eBook; throws [EbookFormatException] if it cannot.
typedef EbookParser = Future<EbookDocument> Function(
  Uint8List bytes,
  BookFormat format,
);

/// How the app reads eBooks; tests read them without an isolate.
final ebookParserProvider = Provider<EbookParser>(
  (ref) => parseEbookInBackground,
);
