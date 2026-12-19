import 'package:reflow_engine/src/model.dart';

/// Bullets of the Symbol and Wingdings fonts, which Word uses for its list
/// markers. PDFium reports such glyphs at U+F000 plus the font's code, in
/// the Private Use Area, where no reading font has a glyph.
///
/// Only codes that are common bullets are mapped: the same code shows a
/// different sign in each of the two fonts.
const _bullets = {
  '\uF0B7': '•', // Symbol bullet
  '\uF02D': '–', // Symbol minus, used as a dash bullet
  '\uF0A7': '▪', // Wingdings small square
  '\uF06E': '■', // Wingdings black square
  '\uF076': '❖', // Wingdings diamond
  '\uF0D8': '➢', // Wingdings arrowhead
  '\uF0FC': '✓', // Wingdings check mark
};

/// Replaces symbol-font bullets with the Unicode signs they show, so that
/// list items are recognised and their markers can be displayed.
/// Returns [input] itself if the document has no such glyph.
DocumentInput normalizeSymbolGlyphs(DocumentInput input) {
  bool has(PageInput page) => page.chars.any((c) => _bullets[c.text] != null);
  if (!input.pages.any(has)) return input;
  return DocumentInput(
    pages: [
      for (final page in input.pages)
        if (has(page))
          PageInput(
            number: page.number,
            width: page.width,
            height: page.height,
            graphics: page.graphics,
            chars: [
              for (final c in page.chars)
                if (_bullets[c.text] case final sign?)
                  TextChar(text: sign, box: c.box, wordStart: c.wordStart)
                else
                  c,
            ],
          )
        else
          page,
    ],
  );
}
