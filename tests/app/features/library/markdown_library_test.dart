import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Icons;
import 'package:mocktail/mocktail.dart';
import 'package:unpaged/core/database/app_database.dart';
import 'package:unpaged/core/files/book_format.dart';
import 'package:unpaged/core/files/pdf_picker.dart';
import 'package:unpaged/core/pdf/pdf_adapter.dart';
import 'package:unpaged/features/markdown/presentation/markdown_screen.dart';
import 'package:unpaged/features/progress/data/reading_position_repository.dart';
import 'package:unpaged/features/progress/domain/reading_position.dart';
import 'package:unpaged/features/reflow/domain/reflow_scheduler.dart';

import '../../helpers/test_app.dart';
import '../../helpers/test_env.dart';

class _MockPicker extends Mock implements PdfPicker;

class _MockAdapter extends Mock implements PdfAdapter;

class _MockQueue extends Mock implements ReflowQueue;

void main() {
  late TestEnv env;
  late _MockPicker picker;
  late _MockAdapter adapter;
  late _MockQueue queue;

  final notes = Uint8List.fromList(utf8.encode('# My Notes\n\nSome text.\n'));

  setUp(() {
    env = TestEnv();
    picker = _MockPicker();
    adapter = _MockAdapter();
    queue = _MockQueue();
    when(() => queue.start()).thenAnswer((_) async {});
  });

  tearDown(() => env.dispose());

  List<dynamic> overrides() => [
    ...env.overridesWith(queue: queue),
    pdfPickerProvider.overrideWithValue(picker),
    pdfAdapterProvider.overrideWithValue(adapter),
  ];

  Future<void> addMarkdownBook() async {
    await env.db
        .into(env.db.books)
        .insert(
          BooksCompanion.insert(
            id: 'abc',
            title: 'Notes',
            pageCount: 0,
            importedAt: DateTime.utc(2026),
            format: const Value(BookFormat.markdown),
            reflowStatus: const Value(ReflowStatus.done),
          ),
        );
    await env.store.write('abc', notes, BookFormat.markdown);
  }

  testWidgets('lists a Markdown file as such, without a page count', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await addMarkdownBook();
      await ReadingPositionRepository(env.db).save(
        'abc',
        const ReadingPosition(
          view: ReadingView.ebook,
          page: 1,
          blockId: 'm1',
          progress: 0.5,
        ),
      );
    });

    await tester.pumpWidget(buildTestApp(overrides: overrides()));
    await settleIo(tester);

    expect(find.text('Notes'), findsOneWidget);
    expect(find.text('Markdown · 50 % read'), findsOneWidget);
    expect(find.textContaining('pages'), findsNothing);
    expect(find.byIcon(Icons.article_outlined), findsOneWidget);

    await env.unmount(tester);
  });

  testWidgets('tapping a Markdown file opens it formatted', (tester) async {
    await tester.runAsync(addMarkdownBook);
    await tester.pumpWidget(buildTestApp(overrides: overrides()));
    await settleIo(tester);

    await tester.tap(find.text('Notes'));
    await settleIo(tester);

    expect(find.byType(MarkdownScreen), findsOneWidget);
    expect(find.text('My Notes'), findsOneWidget);
    expect(find.text('Some text.'), findsOneWidget);

    await env.unmount(tester);
  });

  testWidgets('a picked Markdown file is imported and opened right away', (
    tester,
  ) async {
    when(() => picker.pickPdf())
        .thenAnswer((_) async => BytesPdfSource('my_notes.md', notes));

    await tester.pumpWidget(buildTestApp(overrides: overrides()));
    await tester.tap(find.text('Open file'));
    await settleIo(tester);

    expect(find.byType(MarkdownScreen), findsOneWidget);
    expect(find.text('my notes'), findsOneWidget);
    expect(find.text('Some text.'), findsOneWidget);
    final book = await env.db.bookById(sha256.convert(notes).toString());
    expect(book!.format, BookFormat.markdown);
    verifyNever(() => queue.enqueue(any()));
    verifyNever(() => adapter.inspect(any()));

    await env.unmount(tester);
  });

  testWidgets('picking the same Markdown file again says so and opens it', (
    tester,
  ) async {
    when(() => picker.pickPdf())
        .thenAnswer((_) async => BytesPdfSource('notes.md', notes));
    await tester.runAsync(
      () => env.store.write(
        sha256.convert(notes).toString(),
        notes,
        BookFormat.markdown,
      ),
    );
    await env.db
        .into(env.db.books)
        .insert(
          BooksCompanion.insert(
            id: sha256.convert(notes).toString(),
            title: 'Notes',
            pageCount: 0,
            importedAt: DateTime.utc(2026),
            format: const Value(BookFormat.markdown),
            reflowStatus: const Value(ReflowStatus.done),
          ),
        );

    await tester.pumpWidget(
      buildTestApp(overrides: overrides(), locale: const Locale('de')),
    );
    await tester.tap(find.text('Datei öffnen'));
    await settleIo(tester);

    expect(
      find.text('Dieses Dokument ist bereits in deiner Bibliothek.'),
      findsOneWidget,
    );
    expect(find.byType(MarkdownScreen), findsOneWidget);

    await env.unmount(tester);
  });

  testWidgets('a broken Markdown file gets its own error message', (
    tester,
  ) async {
    when(() => picker.pickPdf()).thenAnswer(
      (_) async => BytesPdfSource('x.md', Uint8List.fromList([0, 1, 2, 0])),
    );

    await tester.pumpWidget(buildTestApp(overrides: overrides()));
    await tester.tap(find.text('Open file'));
    await settleIo(tester);

    expect(
      find.text('This Markdown file could not be opened.'),
      findsOneWidget,
    );
    expect(find.byType(MarkdownScreen), findsNothing);

    await env.unmount(tester);
  });

  testWidgets('deleting a Markdown file asks without mentioning a PDF', (
    tester,
  ) async {
    await tester.runAsync(addMarkdownBook);
    await tester.pumpWidget(buildTestApp(overrides: overrides()));
    await settleIo(tester);

    await tester.tap(find.byTooltip('Delete'));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'The copy of the file and all its data are removed from the app.',
      ),
      findsOneWidget,
    );

    await env.unmount(tester);
  });
}
