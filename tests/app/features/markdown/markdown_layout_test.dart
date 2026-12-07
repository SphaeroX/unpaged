import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:unpaged/features/markdown/domain/markdown_document.dart';
import 'package:unpaged/features/markdown/presentation/markdown_table.dart';
import 'package:unpaged/features/markdown/presentation/markdown_view.dart';
import 'package:unpaged/features/settings/domain/reader_settings.dart';
import 'package:unpaged/l10n/gen/app_localizations.dart';

const _wide = '''
| Model | Parameters | Context | Input | Output | Latency | Licence | Released |
|---|--:|--:|--:|--:|--:|:-:|---|
| Alpha-7 Large | 70 bn | 128000 | 3.00 | 15.00 | 420 ms | MIT | March 2026 |
| Beta Mini | 8 bn | 32000 | 0.25 | 1.25 | 95 ms | Apache-2.0 | January 2026 |
''';

const _narrow = '''
| Name | Count |
|------|------:|
| apples | 3 |
''';

const _longText = '''
| Key | Meaning |
|-----|---------|
| a | This is a long description that has to wrap over several lines because it does not fit next to the key on a phone. |
''';

/// Shows [source] the way the Markdown screen shows its blocks, on a
/// phone-sized surface.
Future<void> _pump(
  WidgetTester tester,
  String source, {
  Size size = const Size(412, 900),
  ValueChanged<String>? onLink,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final doc = parseMarkdown(source);
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(
        builder: (context) {
          final style = MarkdownStyle.of(context, ReaderSettings.defaults);
          return Scaffold(
            body: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              children: [
                for (final block in doc.blocks)
                  MarkdownBlockView(
                    block: block,
                    style: style,
                    onLink: onLink ?? (_) {},
                  ),
              ],
            ),
          );
        },
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('tables', () {
    testWidgets('a table that fits is shown as it is', (tester) async {
      await _pump(tester, _narrow);

      expect(find.byType(MarkdownTable), findsOneWidget);
      expect(find.byType(FittedBox), findsNothing);
      expect(find.text('Tap to enlarge'), findsNothing);
      expect(find.text('apples'), findsOneWidget);
    });

    testWidgets('long cell text wraps inside the screen', (tester) async {
      await _pump(tester, _longText);

      expect(find.byType(FittedBox), findsNothing);
      final table = tester.getRect(find.byType(Table));
      expect(table.right, lessThanOrEqualTo(412 - 20 + 0.5));
      final cell = find.textContaining('long description');
      expect(tester.getSize(cell).height, greaterThan(40));
    });

    testWidgets('a table too wide to wrap is scaled down like a picture', (
      tester,
    ) async {
      await _pump(tester, _wide);

      expect(find.byType(FittedBox), findsOneWidget);
      expect(find.text('Tap to enlarge'), findsOneWidget);
      // The whole table is visible: the last column too.
      final released = tester.getRect(find.text('Released'));
      expect(released.right, lessThanOrEqualTo(412 - 20 + 0.5));
    });

    testWidgets('tapping the picture opens it full size to zoom', (
      tester,
    ) async {
      await _pump(tester, _wide);

      await tester.tap(find.byType(FittedBox));
      await tester.pumpAndSettle();

      expect(find.byType(InteractiveViewer), findsOneWidget);
      expect(find.byType(FittedBox), findsNothing);
      expect(find.text('Released'), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(InteractiveViewer), findsNothing);
    });

    testWidgets('a link in the zoomed table leaves the zoom and follows it', (
      tester,
    ) async {
      final links = <String>[];
      await _pump(tester, '''
| A very long first column heading | Second | Third column | Fourth column | Fifth |
|---|---|---|---|---|
| [here](#x) | b | c | d | e |
''', onLink: links.add);
      expect(find.byType(FittedBox), findsOneWidget);
      await tester.tap(find.byType(FittedBox));
      await tester.pumpAndSettle();

      final text = tester.widget<Text>(find.text('here'));
      var tapped = false;
      text.textSpan!.visitChildren((span) {
        if (span is TextSpan && span.text == 'here' && !tapped) {
          tapped = true;
          (span.recognizer! as dynamic).onTap();
        }
        return true;
      });
      await tester.pumpAndSettle();

      expect(links, ['#x']);
      expect(find.byType(InteractiveViewer), findsNothing);
    });
  });

  group('code blocks', () {
    testWidgets('a line wider than the screen shows that it goes on', (
      tester,
    ) async {
      await _pump(
        tester,
        '```\n${'final someVeryLongName = anotherLongCall(' * 4}\n```\n',
      );

      expect(find.byKey(const ValueKey('code-more')), findsOneWidget);
    });

    testWidgets('the hint goes away at the end of the line', (tester) async {
      await _pump(
        tester,
        '```\n${'final someVeryLongName = anotherLongCall(' * 4}\n```\n',
      );

      // The middle of the long line is off screen; drag from a point on it.
      final line = tester.getRect(find.textContaining('someVeryLongName'));
      await tester.dragFrom(
        Offset(200, line.center.dy),
        const Offset(-3000, 0),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('code-more')), findsNothing);
    });

    testWidgets('short code shows no hint', (tester) async {
      await _pump(tester, '```\nx = 1\n```\n');

      expect(find.byKey(const ValueKey('code-more')), findsNothing);
    });

    testWidgets('code is set smaller than the text around it', (tester) async {
      await _pump(tester, 'Text\n\n```\nx = 1\n```\n');

      final body = tester.widget<Text>(find.text('Text'));
      final code = tester.widget<Text>(find.text('x = 1'));
      final bodySize = body.textSpan!.style!.fontSize!;
      final codeSize = code.textSpan!.style!.fontSize!;
      expect(codeSize, lessThanOrEqualTo(bodySize * 0.8 + 0.001));
    });
  });

  group('headings', () {
    double sizeOf(WidgetTester tester, String text) =>
        tester.widget<Text>(find.text(text)).textSpan!.style!.fontSize!;

    testWidgets('a top heading over many lines is set smaller', (tester) async {
      const long =
          'A very long top heading that runs over many lines on a phone '
          'screen and would fill half of it';
      await _pump(tester, '# Short\n\n# $long\n\n## Second\n\n## $long two\n');

      expect(sizeOf(tester, long), lessThan(sizeOf(tester, 'Short')));
      expect(sizeOf(tester, '$long two'), lessThan(sizeOf(tester, 'Second')));
      // Still bigger than the text and in order.
      expect(sizeOf(tester, long), greaterThan(18));
    });

    testWidgets('on a wide screen the same heading keeps its size', (
      tester,
    ) async {
      const long = 'A heading of moderate length that fits on wide screens';
      await _pump(tester, '# Short\n\n# $long\n', size: const Size(2000, 900));

      expect(sizeOf(tester, long), sizeOf(tester, 'Short'));
    });
  });

  testWidgets('deep lists stop indenting by the full step', (tester) async {
    await _pump(tester, '''
- one
  - two
    - three
      - four
        - five
''', size: const Size(1200, 900));

    double left(String text) => tester.getTopLeft(find.text(text)).dx;
    final step = left('two') - left('one');
    expect(left('four') - left('three'), lessThan(step));
    expect(left('five') - left('four'), lessThan(step));
    expect(left('five'), greaterThan(left('four')));
  });
}
