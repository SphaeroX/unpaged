import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:unpaged/features/markdown/domain/markdown_document.dart';
import 'package:unpaged/features/markdown/presentation/markdown_view.dart';
import 'package:unpaged/l10n/gen/app_localizations.dart';

/// How a table is laid out on the available width.
enum TableLayout {
  /// Every column at the width of its longest line.
  natural,

  /// Long columns wrap so that the table fills the width.
  wrapped,

  /// Too wide to wrap readably: drawn at natural size, scaled down to the
  /// width like a picture; a tap opens it full size.
  picture,
}

/// The width a column needs: [min] for its longest word, [max] for its
/// longest line (both with padding).
@immutable
class ColumnSpan {
  const new(this.min, this.max);

  final double min;
  final double max;
}

/// Picks the layout of a table with [columns] on [available] width and the
/// column widths to use. A wrapping column must keep at least [minWrapped],
/// otherwise it turns into a narrow strip and the table becomes a picture.
({TableLayout layout, List<double> widths}) fitTable(
  List<ColumnSpan> columns,
  double available, {
  required double minWrapped,
}) {
  final natural = [for (final c in columns) c.max];
  double sum(Iterable<double> values) => values.fold(0, (a, b) => a + b);

  if (sum(natural) <= available) {
    return (layout: TableLayout.natural, widths: natural);
  }
  final shortest = sum(columns.map((c) => c.min));
  if (shortest > available) {
    return (layout: TableLayout.picture, widths: natural);
  }
  final extra = available - shortest;
  final stretch = sum(columns.map((c) => c.max - c.min));
  final widths = [
    for (final c in columns) c.min + extra * (c.max - c.min) / stretch,
  ];
  for (final (i, c) in columns.indexed) {
    final wraps = widths[i] < c.max - 0.5;
    if (wraps && widths[i] < minWrapped) {
      return (layout: TableLayout.picture, widths: natural);
    }
  }
  return (layout: TableLayout.wrapped, widths: widths);
}

/// A Markdown table that never runs off the screen: it is shown as it is,
/// with wrapped columns, or as a picture that opens full size on tap.
class MarkdownTable extends StatelessWidget {
  const new({
    required this.table,
    required this.style,
    required this.onLink,
    super.key,
  });

  final MdTable table;
  final MarkdownStyle style;
  final ValueChanged<String> onLink;

  static const _padding = EdgeInsets.symmetric(horizontal: 10, vertical: 6);

  double get _cellSize => style.size * 0.9;

  /// The longest line of a cell may not be wider than this; longer text
  /// wraps even when there is room.
  double get _maxCell => style.size * 16;

  List<List<MdCell>> get _rows => [table.header, ...table.rows];

  int get _columns => _rows.map((r) => r.length).reduce(math.max);

  TextSpan _span(MdCell cell, {required bool head}) => TextSpan(
    style: style.body.copyWith(
      fontSize: _cellSize,
      fontWeight: head ? FontWeight.w700 : null,
    ),
    children: [
      for (final inline in cell.inlines)
        TextSpan(
          text: inline.text,
          style: TextStyle(
            fontWeight: inline.bold ? FontWeight.w700 : null,
            fontStyle: inline.italic ? FontStyle.italic : null,
            fontFamily: inline.code ? MarkdownStyle.monospace : null,
            fontSize: inline.code ? _cellSize * 0.88 : null,
          ),
        ),
    ],
  );

  List<ColumnSpan> _measure(TextScaler scaler) {
    final min = List<double>.filled(_columns, 0);
    final max = List<double>.filled(_columns, 0);
    for (final (r, row) in _rows.indexed) {
      for (final (c, cell) in row.indexed) {
        final painter = TextPainter(
          text: _span(cell, head: r == 0),
          textDirection: TextDirection.ltr,
          textScaler: scaler,
        )..layout();
        min[c] = math.max(min[c], painter.minIntrinsicWidth);
        max[c] = math.max(
          max[c],
          math.min(painter.maxIntrinsicWidth, _maxCell),
        );
        painter.dispose();
      }
    }
    final pad = _padding.horizontal + 1;
    return [
      for (var c = 0; c < _columns; c++)
        ColumnSpan(
          math.min(min[c], max[c]).ceilToDouble() + pad,
          max[c].ceilToDouble() + pad,
        ),
    ];
  }

  Widget _table(List<double> widths, ValueChanged<String> onLink) {
    TableRow row(List<MdCell> cells, {bool head = false}) => TableRow(
      decoration: head
          ? BoxDecoration(color: style.scheme.surfaceContainerHighest)
          : null,
      children: [
        for (var c = 0; c < _columns; c++)
          Padding(
            padding: _padding,
            child: c >= cells.length
                ? const SizedBox.shrink()
                : MarkdownText(
                    cells[c].inlines,
                    style: style,
                    onLink: onLink,
                    base: style.body.copyWith(
                      fontSize: _cellSize,
                      fontWeight: head ? FontWeight.w700 : null,
                    ),
                    align: switch (cells[c].align) {
                      MdAlign.start => TextAlign.start,
                      MdAlign.left => TextAlign.left,
                      MdAlign.center => TextAlign.center,
                      MdAlign.right => TextAlign.right,
                    },
                  ),
          ),
      ],
    );
    return Table(
      columnWidths: {
        for (final (i, w) in widths.indexed) i: FixedColumnWidth(w),
      },
      border: TableBorder.all(color: style.scheme.outlineVariant),
      children: [
        row(table.header, head: true),
        for (final cells in table.rows) row(cells),
      ],
    );
  }

  void _zoom(BuildContext context, List<double> widths) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (zoomContext) => MarkdownTableZoomScreen(
          child: _table(widths, (link) {
            Navigator.of(zoomContext).pop();
            onLink(link);
          }),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (table.header.isEmpty) return const SizedBox.shrink();
    final scaler = MediaQuery.textScalerOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final fit = fitTable(
          _measure(scaler),
          constraints.maxWidth - 1,
          minWrapped: style.size * 10,
        );
        if (fit.layout != TableLayout.picture) {
          return Align(
            alignment: Alignment.centerLeft,
            child: _table(fit.widths, onLink),
          );
        }
        final muted = style.scheme.onSurfaceVariant;
        return InkWell(
          onTap: () => _zoom(context, fit.widths),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                // Links are followed in the full-size view.
                child: IgnorePointer(child: _table(fit.widths, onLink)),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(
                  children: [
                    Icon(Icons.open_in_full, size: 14, color: muted),
                    const SizedBox(width: 6),
                    Text(
                      AppLocalizations.of(context).tableZoomHint,
                      style: TextStyle(fontSize: 12, color: muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// A table at full size: pan in every direction, pinch to zoom.
class MarkdownTableZoomScreen extends StatelessWidget {
  const new({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(),
    body: InteractiveViewer(
      constrained: false,
      minScale: 0.3,
      maxScale: 4,
      boundaryMargin: const EdgeInsets.all(80),
      child: Padding(padding: const EdgeInsets.all(16), child: child),
    ),
  );
}
