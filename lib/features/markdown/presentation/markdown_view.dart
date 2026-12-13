import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:unpaged/features/markdown/domain/markdown_document.dart';
import 'package:unpaged/features/markdown/presentation/markdown_table.dart';
import 'package:unpaged/features/settings/domain/reader_settings.dart';
import 'package:unpaged/l10n/gen/app_localizations.dart';

/// Text styles, colours and distances of a Markdown document, derived from
/// the reading settings and the theme.
@immutable
class MarkdownStyle {
  const new({
    required this.body,
    required this.scheme,
    required this.gap,
    this.depth = 0,
  });

  factory of(BuildContext context, ReaderSettings settings) {
    final theme = Theme.of(context);
    return MarkdownStyle(
      body: theme.textTheme.bodyLarge!.copyWith(
        fontFamily: settings.font.family,
        fontSize: settings.fontSize,
        height: settings.lineHeight,
      ),
      scheme: theme.colorScheme,
      gap: settings.fontSize * 0.7,
    );
  }

  /// Font family of code; resolved by the platform.
  static const monospace = 'monospace';

  final TextStyle body;
  final ColorScheme scheme;

  /// Distance below a block.
  final double gap;

  /// Nesting depth of lists, for the bullet shape.
  final int depth;

  double get size => body.fontSize!;

  TextStyle get code =>
      body.copyWith(fontFamily: monospace, fontSize: size * 0.8, height: 1.45);

  /// Inside list items blocks stand closer together.
  MarkdownStyle get inList => MarkdownStyle(
    body: body,
    scheme: scheme,
    gap: size * 0.3,
    depth: depth + 1,
  );

  /// Quoted text is set back a little.
  MarkdownStyle get quoted => MarkdownStyle(
    body: body.copyWith(color: scheme.onSurfaceVariant),
    scheme: scheme,
    gap: gap,
    depth: depth,
  );
}

/// A highlighted range of a text; tapping it calls `onTap`.
typedef MdMark = ({int start, int end, Color color, VoidCallback? onTap});

/// Highlights of one block, with offsets in its [blockText], and where
/// the selection of each of its texts is reported.
class MdBlockMarks {
  const new({this.marks = const [], this.selectionAt});

  final List<MdMark> marks;

  /// The notifier for the selection inside the text that starts at this
  /// offset of the block text; `null` reports nothing.
  final SelectionListenerNotifier Function(int offset)? selectionAt;
}

/// One block of a Markdown document, formatted.
class MarkdownBlockView extends StatelessWidget {
  const new({
    required this.block,
    required this.style,
    required this.onLink,
    this.marks,
    this.textOffset = 0,
    super.key,
  });

  final MdBlock block;
  final MarkdownStyle style;

  /// Called with the target of a tapped link.
  final ValueChanged<String> onLink;

  /// Highlights and selection reporting of the whole top-level block.
  final MdBlockMarks? marks;

  /// Where this (nested) block's text starts in the top-level block text.
  final int textOffset;

  /// The highlights inside a text starting at [offset] with [length]
  /// characters, relative to that text.
  List<MdMark> _marksIn(int offset, int length) => [
    for (final m in marks?.marks ?? const <MdMark>[])
      if (m.end > offset && m.start < offset + length)
        (
          start: m.start - offset,
          end: m.end - offset,
          color: m.color,
          onTap: m.onTap,
        ),
  ];

  MarkdownText _leaf(
    List<MdInline> inlines, {
    required MarkdownStyle style,
    TextStyle? base,
  }) => MarkdownText(
    inlines,
    style: style,
    onLink: onLink,
    base: base,
    marks: _marksIn(textOffset, blockText(block).length),
    selection: marks?.selectionAt?.call(textOffset),
  );

  /// The views of [children], whose texts are joined with line breaks
  /// starting at [first] of the block text.
  List<Widget> _nested(List<MdBlock> children, MarkdownStyle style, int first) {
    var offset = first;
    return [
      for (final b in children)
        MarkdownBlockView(
          block: b,
          style: style,
          onLink: onLink,
          marks: marks,
          textOffset: (offset, offset += blockText(b).length + 1).$1,
        ),
    ];
  }

  static const _headingScale = [1.6, 1.35, 1.2, 1.1, 1.0, 0.9];

  /// For top headings that would run over more than two lines.
  static const _longHeadingScale = [1.3, 1.2, 1.2, 1.1, 1.0, 0.9];

  @override
  Widget build(BuildContext context) {
    final size = style.size;
    final bottom = EdgeInsets.only(bottom: style.gap);
    switch (block) {
      case MdHeading(:final level, :final inlines):
        final scaler = MediaQuery.textScalerOf(context);
        TextStyle headingStyle(List<double> scales) => style.body.copyWith(
          fontSize: size * scales[(level - 1).clamp(0, 5)],
          fontWeight: FontWeight.w700,
          height: 1.25,
          color: level == 6 ? style.scheme.onSurfaceVariant : null,
        );
        return Padding(
          padding: EdgeInsets.only(top: size * 0.5, bottom: size * 0.4),
          child: LayoutBuilder(
            builder: (context, constraints) {
              var base = headingStyle(_headingScale);
              if (level <= 2) {
                // A long title should not fill half the screen.
                final painter = TextPainter(
                  text: TextSpan(
                    text: inlines.map((i) => i.text).join(),
                    style: base,
                  ),
                  textDirection: TextDirection.ltr,
                  textScaler: scaler,
                )..layout(maxWidth: constraints.maxWidth);
                if (painter.computeLineMetrics().length > 2) {
                  base = headingStyle(_longHeadingScale);
                }
                painter.dispose();
              }
              return _leaf(inlines, style: style, base: base);
            },
          ),
        );
      case MdParagraph(:final inlines):
        return Padding(
          padding: bottom,
          child: _leaf(inlines, style: style),
        );
      case MdCodeBlock(:final code):
        return Padding(
          padding: bottom,
          child: _CodeBlock(code: code, style: style),
        );
      case MdQuote(:final blocks, :final label):
        final inner = style.quoted;
        return Padding(
          padding: bottom,
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: Border(
                left: BorderSide(
                  color: label == null
                      ? style.scheme.outlineVariant
                      : style.scheme.primary,
                  width: 4,
                ),
              ),
            ),
            child: Padding(
              padding: EdgeInsets.only(left: size * 0.8, top: 2),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (label != null)
                    Padding(
                      padding: EdgeInsets.only(bottom: size * 0.3),
                      child: Text(
                        label,
                        style: style.body.copyWith(
                          fontWeight: FontWeight.w700,
                          color: style.scheme.primary,
                        ),
                      ),
                    ),
                  ..._nested(
                    blocks,
                    inner,
                    textOffset + (label == null ? 0 : label.length + 1),
                  ),
                ],
              ),
            ),
          ),
        );
      case MdList(:final items, :final ordered, :final start):
        final inner = style.inList;
        var itemOffset = textOffset;
        final itemStarts = [
          for (final item in items)
            (
              itemOffset,
              itemOffset += item.blocks.fold(
                0,
                (sum, b) => sum + blockText(b).length + 1,
              ),
            ).$1,
        ];
        return Padding(
          // Nested lists already end with the distance of their item.
          padding: style.depth == 0 ? bottom : EdgeInsets.zero,
          child: Column(
            children: [
              for (final (i, item) in items.indexed)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ConstrainedBox(
                      // From the fourth level on, lists indent only a little.
                      constraints: BoxConstraints(
                        minWidth: size * (style.depth >= 3 ? 0.9 : 1.6),
                      ),
                      child: Padding(
                        padding: EdgeInsets.only(
                          right: size * (style.depth >= 3 ? 0.3 : 0.4),
                        ),
                        child: switch (item.checked) {
                          final checked? => Padding(
                            padding: EdgeInsets.only(
                              top: (size * style.body.height! - size) / 2,
                            ),
                            child: Icon(
                              checked
                                  ? Icons.check_box_outlined
                                  : Icons.check_box_outline_blank,
                              size: size * 1.1,
                              color: style.body.color,
                            ),
                          ),
                          null when ordered => Text(
                            '${start + i}.',
                            textAlign: TextAlign.end,
                            style: style.body,
                          ),
                          null => MarkdownBullet(
                            depth: style.depth,
                            size: size,
                            lineHeight: size * style.body.height!,
                            color: style.body.color ?? style.scheme.onSurface,
                          ),
                        },
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: _nested(item.blocks, inner, itemStarts[i]),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        );
      case MdTable():
        return Padding(
          padding: bottom,
          child: MarkdownTable(
            table: block as MdTable,
            style: style,
            onLink: onLink,
          ),
        );
      case MdRule():
        return Divider(height: size * 1.6, color: style.scheme.outlineVariant);
    }
  }
}

/// A code block: lines keep their breaks and scroll sideways; while a line
/// goes on past the right edge, that edge fades out.
class _CodeBlock extends StatefulWidget {
  const new({required this.code, required this.style});

  final String code;
  final MarkdownStyle style;

  @override
  State<_CodeBlock> createState() => _CodeBlockState();
}

class _CodeBlockState extends State<_CodeBlock> {
  var _more = false;

  bool _update(ScrollMetrics metrics) {
    final more = metrics.extentAfter > 0.5;
    if (more != _more) setState(() => _more = more);
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final background = widget.style.scheme.surfaceContainerHighest;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Stack(
        children: [
          SizedBox(
            width: double.infinity,
            child: NotificationListener<ScrollMetricsNotification>(
              onNotification: (n) => _update(n.metrics),
              child: NotificationListener<ScrollNotification>(
                onNotification: (n) => _update(n.metrics),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.all(12),
                  child: Text.rich(
                    TextSpan(text: widget.code, style: widget.style.code),
                    softWrap: false,
                  ),
                ),
              ),
            ),
          ),
          if (_more)
            Positioned(
              key: const ValueKey('code-more'),
              top: 0,
              right: 0,
              bottom: 0,
              width: 36,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: const BorderRadius.horizontal(
                      right: Radius.circular(8),
                    ),
                    gradient: LinearGradient(
                      colors: [background.withValues(alpha: 0), background],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The mark of an unordered list item, drawn instead of typed so that it
/// does not depend on the glyphs of the reading font: a dot, a ring for
/// nested lists, a square below that.
class MarkdownBullet extends StatelessWidget {
  const new({
    required this.depth,
    required this.size,
    required this.lineHeight,
    required this.color,
    super.key,
  });

  final int depth;

  /// Font size of the text next to it.
  final double size;

  /// Height of the first text line, in which the mark is centred.
  final double lineHeight;
  final Color color;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: lineHeight,
    child: Align(
      alignment: Alignment.centerRight,
      child: DecoratedBox(
        decoration: switch (depth) {
          0 => BoxDecoration(color: color, shape: BoxShape.circle),
          1 => BoxDecoration(
            border: Border.all(color: color, width: size * 0.06),
            shape: BoxShape.circle,
          ),
          _ => BoxDecoration(color: color),
        },
        child: SizedBox.square(dimension: size * 0.3),
      ),
    ),
  );
}

/// The style of a run of inline text on top of the surrounding style:
/// emphasis, links, inline code; [size] is the surrounding font size.
TextStyle markdownInlineStyle(
  MdInline inline,
  ColorScheme scheme,
  double size,
) {
  final link = inline.link;
  final decorations = [
    if (inline.strike) TextDecoration.lineThrough,
    if (link != null) TextDecoration.underline,
  ];
  return TextStyle(
    fontWeight: inline.bold ? FontWeight.w700 : null,
    fontStyle: inline.italic || inline.image ? FontStyle.italic : null,
    decoration: switch (decorations) {
      [] => null,
      [final single] => single,
      _ => TextDecoration.combine(decorations),
    },
    color: link != null
        ? scheme.primary
        : inline.image
        ? scheme.onSurfaceVariant
        : null,
    fontFamily: inline.code ? MarkdownStyle.monospace : null,
    fontSize: inline.code ? size * 0.88 : null,
    backgroundColor: inline.code ? scheme.surfaceContainerHighest : null,
  );
}

/// Formatted inline text; links can be tapped.
class MarkdownText extends StatefulWidget {
  const new(
    this.inlines, {
    required this.style,
    required this.onLink,
    this.base,
    this.align,
    this.marks = const [],
    this.selection,
    super.key,
  });

  final List<MdInline> inlines;
  final MarkdownStyle style;
  final ValueChanged<String> onLink;

  /// Highlights, with offsets in the text of [inlines].
  final List<MdMark> marks;

  /// Reports the selection inside this text, with offsets in its text.
  final SelectionListenerNotifier? selection;

  /// Style of unformatted text; defaults to the body style.
  final TextStyle? base;
  final TextAlign? align;

  @override
  State<MarkdownText> createState() => _MarkdownTextState();
}

class _MarkdownTextState extends State<MarkdownText> {
  /// One recognizer per link target; they outlive rebuilds.
  final _taps = <String, TapGestureRecognizer>{};

  /// One recognizer per highlight (by its range).
  final _markTaps = <(int, int), TapGestureRecognizer>{};

  @override
  void dispose() {
    for (final tap in [..._taps.values, ..._markTaps.values]) {
      tap.dispose();
    }
    super.dispose();
  }

  TapGestureRecognizer? _markTap(MdMark mark) {
    final onTap = mark.onTap;
    if (onTap == null) return null;
    return _markTaps.putIfAbsent((
      mark.start,
      mark.end,
    ), TapGestureRecognizer.new)..onTap = onTap;
  }

  /// [text] starting at [offset] of the whole text, split where
  /// highlights begin and end.
  InlineSpan _marked(
    String text,
    int offset,
    TextStyle style,
    GestureRecognizer? recognizer,
  ) {
    final end = offset + text.length;
    final cuts = {
      offset,
      end,
      for (final m in widget.marks) ...[m.start, m.end],
    }.where((c) => c >= offset && c <= end).toList()..sort();
    if (cuts.length == 2 &&
        !widget.marks.any((m) => m.start <= offset && m.end >= end)) {
      return TextSpan(text: text, style: style, recognizer: recognizer);
    }
    return TextSpan(
      style: style,
      children: [
        for (var i = 0; i + 1 < cuts.length; i++)
          _segment(
            text.substring(cuts[i] - offset, cuts[i + 1] - offset),
            cuts[i],
            cuts[i + 1],
            recognizer,
          ),
      ],
    );
  }

  TextSpan _segment(
    String text,
    int from,
    int to,
    GestureRecognizer? recognizer,
  ) {
    MdMark? mark;
    for (final m in widget.marks) {
      if (m.start <= from && m.end >= to) mark = m;
    }
    if (mark == null) return TextSpan(text: text, recognizer: recognizer);
    return TextSpan(
      text: text,
      style: TextStyle(backgroundColor: mark.color),
      recognizer: recognizer ?? _markTap(mark),
    );
  }

  TapGestureRecognizer _tap(String link) => _taps.putIfAbsent(
    link,
    () => TapGestureRecognizer()..onTap = () => widget.onLink(link),
  );

  @override
  Widget build(BuildContext context) {
    final style = widget.style;
    final scheme = style.scheme;
    final base = widget.base ?? style.body;
    final size = base.fontSize!;
    var offset = 0;
    InlineSpan span(MdInline inline) {
      final link = inline.link;
      final text = markdownInlineStyle(inline, scheme, size);
      final recognizer = link == null ? null : _tap(link);
      final start = offset;
      offset += inline.text.length;
      if (!inline.image) {
        return _marked(inline.text, start, text, recognizer);
      }
      // Images are not loaded (offline, and only the file itself is
      // imported); their description stands in for them.
      final description = inline.text.isEmpty
          ? AppLocalizations.of(context).markdownImage
          : inline.text;
      return TextSpan(
        style: text,
        children: [
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Padding(
              padding: EdgeInsets.only(right: size * 0.25),
              child: Icon(
                Icons.image_outlined,
                size: size,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
          TextSpan(text: description, recognizer: recognizer),
        ],
      );
    }

    final rich = Text.rich(
      TextSpan(
        style: base,
        children: [for (final i in widget.inlines) span(i)],
      ),
      textAlign: widget.align,
    );
    final selection = widget.selection;
    if (selection == null) return rich;
    return SelectionListener(selectionNotifier: selection, child: rich);
  }
}
