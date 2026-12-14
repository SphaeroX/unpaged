import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:unpaged/core/widgets/image_zoom_screen.dart';
import 'package:unpaged/features/ebook/domain/ebook_document.dart';
import 'package:unpaged/features/markdown/domain/markdown_document.dart';
import 'package:unpaged/features/markdown/presentation/markdown_table.dart';
import 'package:unpaged/features/markdown/presentation/markdown_view.dart';

/// One block of an eBook: text with highlights, a picture, a table or a
/// rule. The text is selected through the `SelectionArea` around the
/// list, so a selection can run over several blocks; [selection] reports
/// the part inside this block.
class EbookBlockView extends StatelessWidget {
  const new({
    required this.block,
    required this.style,
    required this.onLink,
    this.image,
    this.marks = const [],
    this.selection,
    super.key,
  });

  final EbookBlock block;
  final MarkdownStyle style;

  /// Called with the target of a tapped link.
  final ValueChanged<String> onLink;

  /// Bytes of the picture of an image block.
  final Uint8List? image;

  /// Highlights and search hits, with offsets in the block text.
  final List<MdMark> marks;

  /// Reports the selection inside the block text.
  final SelectionListenerNotifier? selection;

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
        child: MarkdownTable(table: block.table!, style: body, onLink: onLink),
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

  Widget _text(TextStyle base) => MarkdownText(
    block.kind == EbookBlockKind.code ? [MdInline(block.code)] : block.inlines,
    style: style,
    onLink: onLink,
    base: base,
    align: block.center ? TextAlign.center : null,
    marks: marks,
    selection: selection,
  );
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
