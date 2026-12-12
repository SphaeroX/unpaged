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

/// One block of a Markdown document, formatted.
class MarkdownBlockView extends StatelessWidget {
  const new({
    required this.block,
    required this.style,
    required this.onLink,
    super.key,
  });

  final MdBlock block;
  final MarkdownStyle style;

  /// Called with the target of a tapped link.
  final ValueChanged<String> onLink;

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
              return MarkdownText(
                inlines,
                style: style,
                onLink: onLink,
                base: base,
              );
            },
          ),
        );
      case MdParagraph(:final inlines):
        return Padding(
          padding: bottom,
          child: MarkdownText(inlines, style: style, onLink: onLink),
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
                  for (final b in blocks)
                    MarkdownBlockView(block: b, style: inner, onLink: onLink),
                ],
              ),
            ),
          ),
        );
      case MdList(:final items, :final ordered, :final start):
        final inner = style.inList;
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
                        children: [
                          for (final b in item.blocks)
                            MarkdownBlockView(
                              block: b,
                              style: inner,
                              onLink: onLink,
                            ),
                        ],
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
    super.key,
  });

  final List<MdInline> inlines;
  final MarkdownStyle style;
  final ValueChanged<String> onLink;

  /// Style of unformatted text; defaults to the body style.
  final TextStyle? base;
  final TextAlign? align;

  @override
  State<MarkdownText> createState() => _MarkdownTextState();
}

class _MarkdownTextState extends State<MarkdownText> {
  /// One recognizer per link target; they outlive rebuilds.
  final _taps = <String, TapGestureRecognizer>{};

  @override
  void dispose() {
    for (final tap in _taps.values) {
      tap.dispose();
    }
    super.dispose();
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
    InlineSpan span(MdInline inline) {
      final link = inline.link;
      final text = markdownInlineStyle(inline, scheme, size);
      final recognizer = link == null ? null : _tap(link);
      if (!inline.image) {
        return TextSpan(text: inline.text, style: text, recognizer: recognizer);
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

    return Text.rich(
      TextSpan(
        style: base,
        children: [for (final i in widget.inlines) span(i)],
      ),
      textAlign: widget.align,
    );
  }
}
