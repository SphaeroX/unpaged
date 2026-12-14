import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// The text span shown by the `Text.rich` whose plain text is [text].
TextSpan richSpanOf(WidgetTester tester, String text) =>
    tester.widget<Text>(find.text(text)).textSpan! as TextSpan;

/// Screen position of character [index] in the text showing [text]
/// (slightly right of its left edge, in the middle of its line).
Offset charPosition(WidgetTester tester, String text, int index) {
  final finder = find.descendant(
    of: find.text(text),
    matching: find.byType(RichText),
  );
  final paragraph = tester.renderObject<RenderParagraph>(finder.first);
  final caret = paragraph.getOffsetForCaret(
    TextPosition(offset: index),
    Rect.zero,
  );
  final height = paragraph.getFullHeightForCaret(TextPosition(offset: index));
  return paragraph.localToGlobal(caret + Offset(2, height / 2));
}

/// Selects like a user inside a `SelectionArea`: long-presses the word
/// at [index] of [text] and, with [toText], drags on to the word at
/// [toIndex] of [toText] (word by word, as on Android). The toolbar is
/// then shown.
Future<void> selectWords(
  WidgetTester tester,
  String text,
  int index, {
  String? toText,
  int toIndex = 0,
}) async {
  final start = charPosition(tester, text, index);
  final gesture = await tester.startGesture(start);
  await tester.pump(kLongPressTimeout + const Duration(milliseconds: 100));
  if (toText != null) {
    await gesture.moveTo(charPosition(tester, toText, toIndex));
    await tester.pump();
  }
  await gesture.up();
  await tester.pumpAndSettle();
}
