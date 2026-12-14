import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Style of a reader text: the innermost span that sets a font size.
/// Reader blocks are `Text.rich` (selected through a `SelectionArea`),
/// whose style lives in the text span, not in the `Text` widget.
TextStyle readerTextStyle(WidgetTester tester, String text) {
  final finder = find.text(text);
  final widget = tester.widget(finder);
  final InlineSpan span;
  if (widget is Text) {
    if (widget.textSpan == null) return widget.style!;
    span = widget.textSpan!;
  } else {
    final editable = widget as EditableText;
    span = editable.controller.buildTextSpan(
      context: tester.element(finder),
      withComposing: false,
    );
  }
  // visitChildren skips style-only spans, so walk the tree directly.
  TextStyle? found;
  void walk(InlineSpan s) {
    if (s.style?.fontSize != null) found = s.style;
    s.visitDirectChildren((child) {
      walk(child);
      return true;
    });
  }

  walk(span);
  return found!;
}
