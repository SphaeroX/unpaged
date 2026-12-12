import 'dart:typed_data';

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:unpaged/core/widgets/image_zoom_screen.dart';
import 'package:unpaged/features/ebook/domain/ebook_document.dart';
import 'package:unpaged/features/markdown/domain/markdown_document.dart';
import 'package:unpaged/features/markdown/presentation/markdown_table.dart';
import 'package:unpaged/features/markdown/presentation/markdown_view.dart';
import 'package:unpaged/l10n/gen/app_localizations.dart';

/// A marked range of a block's text: highlight or search hit.
typedef TextMark = ({int start, int end, Color color});

/// What a text block offers when text in it is selected or tapped.
class EbookTextActions {
  const new({
    required this.onLink,
    required this.onHighlight,
    required this.onTapOffset,
    this.onSpeedRead,
  });

  /// A link was tapped.
  final ValueChanged<String> onLink;

  /// "Highlight" or "Add note" was chosen for a selection.
  final void Function(TextSelection selection, {required bool note})
  onHighlight;

  /// The text was tapped at this offset (to open a highlight there).
  final ValueChanged<int> onTapOffset;

  /// "Speed read" was chosen for this selected text; `null` hides the
  /// action (speed reading switched off).
  final ValueChanged<String>? onSpeedRead;
}

/// One block of an eBook: selectable text with highlights, a picture, a
/// table or a rule.
class EbookBlockView extends StatelessWidget {
  const new({
    required this.block,
    required this.style,
    required this.actions,
    this.image,
    this.marks = const [],
    super.key,
  });

  final EbookBlock block;
  final MarkdownStyle style;
  final EbookTextActions actions;

  /// Bytes of the picture of an image block.
  final Uint8List? image;
  final List<TextMark> marks;

  static const _headingScale = [1.5, 1.3, 1.15, 1.05, 1.0, 0.9];

  @override
  Widget build(BuildContext context) {
    final size = style.size;
    final body = block.quoteDepth > 0 ? style.quoted : style;
    final content = switch (block.kind) {
      EbookBlockKind.heading => Padding(
        padding: EdgeInsets.only(top: size * 0.6, bottom: size * 0.4),
        child: _text(
          body.body.copyWith(
            fontSize: size * _headingScale[(block.level - 1).clamp(0, 5)],
            fontWeight: FontWeight.w700,
            height: 1.25,
          ),
        ),
      ),
      EbookBlockKind.paragraph => Padding(
        padding: EdgeInsets.only(bottom: body.gap),
        child: _text(body.body),
      ),
      EbookBlockKind.listItem => Padding(
        padding: EdgeInsets.only(
          left: size * 1.2 * (block.indent - 1).clamp(0, 6),
          bottom: size * 0.35,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: size * 1.6,
              child: Padding(
                padding: EdgeInsets.only(right: size * 0.4),
                child: block.continued
                    ? null
                    : block.marker == null
                    ? MarkdownBullet(
                        depth: block.indent - 1,
                        size: size,
                        lineHeight: size * body.body.height!,
                        color: body.body.color ?? style.scheme.onSurface,
                      )
                    : Text(
                        block.marker!,
                        textAlign: TextAlign.end,
                        style: body.body,
                      ),
              ),
            ),
            Expanded(child: _text(body.body)),
          ],
        ),
      ),
      EbookBlockKind.code => Padding(
        padding: EdgeInsets.only(bottom: body.gap),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: style.scheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: _text(style.code),
          ),
        ),
      ),
      EbookBlockKind.image => _Picture(bytes: image, description: block.text),
      EbookBlockKind.table => Padding(
        padding: EdgeInsets.only(bottom: body.gap),
        child: MarkdownTable(
          table: block.table!,
          style: body,
          onLink: actions.onLink,
        ),
      ),
      EbookBlockKind.rule => Divider(
        height: size * 1.6,
        color: style.scheme.outlineVariant,
      ),
    };
    if (block.quoteDepth == 0) return content;
    return Padding(
      padding: EdgeInsets.only(left: size * 0.8 * (block.quoteDepth - 1)),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            left: BorderSide(color: style.scheme.outlineVariant, width: 4),
          ),
        ),
        child: Padding(
          padding: EdgeInsets.only(left: size * 0.8),
          child: content,
        ),
      ),
    );
  }

  Widget _text(TextStyle base) => _MarkedText(
    inlines: block.kind == EbookBlockKind.code
        ? [MdInline(block.code)]
        : block.inlines,
    base: base,
    scheme: style.scheme,
    marks: marks,
    actions: actions,
    center: block.center,
  );
}

/// Selectable formatted text with marked ranges and tappable links.
class _MarkedText extends StatefulWidget {
  const new({
    required this.inlines,
    required this.base,
    required this.scheme,
    required this.marks,
    required this.actions,
    required this.center,
  });

  final List<MdInline> inlines;
  final TextStyle base;
  final ColorScheme scheme;
  final List<TextMark> marks;
  final EbookTextActions actions;
  final bool center;

  @override
  State<_MarkedText> createState() => _MarkedTextState();
}

class _MarkedTextState extends State<_MarkedText> {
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
    () => TapGestureRecognizer()..onTap = () => widget.actions.onLink(link),
  );

  /// The runs, split where marks begin and end; marked pieces get the
  /// colour of the last mark covering them.
  TextSpan _span() {
    final size = widget.base.fontSize!;
    final cuts = <int>{
      for (final m in widget.marks) ...[m.start, m.end],
    };
    final children = <TextSpan>[];
    var offset = 0;
    for (final inline in widget.inlines) {
      final style = markdownInlineStyle(inline, widget.scheme, size);
      final recognizer = inline.link == null ? null : _tap(inline.link!);
      final end = offset + inline.text.length;
      final points = [
        offset,
        ...cuts.where((c) => c > offset && c < end).toList()..sort(),
        end,
      ];
      for (var i = 0; i + 1 < points.length; i++) {
        final from = points[i];
        final to = points[i + 1];
        if (to <= from) continue;
        Color? color;
        for (final m in widget.marks) {
          if (m.start <= from && m.end >= to) color = m.color;
        }
        children.add(
          TextSpan(
            text: inline.text.substring(from - offset, to - offset),
            style: color == null
                ? style
                : style.copyWith(backgroundColor: color),
            recognizer: recognizer,
          ),
        );
      }
      offset = end;
    }
    return TextSpan(style: widget.base, children: children);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SelectableText.rich(
      _span(),
      textAlign: widget.center ? TextAlign.center : null,
      onSelectionChanged: (selection, cause) {
        if (cause == SelectionChangedCause.tap && selection.isCollapsed) {
          widget.actions.onTapOffset(selection.baseOffset);
        }
      },
      contextMenuBuilder: (context, state) {
        final selection = state.textEditingValue.selection;
        return AdaptiveTextSelectionToolbar.buttonItems(
          anchors: state.contextMenuAnchors,
          // App actions first: Android hides trailing items behind ⋮.
          buttonItems: [
            if (!selection.isCollapsed) ...[
              ContextMenuButtonItem(
                label: l10n.highlight,
                onPressed: () {
                  state.hideToolbar();
                  widget.actions.onHighlight(selection, note: false);
                },
              ),
              ContextMenuButtonItem(
                label: l10n.addNote,
                onPressed: () {
                  state.hideToolbar();
                  widget.actions.onHighlight(selection, note: true);
                },
              ),
              if (widget.actions.onSpeedRead case final read?)
                ContextMenuButtonItem(
                  label: l10n.speedRead,
                  onPressed: () {
                    state.hideToolbar();
                    read(selection.textInside(state.textEditingValue.text));
                  },
                ),
            ],
            ...state.contextMenuButtonItems,
          ],
        );
      },
    );
  }
}

/// A picture of the book, at most its own size and the screen's width;
/// tapping opens it full screen.
class _Picture extends StatelessWidget {
  const new({required this.bytes, required this.description});

  final Uint8List? bytes;
  final String description;

  @override
  Widget build(BuildContext context) {
    final data = bytes;
    if (data == null) return const SizedBox.shrink();
    final image = MemoryImage(data);
    final label = description.isEmpty ? null : description;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.8,
          ),
          child: InkWell(
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) =>
                    ImageZoomScreen(image: image, semanticLabel: label),
              ),
            ),
            child: Image(
              image: image,
              fit: BoxFit.scaleDown,
              semanticLabel: label,
              errorBuilder: (_, _, _) => const SizedBox(
                height: 80,
                child: Center(child: Icon(Icons.broken_image_outlined)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
