import 'package:reflow_engine/reflow_engine.dart';
import 'package:reflow_engine/src/symbol_glyphs.dart';
import 'package:test/test.dart';

import '../helpers.dart';

String _text(PageInput page) => page.chars.map((c) => c.text).join();

void main() {
  group('normalizeSymbolGlyphs', () {
    // Word writes bullets in the Symbol and Wingdings fonts; PDFium reports
    // them at U+F000 plus the font's code, in the Private Use Area.
    test('maps symbol-font bullets to the signs they show', () {
      final input = DocumentInput(
        pages: [
          page(1, [
            line('\uF0B7 Punkt', y: 60),
            line('\uF02D Strich', y: 72),
            line('\uF0A7 Quadrat', y: 84),
            line('\uF0D8 Pfeil', y: 96),
            line('\uF0FC Haken', y: 108),
          ]),
        ],
      );

      expect(
        _text(normalizeSymbolGlyphs(input).pages.single),
        '•Punkt–Strich▪Quadrat➢Pfeil✓Haken',
      );
    });

    test('keeps boxes, word starts, page sizes and graphics', () {
      final original = page(
        1,
        [line('\uF0B7 Punkt', x: 30, y: 60)],
        graphics: const [BBox(1, 2, 3, 4)],
      );
      final normalized = normalizeSymbolGlyphs(DocumentInput(pages: [original]))
          .pages
          .single;

      expect(normalized.number, original.number);
      expect(normalized.width, original.width);
      expect(normalized.height, original.height);
      expect(normalized.graphics, original.graphics);
      expect(normalized.chars.first.box, original.chars.first.box);
      expect(normalized.chars.first.wordStart, original.chars.first.wordStart);
    });

    test('leaves a document without such glyphs untouched', () {
      final input = DocumentInput(
        pages: [
          page(1, [line('• Punkt', y: 60)]),
        ],
      );

      expect(identical(normalizeSymbolGlyphs(input), input), isTrue);
    });
  });
}
