import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:unpaged/core/database/app_database.dart';
import 'package:unpaged/core/files/book_format.dart';
import 'package:unpaged/core/platform/external_link_channel.dart';
import 'package:unpaged/features/markdown/presentation/markdown_screen.dart';
import 'package:unpaged/features/markdown/presentation/markdown_view.dart';
import 'package:unpaged/features/progress/data/reading_position_repository.dart';
import 'package:unpaged/features/progress/domain/reading_position.dart';
import 'package:unpaged/features/settings/data/settings_repository.dart';
import 'package:unpaged/features/settings/domain/reader_settings.dart';

import '../../helpers/menu.dart';
import '../../helpers/test_app.dart';
import '../../helpers/test_env.dart';

const _sample = '''
# Big Title

Body with **strong** and *soft* words, `code` and a [site](https://example.com/x).

## Details

- first point
- [x] finished task
- [ ] open task

1. step one
2. step two

> A wise quote.

```dart
final answer = 42;
```

| Name | Count |
|------|------:|
| apples | 3 |

---

See [the details](#details).
''';

/// The style in effect for [part] inside the text widget showing [whole].
TextStyle _styleOf(WidgetTester tester, String whole, String part) {
  final widget = tester.widget<Text>(find.text(whole));
  TextStyle? found;
  void walk(InlineSpan span, TextStyle inherited) {
    final style = inherited.merge(span.style);
    if (span is TextSpan && (span.text ?? '').contains(part)) found ??= style;
    span.visitDirectChildren((child) {
      walk(child, style);
      return true;
    });
  }

  walk(widget.textSpan!, widget.style ?? const TextStyle());
  return found!;
}

/// Taps the link [label] inside the text widget showing [whole].
void _tapLink(WidgetTester tester, String whole, String label) {
  final widget = tester.widget<Text>(find.text(whole));
  TapGestureRecognizer? recognizer;
  void walk(InlineSpan span) {
    if (span is TextSpan && span.text == label) {
      recognizer ??= span.recognizer as TapGestureRecognizer?;
    }
    span.visitDirectChildren((child) {
      walk(child);
      return true;
    });
  }

  walk(widget.textSpan!);
  recognizer!.onTap!();
}

void main() {
  late TestEnv env;

  setUp(() => env = TestEnv());
  tearDown(() => env.dispose());

  Future<void> addBook(String source, {String id = 'abc'}) async {
    await env.db
        .into(env.db.books)
        .insert(
          BooksCompanion.insert(
            id: id,
            title: 'Notes',
            pageCount: 0,
            importedAt: DateTime.utc(2026),
            format: const Value(BookFormat.markdown),
            reflowStatus: const Value(ReflowStatus.done),
          ),
        );
    await env.store.write(
      id,
      Uint8List.fromList(utf8.encode(source)),
      BookFormat.markdown,
    );
  }

  Future<void> pumpScreen(
    WidgetTester tester, {
    List<dynamic> extra = const [],
  }) async {
    await tester.pumpWidget(
      buildTestApp(
        overrides: [...env.overrides, ...extra],
        home: const MarkdownScreen(bookId: 'abc', title: 'Notes'),
      ),
    );
    await settleIo(tester);
  }

  const body = 'Body with strong and soft words, code and a site.';

  testWidgets('shows headings, emphasis and code with their own styles', (
    tester,
  ) async {
    await tester.runAsync(() => addBook(_sample));
    await pumpScreen(tester);

    expect(find.text('Notes'), findsOneWidget);
    final title = _styleOf(tester, 'Big Title', 'Big Title');
    final sub = _styleOf(tester, 'Details', 'Details');
    final plain = _styleOf(tester, body, 'Body with');
    expect(title.fontSize, greaterThan(sub.fontSize!));
    expect(sub.fontSize, greaterThan(plain.fontSize!));
    expect(title.fontWeight, FontWeight.w700);
    expect(_styleOf(tester, body, 'strong').fontWeight, FontWeight.w700);
    expect(_styleOf(tester, body, 'soft').fontStyle, FontStyle.italic);
    expect(_styleOf(tester, body, 'code').fontFamily, 'monospace');
    expect(_styleOf(tester, body, 'site').decoration, TextDecoration.underline);
    // No Markdown syntax is left over.
    expect(find.textContaining('**'), findsNothing);
    expect(find.textContaining('# '), findsNothing);

    await env.unmount(tester);
  });

  testWidgets('shows lists, tasks, quotes, code blocks, tables and rules', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 6000);
    addTearDown(tester.view.reset);
    await tester.runAsync(() => addBook(_sample));
    await pumpScreen(tester);

    expect(find.byType(MarkdownBullet), findsOneWidget);
    expect(find.text('first point'), findsOneWidget);
    expect(find.byIcon(Icons.check_box_outlined), findsOneWidget);
    expect(find.byIcon(Icons.check_box_outline_blank), findsOneWidget);
    expect(find.text('1.'), findsOneWidget);
    expect(find.text('2.'), findsOneWidget);
    expect(find.text('A wise quote.'), findsOneWidget);
    expect(
      _styleOf(tester, 'final answer = 42;', 'answer').fontFamily,
      'monospace',
    );
    expect(find.byType(Table), findsOneWidget);
    expect(find.text('apples'), findsOneWidget);
    expect(_styleOf(tester, 'Name', 'Name').fontWeight, FontWeight.w700);
    expect(find.byType(Divider), findsOneWidget);

    await env.unmount(tester);
  });

  testWidgets('uses the reading settings', (tester) async {
    await tester.runAsync(() async {
      await addBook(_sample);
      await SettingsRepository(env.db).save(
        ReaderSettings.defaults.copyWith(
          font: ReaderFont.atkinson,
          fontSize: 24,
          lineHeight: 1.8,
        ),
      );
    });
    await pumpScreen(tester);

    final plain = _styleOf(tester, body, 'Body with');
    expect(plain.fontSize, 24);
    expect(plain.height, 1.8);
    expect(plain.fontFamily, 'AtkinsonHyperlegible');

    await chooseFromMenu(tester, 'Reading settings');
    await settleIo(tester);
    expect(find.text('Text size'), findsOneWidget);

    await env.unmount(tester);
  });

  testWidgets('offers only actions that fit a Markdown file', (tester) async {
    await tester.runAsync(() => addBook(_sample));
    await pumpScreen(tester);

    await tester.tap(find.byTooltip('More options'));
    await tester.pumpAndSettle();

    expect(find.text('Search'), findsOneWidget);
    expect(find.text('Reading settings'), findsOneWidget);
    expect(find.text('Original view'), findsNothing);
    expect(find.text('Share PDF'), findsNothing);

    await env.unmount(tester);
  });

  testWidgets('web links open in the browser', (tester) async {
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
    await tester.runAsync(() => addBook(_sample));
    await pumpScreen(tester);

    _tapLink(tester, body, 'site');
    await settleIo(tester);

    expect(opened, ['https://example.com/x']);

    await env.unmount(tester);
  });

  testWidgets('a link that cannot be opened says so', (tester) async {
    await tester.runAsync(() => addBook('Go to [files](ftp://example.com).'));
    await pumpScreen(tester);

    _tapLink(tester, 'Go to files.', 'files');
    await settleIo(tester);

    expect(find.text('No app found to open the link.'), findsOneWidget);

    await env.unmount(tester);
  });

  String longDoc() => [
    '[Jump to the end](#the-end)',
    for (var i = 1; i <= 80; i++) 'Paragraph number $i.',
    '# The End',
    'Last words with a needle in them.',
  ].join('\n\n');

  testWidgets('links to a heading jump there', (tester) async {
    await tester.runAsync(() => addBook(longDoc()));
    await pumpScreen(tester);
    expect(find.text('The End'), findsNothing);

    _tapLink(tester, 'Jump to the end', 'Jump to the end');
    await settleIo(tester);

    expect(find.text('The End'), findsOneWidget);
    expect(find.text('Jump to the end'), findsNothing);

    await env.unmount(tester);
  });

  testWidgets('search lists hits under their heading and jumps to one', (
    tester,
  ) async {
    await tester.runAsync(() => addBook(longDoc()));
    await pumpScreen(tester);

    await chooseFromMenu(tester, 'Search');
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'needle');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();

    expect(find.text('The End'), findsOneWidget);
    expect(find.textContaining('Page'), findsNothing);
    await tester.tap(find.text('The End'));
    await settleIo(tester);

    expect(find.text('Last words with a needle in them.'), findsOneWidget);
    expect(find.text('Paragraph number 1.'), findsNothing);

    await env.unmount(tester);
  });

  testWidgets('resumes at the saved block', (tester) async {
    await tester.runAsync(() async {
      await addBook(longDoc());
      await ReadingPositionRepository(env.db).save(
        'abc',
        const ReadingPosition(
          view: ReadingView.ebook,
          page: 1,
          blockId: 'm60',
          progress: 0.7,
        ),
      );
    });
    await pumpScreen(tester);

    expect(find.text('Paragraph number 60.'), findsOneWidget);
    expect(find.text('Paragraph number 1.'), findsNothing);

    await env.unmount(tester);
  });

  testWidgets('scrolling saves the block at the top', (tester) async {
    await tester.runAsync(() => addBook(longDoc()));
    await pumpScreen(tester);

    await tester.drag(find.byType(Scrollable).first, const Offset(0, -3000));
    await settleIo(tester);

    final saved = await tester.runAsync(
      () => ReadingPositionRepository(env.db).load('abc', ReadingView.ebook),
    );
    expect(saved, isNotNull);
    expect(int.parse(saved!.blockId!.substring(1)), greaterThan(5));
    expect(saved.progress, inExclusiveRange(0, 1));

    await env.unmount(tester);
  });

  testWidgets('says so when the file is missing', (tester) async {
    await pumpScreen(tester);

    expect(
      find.text('This Markdown file is missing or damaged.'),
      findsOneWidget,
    );

    await env.unmount(tester);
  });

  testWidgets('describes images instead of loading them', (tester) async {
    await tester.runAsync(
      () => addBook('![A chart](https://example.com/c.png)\n'),
    );
    await pumpScreen(tester);

    expect(find.textContaining('A chart'), findsOneWidget);
    expect(find.byIcon(Icons.image_outlined), findsOneWidget);
    expect(find.byType(Image), findsNothing);

    await env.unmount(tester);
  });
}
