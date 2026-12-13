import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:unpaged/core/database/app_database.dart';
import 'package:unpaged/core/files/book_format.dart';
import 'package:unpaged/features/annotations/data/annotation_repository.dart';
import 'package:unpaged/features/annotations/domain/annotation.dart';
import 'package:unpaged/features/markdown/presentation/markdown_screen.dart';
import 'package:unpaged/features/progress/data/reading_position_repository.dart';
import 'package:unpaged/features/progress/domain/reading_position.dart';

import '../../helpers/menu.dart';
import '../../helpers/test_app.dart';
import '../../helpers/test_env.dart';

const _source =
    '# Titel\n\nErster Absatz hier.\n\n- Punkt eins\n- Punkt zwei\n';

/// The span of [part] inside the text widget showing [whole].
TextSpan _spanOf(WidgetTester tester, String whole, String part) {
  final widget = tester.widget<Text>(find.text(whole));
  TextSpan? found;
  void walk(InlineSpan span) {
    if (span is TextSpan && span.text == part) found ??= span;
    span.visitDirectChildren((child) {
      walk(child);
      return true;
    });
  }

  walk(widget.textSpan!);
  return found!;
}

void main() {
  late TestEnv env;

  setUp(() => env = TestEnv());
  tearDown(() => env.dispose());

  Future<void> open(WidgetTester tester) async {
    await tester.runAsync(() async {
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
      await env.store.write(
        'abc',
        Uint8List.fromList(utf8.encode(_source)),
        BookFormat.markdown,
      );
    });
    await tester.pumpWidget(
      buildTestApp(
        overrides: env.overrides,
        home: const MarkdownScreen(bookId: 'abc', title: 'Notes'),
      ),
    );
    await settleIo(tester);
  }

  Future<List<Annotation>> stored(WidgetTester tester) async =>
      (await tester.runAsync(
        () => AnnotationRepository(env.db).list('abc', ReadingView.ebook),
      ))!;

  Future<void> addHighlight(WidgetTester tester) => tester.runAsync(
    () => AnnotationRepository(env.db).add(
      'abc',
      const AnnotationDraft(
        view: ReadingView.ebook,
        page: 1,
        blockId: 'm1',
        start: 7,
        end: 13,
        quote: 'Absatz',
        prefix: 'Erster ',
        suffix: ' hier.',
      ),
    ),
  );

  testWidgets('selected text in a list item can be highlighted', (
    tester,
  ) async {
    await open(tester);

    await tester.longPressAt(
      tester.getTopLeft(find.text('Punkt zwei')) + const Offset(8, 8),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Highlight'));
    await settleIo(tester);

    final list = await stored(tester);
    expect(list, hasLength(1));
    expect(list.single.blockId, 'm2');
    expect(list.single.quote, 'Punkt');
    // The block text is "Punkt eins\nPunkt zwei".
    expect((list.single.start, list.single.end), (11, 16));
    expect(
      _spanOf(tester, 'Punkt zwei', 'Punkt').style?.backgroundColor,
      isNotNull,
    );
    expect(
      _spanOf(tester, 'Punkt eins', 'Punkt eins').style?.backgroundColor,
      isNull,
    );
    await env.unmount(tester);
  });

  testWidgets('a highlight is shown and opens when tapped', (tester) async {
    await addHighlight(tester);
    await open(tester);

    final span = _spanOf(tester, 'Erster Absatz hier.', 'Absatz');
    expect(span.style?.backgroundColor, isNotNull);

    (span.recognizer! as TapGestureRecognizer).onTap!();
    await tester.pumpAndSettle();
    expect(find.text('Note'), findsOneWidget);
    expect(find.text('Delete'), findsOneWidget);
    await env.unmount(tester);
  });

  testWidgets('the highlights list names the section and jumps there', (
    tester,
  ) async {
    await addHighlight(tester);
    await open(tester);

    await chooseFromMenu(tester, 'Highlights');
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ListTile, 'Absatz'), findsOneWidget);
    expect(find.widgetWithText(ListTile, 'Titel'), findsOneWidget);

    await tester.tap(find.widgetWithText(ListTile, 'Absatz'));
    await settleIo(tester);

    final position = await tester.runAsync(
      () => ReadingPositionRepository(env.db).load('abc', ReadingView.ebook),
    );
    expect(position?.blockId, 'm1');
    await env.unmount(tester);
  });
}
