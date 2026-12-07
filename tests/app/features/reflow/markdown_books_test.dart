import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:unpaged/core/database/app_database.dart';
import 'package:unpaged/core/files/book_file_store.dart';
import 'package:unpaged/core/files/book_format.dart';
import 'package:unpaged/core/pdf/pdf_adapter.dart';
import 'package:unpaged/features/reflow/data/reflow_store.dart';
import 'package:unpaged/features/reflow/domain/reflow_pipeline.dart';

class _MockAdapter extends Mock implements PdfAdapter;

void main() {
  late AppDatabase db;
  late Directory dir;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    dir = Directory.systemTemp.createTempSync('unpaged_md_reflow');
  });

  tearDown(() async {
    await db.close();
    dir.deleteSync(recursive: true);
  });

  test('Markdown books never need reflow work', () async {
    final pipeline = ReflowPipeline(
      db: db,
      books: BookFileStore(dir),
      store: ReflowStore(dir),
      adapter: _MockAdapter(),
    );
    for (final status in ReflowStatus.values) {
      await db
          .into(db.books)
          .insert(
            BooksCompanion.insert(
              id: status.name,
              title: 'Notes',
              pageCount: 0,
              importedAt: DateTime.utc(2026),
              format: const Value(BookFormat.markdown),
              reflowStatus: Value(status),
            ),
          );
    }

    for (final book in await db.select(db.books).get()) {
      expect(await pipeline.needsWork(book), isFalse, reason: book.id);
    }
  });
}
