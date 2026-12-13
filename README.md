<div align="center">

<img src="assets/branding/unpaged_icon_512.png" alt="Unpaged icon" width="96" height="96">

# Unpaged

**A PDF reader for Android that turns papers and technical PDFs into eBooks you can actually read on a phone.**

Fully offline · open source (MIT) · no accounts, no tracking

[![Android](https://github.com/SphaeroX/unpaged/actions/workflows/android.yml/badge.svg)](https://github.com/SphaeroX/unpaged/actions/workflows/android.yml)
[![Screenshots](https://github.com/SphaeroX/unpaged/actions/workflows/screenshots.yml/badge.svg)](https://github.com/SphaeroX/unpaged/actions/workflows/screenshots.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

</div>

PDFs are made for paper. On a phone that means tiny fonts, two columns and endless zooming and panning. Unpaged opens every PDF in its original layout and, for PDFs with a text layer, also offers an **eBook mode**: the text is reflowed like an EPUB, in your font, size and theme. Tables, figures and formulas stay exactly as they were, as crisp crops of the original page that you can tap to zoom.

Unpaged also reads EPUB, MOBI and AZW3 eBooks and Markdown files, and has an experimental speed-reading mode that flashes one word at a time.

Everything happens on the device. Unpaged has no network access, no analytics and no crash reporter.

## Demo

<!-- 37-second launch video recorded on an Android emulator. Click the image to play it. -->

<div align="center">
<a href="docs/media/unpaged-demo.mp4"><img src="docs/media/unpaged-demo.jpg" alt="Unpaged demo video: open a PDF, switch to eBook mode with one tap, search, read EPUB and Markdown, speed reading" width="720"></a>

▶ [Watch the 37-second demo](docs/media/unpaged-demo.mp4) · [on YouTube](https://youtu.be/CiA2dAUu6kY)
</div>

## Screenshots

<!-- The images are recaptured by .github/workflows/screenshots.yml on every app change. -->

| Library | Original page | eBook mode |
|:---:|:---:|:---:|
| <img src="docs/screenshots/01_library.png" alt="Library with three books" width="240"> | <img src="docs/screenshots/02_original.png" alt="Two-column paper in the original view" width="240"> | <img src="docs/screenshots/03_ebook.png" alt="The same paper reflowed in eBook mode" width="240"> |
| **Formulas as crops** | **Reading settings** | **Dark theme** |
| <img src="docs/screenshots/04_ebook_figure.png" alt="A formula kept as an image of the original page" width="240"> | <img src="docs/screenshots/05_settings_sepia.png" alt="Reading settings with the sepia theme" width="240"> | <img src="docs/screenshots/06_ebook_dark.png" alt="eBook mode in the dark theme" width="240"> |

## Features

- **Original view** – the PDF exactly as published, with smooth zooming.
- **eBook mode** – offline reflow of PDFs with a text layer, including two-column papers: reading order across columns, running headers and page numbers removed, hyphenation resolved, headings, lists and captions recognised.
- **Tables, figures and formulas as images** – cut from the original page instead of being garbled into text; tap to open a zoomable view.
- **Background preparation** – the eBook version is computed once after import and cached; progress is shown in the library.
- **Markdown files** – `.md` files open properly formatted: headings, emphasis, lists and task lists, quotes, code blocks, tables and links, in the same font, size and theme, with search and reading progress.
- **eBooks** – EPUB, MOBI and AZW3 books without DRM open with their formatting, pictures (tap to zoom), links and table of contents; title and author come from the book. Search, highlights, notes and reading progress work as in eBook mode.
- **Speed reading (experimental)** – RSVP: words appear one after another at the same spot, with a red anchor letter slightly left of the middle (the optimal recognition point), so your eyes don't have to move along the line. Read the whole book, from the current position or just a selection, at 100–1000 words per minute. Turn it on under Reading settings → Experimental.
- **Word groups for your visual span (experimental)** – How many characters do you take in at a glance? A one-minute calibration finds out: hold the phone as you read, short words flash for 150 ms at the anchor point, and you pick what you saw while the test adapts the width to you. Speed reading then shows as many short words together as fit into your span, split at meaningful points (never across a sentence, not after an article or preposition), at the same words per minute. Off by default; start it with the "Word groups" chip in speed reading or Reading settings → Measure visual span.
- **Library with reading progress** – continue where you stopped, in the view you used last.
- **Reading settings** – serif (Literata), sans (Atkinson Hyperlegible) or system font, text size, line spacing, light / dark / sepia theme.
- **Highlights and notes** – in both views, stored only inside the app; your PDF is never modified.
- **Search** in both views – hits listed with their page; tapping one jumps there and marks the word.
- **Fast scrolling** – drag the handle at the right edge to fly through long documents, with the page number shown while dragging.
- **Share and print** the original PDF.
- **Import** via the file picker, "Open with" and "Share" from other apps.
- English and German user interface.

Not supported on purpose: scanned PDFs without a text layer (no OCR), cloud sync, AI features, writing annotations into the PDF.

## Install

Download the latest APK from [Releases](https://github.com/SphaeroX/unpaged/releases) and open it on your phone (Android 7.0 or newer). A Google Play release is planned.

## How eBook mode works

```
PDF ──► pdfrx / PDFium ──► glyphs with positions ──► reflow_engine ──► blocks ──► reader
                                                     lines · columns · reading order
                                                     headers/footers · regions
                                                     paragraphs · headings · hyphenation
```

1. On import the PDF is copied into the app (its SHA-256 is the document ID).
2. The PDF adapter extracts every glyph with its position via [pdfrx](https://pub.dev/packages/pdfrx) (PDFium).
3. The layout analysis in [`packages/reflow_engine`](packages/reflow_engine) – a pure Dart package without Flutter or PDF dependencies – groups glyphs into lines, finds columns and the reading order, drops running headers and page numbers, detects tables, figures and formulas, and builds headings, paragraphs, list items and captions.
4. Regions are rendered once as PNG crops; the result is stored as JSON together with the engine version and recomputed when the engine improves.

The engine is tested against snapshots of a corpus of openly licensed papers. Details: [docs/architecture.md](docs/architecture.md).

## Building from source

Requirements: Flutter (stable, 3.50 or newer), Java 21 and the Android SDK.

```bash
git clone https://github.com/SphaeroX/unpaged.git
cd unpaged
flutter pub get
flutter run                          # on a connected device or emulator
flutter build apk --release          # build/app/outputs/flutter-apk/app-release.apk
```

Without signing secrets the release APK is signed with the debug key, which is fine for testing.

### Tests

Tests live in `tests/` (not `test/`), so paths are always given explicitly:

```bash
flutter test tests/app tests/reflow_engine     # unit, widget and engine tests
flutter test tests/integration -d <device-id>  # integration tests on a device/emulator
flutter analyze && dart format .
```

### Screenshots

The images above are produced by [`tests/screenshots/screenshots_test.dart`](tests/screenshots/screenshots_test.dart). The [Screenshots workflow](.github/workflows/screenshots.yml) runs it on an Android emulator whenever the app changes on `main` (or manually from the Actions tab) and commits the new images to `docs/screenshots/`, so this README always shows the current app. To capture them locally:

```bash
flutter drive --driver=tests/screenshots/driver.dart --target=tests/screenshots/screenshots_test.dart -d <device-id>
```

## Project structure

| Path | Content |
|---|---|
| `lib/features/` | App features: library, import, viewer (original), reader (eBook), markdown, ebook (EPUB/MOBI), rsvp (speed reading), reflow, annotations, settings, share |
| `lib/core/` | Database (drift), PDF adapter (the only place that uses pdfrx), file storage, theming, platform channels |
| `packages/reflow_engine/` | Layout analysis as a pure Dart package |
| `tests/` | Unit, widget, engine (snapshot), integration and screenshot tests |
| `docs/` | Architecture, testing, code style and conventions (German) |
| `Roadmap/` | Task planning |

## Contributing

Issues and pull requests are welcome. The project follows strict test-driven development and keeps its documentation in [`docs/`](docs/) up to date; the rules for humans and coding agents are in [AGENTS.md](AGENTS.md). In short:

- Write a failing test first, then the code.
- No network access and no dependency without an MIT-compatible licence (no GPL/AGPL, no MuPDF).
- Commit messages follow [Conventional Commits](https://www.conventionalcommits.org/).

## License

Unpaged is released under the [MIT License](LICENSE).

### Credits

- PDF rendering and text extraction: [pdfrx](https://pub.dev/packages/pdfrx) with [PDFium](https://pdfium.googlesource.com/pdfium/).
- Markdown parsing: [markdown](https://pub.dev/packages/markdown), BSD-3-Clause.
- eBook reading: [archive](https://pub.dev/packages/archive), [html](https://pub.dev/packages/html) and [xml](https://pub.dev/packages/xml), MIT License.
- GitHub mark in the app bar: [Primer Octicons](https://github.com/primer/octicons), MIT License.
- Fonts: [Literata](https://github.com/googlefonts/literata) and [Atkinson Hyperlegible](https://www.brailleinstitute.org/freefont/), SIL Open Font License 1.1.
- The paper in the screenshots is the first three pages of H. K. Utsha, M. Muntasir, M. M. R. Adnan, *Predicting local electric field in Al<sub>x</sub>Ga<sub>1-x</sub>N p-i-n photodiodes using exciton Franz-Keldysh photocurrent spectroscopy*, [arXiv:2611.19296](https://arxiv.org/abs/2611.19296), [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). All test documents and their licences are listed in [tests/reflow_engine/corpus/SOURCES.md](tests/reflow_engine/corpus/SOURCES.md).
