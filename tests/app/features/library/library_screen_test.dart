import 'package:drift/drift.dart' show Value;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart'
    show LinearProgressIndicator, ListView, Scrollable, TextField;
import 'package:mocktail/mocktail.dart';
import 'package:unpaged/core/database/app_database.dart';
import 'package:unpaged/core/pdf/pdf_adapter.dart';
import 'package:unpaged/features/progress/data/reading_position_repository.dart';
import 'package:unpaged/features/progress/domain/reading_position.dart';
import 'package:unpaged/features/reader/presentation/reader_screen.dart';

import '../../helpers/test_app.dart';
import '../../helpers/test_env.dart';

class _MockAdapter extends Mock implements PdfAdapter;

void main() {
  late TestEnv env;
  late _MockAdapter adapter;

  setUp(() {
    env = TestEnv();
    adapter = _MockAdapter();
    when(
      () => adapter.pageView(
        any(),
        controller: any(named: 'controller'),
        initialPage: any(named: 'initialPage'),
        onPageChanged: any(named: 'onPageChanged'),
        highlights: any(named: 'highlights'),
        selectionActions: any(named: 'selectionActions'),
        onHighlightTap: any(named: 'onHighlightTap'),
      ),
    ).thenAnswer((inv) => Text('pages:${inv.positionalArguments.first}'));
    when(() => adapter.inspect(any()))
        .thenAnswer((_) async => const PdfInfo(pageCount: 3));
  });

  tearDown(() => env.dispose());

  Future<void> addBook(String id, String title, int pages) => env.db
      .into(env.db.books)
      .insert(
        BooksCompanion.insert(
          id: id,
          title: title,
          pageCount: pages,
          importedAt: DateTime.utc(2026),
        ),
      );

  List<dynamic> overrides() => [
    ...env.overrides,
    pdfAdapterProvider.overrideWithValue(adapter),
  ];

  testWidgets('shows an empty state without books', (tester) async {
    await tester.pumpWidget(buildTestApp(overrides: overrides()));
    await settleIo(tester);

    expect(
      find.text(
        'Nothing here yet. Open a PDF, eBook or Markdown file to start.',
      ),
      findsOneWidget,
    );

    await env.unmount(tester);
  });

  testWidgets('the app bar links to the source code on GitHub', (tester) async {
    await tester.pumpWidget(buildTestApp(overrides: overrides()));
    await settleIo(tester);

    expect(find.byTooltip('Unpaged on GitHub'), findsOneWidget);

    await env.unmount(tester);
  });

  testWidgets('the button opens any file, not just PDFs', (tester) async {
    await tester.pumpWidget(buildTestApp(overrides: overrides()));
    await settleIo(tester);

    expect(find.text('Open file'), findsOneWidget);
    await env.unmount(tester);
  });

  Future<void> addBookAt(String id, String title, DateTime importedAt) => env.db
      .into(env.db.books)
      .insert(
        BooksCompanion.insert(
          id: id,
          title: title,
          pageCount: 1,
          importedAt: importedAt,
        ),
      );

  /// Eleven books from yesterday and one from January 2020.
  Future<void> addLongLibrary(WidgetTester tester) => tester.runAsync(() async {
    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    for (var i = 0; i < 11; i++) {
      await addBookAt('n$i', 'New $i', yesterday);
    }
    await addBookAt('old', 'Old Paper', DateTime(2020, 1, 15));
  });

  testWidgets('books are grouped; older months are folded away', (
    tester,
  ) async {
    await addLongLibrary(tester);
    await tester.pumpWidget(buildTestApp(overrides: overrides()));
    await settleIo(tester);

    expect(find.text('This week'), findsOneWidget);
    final list = find
        .descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(
      find.text('January 2020'),
      200,
      scrollable: list,
    );
    expect(find.text('Old Paper'), findsNothing);

    await tester.ensureVisible(find.text('January 2020'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('January 2020'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Old Paper'),
      200,
      scrollable: list,
    );
    expect(find.text('Old Paper'), findsOneWidget);
    await env.unmount(tester);
  });

  testWidgets('the search finds books in folded months', (tester) async {
    await addLongLibrary(tester);
    await tester.pumpWidget(buildTestApp(overrides: overrides()));
    await settleIo(tester);

    await tester.enterText(find.byType(TextField), 'old');
    await tester.pumpAndSettle();

    expect(find.text('Old Paper'), findsOneWidget);
    expect(find.text('New 1'), findsNothing);

    await tester.enterText(find.byType(TextField), 'nothing like this');
    await tester.pumpAndSettle();
    expect(find.text('No matching books.'), findsOneWidget);
    await env.unmount(tester);
  });

  testWidgets('section names are in German', (tester) async {
    await tester.runAsync(
      () => addBookAt('old', 'Old Paper', DateTime(2020, 3, 15)),
    );
    await tester.pumpWidget(
      buildTestApp(overrides: overrides(), locale: const Locale('de')),
    );
    await settleIo(tester);

    expect(find.text('März 2020'), findsOneWidget);
    expect(find.text('Datei öffnen'), findsOneWidget);
    await env.unmount(tester);
  });

  testWidgets('lists books with title and page count', (tester) async {
    await addBook('a', 'Paper One', 12);
    await addBook('b', 'Paper Two', 1);

    await tester.pumpWidget(
      buildTestApp(overrides: overrides(), locale: const Locale('de')),
    );
    await settleIo(tester);

    expect(find.text('Paper One'), findsOneWidget);
    expect(find.text('12 Seiten'), findsOneWidget);
    expect(find.text('1 Seite'), findsOneWidget);

    await env.unmount(tester);
  });

  testWidgets('shows the reflow progress of a book being prepared', (
    tester,
  ) async {
    await addBook('a', 'Paper One', 12);
    await env.db
        .update(env.db.books)
        .write(
          const BooksCompanion(
            reflowStatus: Value(ReflowStatus.running),
            reflowProgress: Value(0.4),
          ),
        );

    await tester.pumpWidget(buildTestApp(overrides: overrides()));
    await settleIo(tester);

    expect(find.text('12 pages · Preparing eBook … 40 %'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);

    await env.unmount(tester);
  });

  testWidgets('explains when a PDF has no text layer', (tester) async {
    await addBook('a', 'Scan', 3);
    await env.db
        .update(env.db.books)
        .write(const BooksCompanion(reflowStatus: Value(ReflowStatus.noText)));

    await tester.pumpWidget(
      buildTestApp(overrides: overrides(), locale: const Locale('de')),
    );
    await settleIo(tester);

    expect(
      find.text('3 Seiten · Kein Text – nur Originalansicht'),
      findsOneWidget,
    );

    await env.unmount(tester);
  });

  testWidgets('shows the reading progress', (tester) async {
    await addBook('a', 'Paper One', 12);
    await ReadingPositionRepository(env.db).save(
      'a',
      const ReadingPosition(
        view: ReadingView.original,
        page: 3,
        progress: 0.25,
      ),
    );

    await tester.pumpWidget(buildTestApp(overrides: overrides()));
    await settleIo(tester);

    expect(find.text('12 pages · 25 % read'), findsOneWidget);

    await env.unmount(tester);
  });

  testWidgets('continue reading: opens the last used eBook view', (
    tester,
  ) async {
    await addBook('a', 'Paper One', 12);
    await env.db
        .update(env.db.books)
        .write(const BooksCompanion(reflowStatus: Value(ReflowStatus.done)));
    await ReadingPositionRepository(env.db).save(
      'a',
      const ReadingPosition(view: ReadingView.ebook, page: 1, progress: 0.1),
    );

    await tester.pumpWidget(buildTestApp(overrides: overrides()));
    await settleIo(tester);
    await tester.tap(find.text('Paper One'));
    await settleIo(tester);

    expect(find.byType(ReaderScreen), findsOneWidget);

    await env.unmount(tester);
  });

  testWidgets('tapping a book opens its stored copy', (tester) async {
    await addBook('abc', 'Paper One', 12);

    await tester.pumpWidget(buildTestApp(overrides: overrides()));
    await settleIo(tester);
    await tester.tap(find.text('Paper One'));
    await settleIo(tester);

    expect(find.text('pages:${env.store.fileFor('abc').path}'), findsOneWidget);

    await env.unmount(tester);
  });

  testWidgets('delete asks first; cancel keeps the book', (tester) async {
    await addBook('abc', 'Paper One', 12);

    await tester.pumpWidget(buildTestApp(overrides: overrides()));
    await settleIo(tester);
    await tester.tap(find.byTooltip('Delete'));
    await tester.pumpAndSettle();

    expect(find.text('Delete “Paper One”?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await settleIo(tester);

    expect(find.text('Paper One'), findsOneWidget);

    await env.unmount(tester);
  });

  testWidgets('confirming delete removes the book', (tester) async {
    await addBook('abc', 'Paper One', 12);

    await tester.pumpWidget(buildTestApp(overrides: overrides()));
    await settleIo(tester);
    await tester.tap(find.byTooltip('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await settleIo(tester);

    expect(find.text('Paper One'), findsNothing);
    expect(await env.db.select(env.db.books).get(), isEmpty);

    await env.unmount(tester);
  });
}
