import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Icons;
import 'package:mocktail/mocktail.dart';
import 'package:unpaged/core/database/app_database.dart';
import 'package:unpaged/core/files/book_format.dart';
import 'package:unpaged/core/files/pdf_picker.dart';
import 'package:unpaged/features/ebook/domain/ebook_parser.dart';
import 'package:unpaged/features/ebook/presentation/ebook_screen.dart';
import 'package:unpaged/features/progress/data/reading_position_repository.dart';
import 'package:unpaged/features/progress/domain/reading_position.dart';
import 'package:unpaged/features/reflow/domain/reflow_scheduler.dart';

import '../../helpers/ebook_files.dart';
import '../../helpers/mobi_builder.dart';
import '../../helpers/test_app.dart';
import '../../helpers/test_env.dart';

class _MockPicker extends Mock implements PdfPicker;

class _MockQueue extends Mock implements ReflowQueue;

void main() {
  late TestEnv env;
  late _MockPicker picker;
  late _MockQueue queue;

  final epub = simpleEpub(
    ['<h1>Start</h1><p>Once upon a time.</p>'],
    metadata: '<dc:title>Fairy Tales</dc:title><dc:creator>Grimm</dc:creator>',
  );

  setUp(() {
    env = TestEnv();
    picker = _MockPicker();
    queue = _MockQueue();
    when(() => queue.start()).thenAnswer((_) async {});
  });

  tearDown(() => env.dispose());

  List<dynamic> overrides() => [
    ...env.overridesWith(queue: queue),
    pdfPickerProvider.overrideWithValue(picker),
    ebookParserProvider.overrideWithValue(
      (bytes, format) async => parseEbook(bytes, format),
    ),
  ];

  testWidgets('lists an eBook with its author and format', (tester) async {
    await tester.runAsync(() async {
      await env.db
          .into(env.db.books)
          .insert(
            BooksCompanion.insert(
              id: 'abc',
              title: 'Fairy Tales',
              author: const Value('Grimm'),
              pageCount: 0,
              importedAt: DateTime.utc(2026),
              format: const Value(BookFormat.epub),
              reflowStatus: const Value(ReflowStatus.done),
            ),
          );
      await ReadingPositionRepository(env.db).save(
        'abc',
        const ReadingPosition(
          view: ReadingView.ebook,
          page: 1,
          blockId: 'e1',
          progress: 0.25,
        ),
      );
    });

    await tester.pumpWidget(buildTestApp(overrides: overrides()));
    await settleIo(tester);

    expect(find.text('Fairy Tales'), findsOneWidget);
    expect(find.text('Grimm · EPUB · 25 % read'), findsOneWidget);
    expect(find.byIcon(Icons.menu_book_outlined), findsOneWidget);
    await env.unmount(tester);
  });

  testWidgets('a picked EPUB is imported and opened right away', (
    tester,
  ) async {
    when(() => picker.pickPdf())
        .thenAnswer((_) async => BytesPdfSource('tales.epub', epub));

    await tester.pumpWidget(buildTestApp(overrides: overrides()));
    await tester.tap(find.text('Open file'));
    await settleIo(tester);

    expect(find.byType(EbookScreen), findsOneWidget);
    expect(find.text('Fairy Tales'), findsOneWidget);
    expect(find.text('Once upon a time.'), findsOneWidget);
    verifyNever(() => queue.enqueue(any()));
    await env.unmount(tester);
  });

  testWidgets('a copy-protected book is refused with a reason', (tester) async {
    when(() => picker.pickPdf()).thenAnswer(
      (_) async =>
          BytesPdfSource('locked.azw', mobi6('<p>x</p>', encryption: 2)),
    );

    await tester.pumpWidget(buildTestApp(overrides: overrides()));
    await tester.tap(find.text('Open file'));
    await settleIo(tester);

    expect(
      find.text('This eBook is copy-protected (DRM) and cannot be opened.'),
      findsOneWidget,
    );
    expect(await env.db.select(env.db.books).get(), isEmpty);
    await env.unmount(tester);
  });

  testWidgets('a broken eBook says it could not be opened', (tester) async {
    when(() => picker.pickPdf()).thenAnswer(
      (_) async => BytesPdfSource('broken.epub', Uint8List.fromList([1, 2])),
    );

    await tester.pumpWidget(buildTestApp(overrides: overrides()));
    await tester.tap(find.text('Open file'));
    await settleIo(tester);

    expect(find.text('This eBook could not be opened.'), findsOneWidget);
    await env.unmount(tester);
  });
}
