import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:unpaged/core/files/book_format.dart';

/// The app's own copies of imported documents: `<root>/books/<sha256>.pdf`
/// (Markdown files: `<sha256>.md`).
class BookFileStore {
  new(this.root);

  final Directory root;

  File fileFor(String id, [BookFormat format = BookFormat.pdf]) => File(
    '${root.path}${Platform.pathSeparator}books'
    '${Platform.pathSeparator}$id.${format.extension}',
  );

  Future<File> write(
    String id,
    Uint8List bytes, [
    BookFormat format = BookFormat.pdf,
  ]) async {
    final file = fileFor(id, format);
    await file.parent.create(recursive: true);
    return await file.writeAsBytes(bytes, flush: true);
  }

  /// Removes the copy of [id], whatever its format.
  Future<void> delete(String id) async {
    for (final format in BookFormat.values) {
      final file = fileFor(id, format);
      if (file.existsSync()) await file.delete();
    }
  }
}

/// Overridden in `main()` once the app's storage directory is known.
final bookFileStoreProvider = Provider<BookFileStore>(
  (ref) => throw UnimplementedError('bookFileStoreProvider not configured'),
);
