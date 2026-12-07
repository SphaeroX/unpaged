import 'package:flutter_test/flutter_test.dart';
import 'package:unpaged/features/markdown/presentation/markdown_table.dart';

void main() {
  const minWrapped = 100.0;

  test('a table that fits keeps its natural column widths', () {
    final fit = fitTable(
      const [ColumnSpan(40, 80), ColumnSpan(60, 120)],
      300,
      minWrapped: minWrapped,
    );
    expect(fit.layout, TableLayout.natural);
    expect(fit.widths, [80, 120]);
  });

  test('a slightly wide table wraps its long columns to the width', () {
    final fit = fitTable(
      const [ColumnSpan(50, 50), ColumnSpan(80, 400)],
      300,
      minWrapped: minWrapped,
    );
    expect(fit.layout, TableLayout.wrapped);
    expect(fit.widths.first, 50);
    expect(fit.widths.last, closeTo(250, 0.001));
  });

  test('wrapping shares the space by how much each column can shrink', () {
    final fit = fitTable(
      const [ColumnSpan(100, 300), ColumnSpan(100, 500)],
      500,
      minWrapped: minWrapped,
    );
    expect(fit.layout, TableLayout.wrapped);
    expect(fit.widths[0], closeTo(200, 0.001));
    expect(fit.widths[1], closeTo(300, 0.001));
  });

  test('a table whose words alone are too wide becomes a picture', () {
    final fit = fitTable(
      const [ColumnSpan(200, 200), ColumnSpan(150, 300)],
      300,
      minWrapped: minWrapped,
    );
    expect(fit.layout, TableLayout.picture);
    expect(fit.widths, [200, 300]);
  });

  test('a table whose text column would be squeezed becomes a picture', () {
    final fit = fitTable(
      const [ColumnSpan(160, 160), ColumnSpan(60, 300), ColumnSpan(60, 60)],
      300,
      minWrapped: minWrapped,
    );
    expect(fit.layout, TableLayout.picture);
    expect(fit.widths, [160, 300, 60]);
  });
}
