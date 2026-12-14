// HTML fixtures are split into adjacent strings at tag boundaries, where
// no whitespace belongs.
// ignore_for_file: missing_whitespace_between_adjacent_strings
// ignore_for_file: no_adjacent_strings_in_list

import 'package:drift/drift.dart' show Value;
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:unpaged/core/database/app_database.dart';
import 'package:unpaged/core/files/book_format.dart';
import 'package:unpaged/core/platform/external_link_channel.dart';
import 'package:unpaged/features/annotations/data/annotation_repository.dart';
import 'package:unpaged/features/annotations/domain/annotation.dart';
import 'package:unpaged/features/ebook/domain/ebook_document.dart';
import 'package:unpaged/features/ebook/domain/ebook_parser.dart';
import 'package:unpaged/features/ebook/presentation/ebook_screen.dart';
import 'package:unpaged/features/progress/data/reading_position_repository.dart';
import 'package:unpaged/features/progress/domain/reading_position.dart';
import 'package:unpaged/features/search/presentation/search_hit_bar.dart';

import '../../helpers/ebook_files.dart';
import '../../helpers/menu.dart';
import '../../helpers/selection.dart';
import '../../helpers/test_app.dart';
import '../../helpers/test_env.dart';

/// The text span shown by the text containing [text].
TextSpan _spanOf(WidgetTester tester, String text) => richSpanOf(tester, text);

/// Taps the link [label] inside the block showing [whole].
void _tapLink(WidgetTester tester, String whole, String label) {
  TapGestureRecognizer? recognizer;
  _spanOf(tester, whole).visitChildren((span) {
    if (span is TextSpan && span.text == label) {
      recognizer ??= span.recognizer as TapGestureRecognizer?;
    }
    return true;
  });
  recognizer!.onTap!();
}

final _chapters = [
  '<h1>Chapter One</h1>'
      '<p>Opening with <b>bold</b> words and <a href="ch2.xhtml#end">a jump</a>'
      ' and <a href="https://example.org/">the web</a>.</p>'
      '<ul><li>First point</li></ul>'
      '<p><img src="../Images/pic.png" alt="A picture"/></p>'
      '${[for (var i = 1; i <= 60; i++) '<p>Filler paragraph $i.</p>'].join()}',
  '<h1>Chapter Two</h1><p>Middle text.</p>'
      '${[for (var i = 1; i <= 60; i++) '<p>More filler $i.</p>'].join()}'
      '<p id="end">The needle is here.</p>',
];

void main() {
  late TestEnv env;

  setUp(() => env = TestEnv());
  tearDown(() => env.dispose());

  final extra = [
    ebookParserProvider.overrideWithValue(
      (bytes, format) async => parseEbook(bytes, format),
    ),
  ];

  Future<void> addBook() async {
    await env.db
        .into(env.db.books)
        .insert(
          BooksCompanion.insert(
            id: 'abc',
            title: 'Novel',
            pageCount: 0,
            importedAt: DateTime.utc(2026),
            format: const Value(BookFormat.epub),
            reflowStatus: const Value(ReflowStatus.done),
          ),
        );
    await env.store.write(
      'abc',
      simpleEpub(_chapters, extra: {'Images/pic.png': tinyPng}),
      BookFormat.epub,
    );
  }

  Future<void> pumpScreen(WidgetTester tester, {String? initialBlockId}) async {
    await tester.pumpWidget(
      buildTestApp(
        overrides: [...env.overrides, ...extra],
        home: EbookScreen(
          bookId: 'abc',
          title: 'Novel',
          format: BookFormat.epub,
          initialBlockId: initialBlockId,
        ),
      ),
    );
    await settleIo(tester);
  }

  testWidgets('shows headings, formatted text, list items and pictures', (
    tester,
  ) async {
    await tester.runAsync(addBook);
    await pumpScreen(tester);

    expect(find.text('Chapter One'), findsOneWidget);
    expect(find.text('First point'), findsOneWidget);
    var bold = false;
    _spanOf(
      tester,
      'Opening with bold words and a jump and the web.',
    ).visitChildren((span) {
      if (span is TextSpan && span.text == 'bold') {
        bold = span.style?.fontWeight == FontWeight.w700;
      }
      return true;
    });
    expect(bold, isTrue);
    final image = tester.widget<Image>(find.byType(Image));
    expect((image.image as MemoryImage).bytes, tinyPng);
    expect(find.bySemanticsLabel('A picture'), findsOneWidget);

    await env.unmount(tester);
  });

  testWidgets('tapping a picture opens it full screen', (tester) async {
    await tester.runAsync(addBook);
    await pumpScreen(tester);

    await tester.tap(find.byType(Image));
    await tester.pumpAndSettle();

    expect(find.byType(InteractiveViewer), findsOneWidget);
    await env.unmount(tester);
  });

  testWidgets('links inside the book jump; web links open the browser', (
    tester,
  ) async {
    final opened = <Object?>[];
    const channel = MethodChannel(ExternalLinkChannel.channelName);
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      opened.add((call.arguments as Map)['url']);
      return true;
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        null,
      ),
    );
    await tester.runAsync(addBook);
    await pumpScreen(tester);
    const opening = 'Opening with bold words and a jump and the web.';

    _tapLink(tester, opening, 'the web');
    await settleIo(tester);
    expect(opened, ['https://example.org/']);

    _tapLink(tester, opening, 'a jump');
    await settleIo(tester);
    expect(find.text('The needle is here.'), findsOneWidget);
    expect(find.text('Chapter One'), findsNothing);

    await env.unmount(tester);
  });

  testWidgets('the table of contents jumps to a chapter', (tester) async {
    await tester.runAsync(addBook);
    await pumpScreen(tester);

    await chooseFromMenu(tester, 'Contents');
    await tester.pumpAndSettle();
    expect(find.text('Chapter One'), findsWidgets);
    await tester.tap(find.text('Chapter Two').last);
    await settleIo(tester);

    expect(find.text('Middle text.'), findsOneWidget);
    expect(find.text('Chapter One'), findsNothing);
    await env.unmount(tester);
  });

  testWidgets('search names hits after their chapter and steps through them', (
    tester,
  ) async {
    await tester.runAsync(addBook);
    await pumpScreen(tester);

    await chooseFromMenu(tester, 'Search');
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'needle');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();

    expect(find.text('Chapter Two'), findsOneWidget);
    await tester.tap(find.text('Chapter Two'));
    await settleIo(tester);

    expect(find.text('The needle is here.'), findsOneWidget);
    expect(find.byType(SearchHitBar), findsOneWidget);
    await env.unmount(tester);
  });

  testWidgets('resumes at the saved block and saves where reading stops', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await addBook();
      await ReadingPositionRepository(env.db).save(
        'abc',
        const ReadingPosition(
          view: ReadingView.ebook,
          page: 1,
          blockId: 'e40',
          progress: 0.3,
        ),
      );
    });
    await pumpScreen(tester);

    expect(find.text('Filler paragraph 37.'), findsOneWidget);
    expect(find.text('Chapter One'), findsNothing);

    await tester.drag(find.byType(Scrollable).first, const Offset(0, -2000));
    await settleIo(tester);
    final saved = await tester.runAsync(
      () => ReadingPositionRepository(env.db).load('abc', ReadingView.ebook),
    );
    expect(int.parse(saved!.blockId!.substring(1)), greaterThan(40));
    await env.unmount(tester);
  });

  testWidgets('a selection can be highlighted', (tester) async {
    await tester.runAsync(addBook);
    await pumpScreen(tester);

    await selectWords(tester, 'First point', 6);
    await tester.tap(find.text('Highlight'));
    await settleIo(tester);

    final saved = (await tester.runAsync(
      () => AnnotationRepository(env.db).list('abc', ReadingView.ebook),
    ))!;
    expect(saved.single.quote, 'point');
    expect(saved.single.blockId, 'e2');
    expect(saved.single.engineVersion, ebookParserVersion);

    // The highlight is drawn behind its text.
    Color? background;
    _spanOf(tester, 'First point').visitChildren((span) {
      if (span is TextSpan && span.text == 'point') {
        background = span.style?.backgroundColor;
      }
      return true;
    });
    expect(background, isNotNull);
    await env.unmount(tester);
  });

  testWidgets('a selection over several paragraphs highlights each part', (
    tester,
  ) async {
    await tester.runAsync(addBook);
    await pumpScreen(tester);

    await selectWords(
      tester,
      'Chapter One',
      8,
      toText: 'First point',
      toIndex: 1,
    );
    await tester.tap(find.text('Highlight'));
    await settleIo(tester);

    final saved = (await tester.runAsync(
      () => AnnotationRepository(env.db).list('abc', ReadingView.ebook),
    ))!;
    expect(
      {for (final a in saved) a.blockId: a.quote},
      {
        'e0': 'One',
        'e1': 'Opening with bold words and a jump and the web.',
        'e2': 'First',
      },
    );
    await env.unmount(tester);
  });

  testWidgets('the highlights list names the chapter and jumps there', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await addBook();
      await AnnotationRepository(env.db).add(
        'abc',
        const AnnotationDraft(
          view: ReadingView.ebook,
          page: 1,
          blockId: 'e126',
          start: 4,
          end: 10,
          quote: 'needle',
          engineVersion: ebookParserVersion,
        ),
      );
    });
    await pumpScreen(tester);

    await chooseFromMenu(tester, 'Highlights');
    await tester.pumpAndSettle();
    expect(find.text('Chapter Two'), findsOneWidget);
    await tester.tap(find.text('needle'));
    await settleIo(tester);

    expect(find.text('The needle is here.'), findsOneWidget);
    await env.unmount(tester);
  });

  testWidgets('says so when the book is missing', (tester) async {
    await pumpScreen(tester);

    expect(find.text('This eBook is missing or damaged.'), findsOneWidget);
    await env.unmount(tester);
  });
}
