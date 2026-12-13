# Tech-Stack und Architektur

> Wann lesen: vor Strukturänderungen, neuen Komponenten, neuen Abhängigkeiten.

## Tech-Stack

| Bereich | Entscheidung | Grund |
|---|---|---|
| Sprache / Framework | Dart, Flutter (Kanal `stable`) | Eine Codebasis, iOS später ohne Neuschreiben möglich |
| PDF-Engine | `pdfrx` (PDFium) | Rendert Seiten und liefert Text mit Position jedes Zeichens; MIT-kompatibel |
| State Management | Riverpod **ohne** Codegenerierung | Testbar, kein build_runner für Provider |
| Datenbank | `drift` (SQLite) | Typsicher, Migrationen, offline |
| Lokalisierung | Flutter `gen-l10n`, ARB-Dateien EN (Vorlage) + DE | Standardweg von Flutter |
| Tests | `flutter_test`, `mocktail`, `integration_test` | Siehe `docs/testing.md` |
| Lint / Format | `very_good_analysis`, `flutter analyze`, `dart format` | Siehe `docs/code-style.md` |

### Abhängigkeiten und Lizenzen

| Paket | Zweck | Lizenz |
|---|---|---|
| `material_ui` | Material-Widgets (seit Flutter 3.50 eigenes Paket, nicht mehr `package:flutter/material.dart`) | BSD-3-Clause |
| `pdfrx` / `pdfrx_engine` (bringt `pdfium_dart`/`pdfium_flutter` mit) | PDF-Rendering und Text; PDFium wird als Native Asset gebündelt | MIT (PDFium: BSD-3-Clause/Apache-2.0) |
| `flutter_riverpod` | State Management | MIT |
| `file_picker` | Dateiauswahl | MIT |
| `archive` | ZIP lesen (EPUB-Container), reines Dart | MIT |
| `html` | Nachsichtiger HTML5-Parser für die Kapitel von EPUB und MOBI, reines Dart | MIT |
| `xml` | XML-Parser für `container.xml`, OPF, NCX und `encryption.xml` | MIT |
| `markdown` | Markdown-Parser (CommonMark + GitHub-Erweiterungen), reines Dart; liefert den Syntaxbaum, gerendert wird mit eigenen Widgets | BSD-3-Clause |
| `intl`, `flutter_localizations` | l10n | BSD-3-Clause |
| `very_good_analysis` (dev) | Lint-Regeln | MIT |
| `mocktail` (dev) | Mocks | MIT |
| `integration_test`, `flutter_test`, `test` (dev) | Tests | BSD-3-Clause |
| `meta` (Engine) | Annotationen (`@immutable`) | BSD-3-Clause |
| `drift`, `drift_flutter` (bringt `sqlite3` mit gebündeltem SQLite) | Datenbank | MIT (SQLite: Public Domain) |
| `drift_dev`, `build_runner` (dev) | Codegenerierung für drift | MIT / BSD-3-Clause |
| `crypto` | SHA-256 der PDFs | BSD-3-Clause |
| Schriften Literata, Atkinson Hyperlegible (`assets/fonts/`, offline gebündelt) | Lese-Schriften | SIL OFL 1.1 (Lizenztexte daneben) |
| `sqlite3` (dev, direkt) | Migrationstests mit Rohdatenbank | MIT |
| `path_provider`, `path` | App-Speicherort | BSD-3-Clause |
| GitHub-Logo (Pfad aus Primer Octicons `mark-github-24.svg`, als Dart-`Path` in `lib/core/widgets/app_bar_actions.dart`, keine Paket-Abhängigkeit) | Icon des GitHub-Links | MIT (Copyright-Hinweis in der Datei) |
| `androidx.core:core` (Android/Gradle, `android/app/build.gradle.kts`) | `FileProvider` zum Teilen von PDFs | Apache-2.0 |

## Verbindliche Rahmenbedingungen

- **Komplett offline.** Keine Netzwerkzugriffe, keine Analytics, keine Crash-Reporter; es verlassen keine Daten das Gerät. Einzige Ausnahme ist „Teilen/Drucken“: Die App übergibt die PDF nur auf ausdrücklichen Wunsch an das vom Nutzer im Systemdialog gewählte Ziel. Der GitHub-Link in der App-Leiste und angetippte Web-Links in Markdown-Dateien und eBooks öffnen ihr Ziel per `ACTION_VIEW` im Browser des Nutzers; die App selbst lädt nichts (auch keine Bilder aus Markdown-Dateien; Bilder in eBooks stammen aus der Datei selbst) und braucht keine Internet-Berechtigung.
- **Lizenzen:** Jede Abhängigkeit muss MIT-kompatibel sein (MIT, BSD, Apache-2.0, Zlib o. ä.). Kein GPL/AGPL, daher kein MuPDF. Neue Abhängigkeit → Lizenz prüfen und hier eintragen.
- **Android zuerst**, `minSdk 24`. Code bleibt plattformneutral (keine Android-only-APIs außerhalb von Plattform-Adaptern).

## Architektur

- `lib/features/<feature>/` mit `data/`, `domain/`, `presentation/`. Features: `library`, `import`, `viewer` (Original), `reader` (eBook), `markdown` (Markdown-Dateien), `ebook` (EPUB und MOBI), `annotations`, `settings`, `share` (Teilen/Drucken), `search` (Suche in allen Ansichten), `rsvp` (Schnelllesen, experimentell).
- `lib/core/widgets/`: geteilte UI-Bausteine – `appBarActions(entries)` (App-Leiste), `FastScrollThumb` (Schnellscroll-Griff im eBook) und `ImageZoomScreen` (Bild im Vollbild mit Zoom; Bereiche im eBook-Modus, Bilder in eBooks).
- `lib/core/`: Datenbank, PDF-Adapter (einzige Stelle, die `pdfrx` importiert), Dateiablage, Theming, l10n.
- `packages/reflow_engine/`: **reines Dart-Paket ohne Flutter und ohne pdfrx** (einzige Abhängigkeit: `meta`). Enthält die gesamte Layout-Analyse. Eingabe: `DocumentInput` → `PageInput` (Nummer, Breite, Höhe, optional `graphics`: Flächen von Bildern, Zeichnungen und Linien, `null` = Seite nicht untersucht) → `TextChar` (Glyph, Box, `wordStart`); Koordinaten in Punkten, Ursprung oben links, y wächst nach unten. Ausgabe: `ReflowDocument` (`engineVersion`, `ReflowBlock`s mit ID `p<Seite>b<Index>`, Typ, Text, Seite, Box, bei Überschriften `level`). Blocktypen: `heading`, `paragraph`, `listItem`, `caption` sowie die Bereiche `table`, `figure`, `formula` (`BlockType.isRegion`); Bereiche haben leeren Text und werden über Seite + Box als Bildausschnitt gezeigt. Einstieg: `const ReflowEngine().reflow(input)`; `ReflowEngine.version` wird bei jeder Ausgabeänderung erhöht. `pageNeedsGraphics(page)` sagt dem Adapter, für welche Seiten sich `graphics` lohnt (Seiten mit Bild-/Tabellenunterschrift oder quer gesetzte Seiten). Die App bindet das Paket per `path`-Abhängigkeit ein.
- Engine-Pipeline (`packages/reflow_engine/lib/src/`): `math_glyphs.dart` (Mathe-Schriften ohne Unicode-Zuordnung, z. B. Springers „MathematicalPi“: PDFium meldet `=` als `¼`, `+` als `þ`, Klammern als `ð`/`Þ`. Hat ein Dokument mindestens zwei Gleichungsnummern der Form `ð2:64Þ`, werden diese Zeichen im ganzen Dokument auf die gezeigten Zeichen abgebildet, der Doppelpunkt in der Nummer auf einen Punkt; sonst bleiben sie unberührt, weil sie im Isländischen Buchstaben sind und `¼` ein Bruch ist) → `lines.dart` (vertikale Glyphfolgen verwerfen → Läufe in Inhaltsreihenfolge → Läufe nur bei kleinem horizontalem Abstand zu Zeilen verbinden; kleine Glyphen wie Kommas/Hochstellungen hängen am Zeilenband) → `running_elements.dart` (Kolumnentitel, Seitenzahlen, Randreste; ein wechselnder Kapitel-/Abschnittstitel auf der Grundlinie der Seitenzahl fällt mit ihr weg) → `reading_order.dart` (Spaltenlücke suchen, Zweispalter-Regionen links vor rechts) → `regions.dart` (quer gesetzte Seiten – mindestens 30 % der Glyphen laufen senkrecht – als ein Bereich über die ganze Seite; Tabellen als Zellraster, mit `graphics` um ihre Linien erweitert; Abbildungen/Tabellen über Bildunterschriften: Kandidaten sind die Fläche rechts neben einer Randlegende (schmale, mehrzeilige Unterschrift bündig links in der Textspalte), die Fläche über einer Bild- bzw. unter einer Tabellenunterschrift und die Gegenrichtung. Sind `graphics` bekannt, gewinnt der erste Kandidat in dieser Reihenfolge, der Grafik enthält; der Bereich schrumpft auf diese Grafik samt anliegender Beschriftung, Fließtext und Formeln davor bleiben Text, nebeneinander gesetzte Teilbilder ohne eigene Unterschrift gehören zusammen. Ohne `graphics` entscheidet wie bisher nur der Text: Randlegende nur mit Beschriftungen daneben, sonst die Fläche bis zur nächsten Prosazeile. Zeilen, die nur wie eine Unterschrift beginnen („Fig. 2.19).“, „Figure 2.50 shows …“ oder eine Fortsetzung der Zeile darüber), sind Fließtext. Formeln über Formelzeichen und über Gleichungsnummern („(1)“, „(2.64)“): Was auf der Zeile einer Nummer steht, ist deren Gleichung, auch wenn ihre Symbole wie Wörter aussehen und die Zeile in Stücke zerfällt; eine Nummer am Zeilenende nach breiter Lücke zählt ebenso, eine Nummer auf eigener Zeile gehört zu den Zeilen direkt daneben. Weitere Zeilen treten bei, wenn sie ein Formelzeichen und kein Satzwort (ab vier Buchstaben) haben; Fließtext mit Formel im Satz bleibt Text. Muster in `text_patterns.dart`) → Lesereihenfolge mit Bereichen als Platzhalterzeilen → `paragraphs.dart` (Absätze dokumentweit, Fortsetzung über Spalten-/Seitenwechsel und über Abbildungen hinweg bei unvollendetem Satz) → `classify.dart` (Überschrift mit Ebene, Listeneintrag, Bildunterschrift, Absatz) → `hyphenation.dart` (Trennstriche über das Vokabular des Dokuments auflösen) → `engine.dart`.
- PDF-Adapter (`lib/core/pdf/`): `PdfAdapter.extractText(path)` liefert `DocumentInput`. pdfrx gibt nur Glyph + enge Glyph-Box (keine Schriftgröße, keine Bild-/Linienobjekte); der Adapter verwirft PDFium-Leerzeichen/Zeilenumbrüche, setzt stattdessen `wordStart`, rechnet in Top-down-Koordinaten um und bildet U+0002 (PDFium-Trennstrich am Zeilenende) auf `-` ab. Schriftgrößen schätzt die Engine aus Glyph-Höhen. Grafikflächen (`PageInput.graphics`) liest der Adapter aus einem groben Seitenbild: Seiten, für die `pageNeedsGraphics` gilt, werden mit 1 px/pt gerendert (längste Seite höchstens `PdfrxAdapter.maxGraphicsSide` = 2000 px); `detectGraphics` (`graphics_detector.dart`, reines Dart, läuft in `Isolate.run`) blendet die Glyph-Boxen aus, sammelt die übrigen nicht weißen Pixel in einem 3-pt-Raster und liefert je zusammenhängender Zeichnung eine Box (Flecken unter 6 pt entfallen). Beim Beispielbuch mit 266 Seiten kostet das auf dem Host rund 5 s.

### Reflow-Pipeline (beim Import, offline)

1. PDF in den App-Speicher kopieren: `books/<sha256>.pdf`. Der SHA-256 ist Dokument-ID und Duplikat-Schlüssel.
2. Adapter (`lib/core`) liest pro Seite Zeichen mit Position über pdfrx, für Seiten mit Bild-/Tabellenunterschrift zusätzlich die Grafikflächen aus einem groben Seitenbild.
3. Engine: Zeichen → Zeilen → Blöcke; Spalten und Lesereihenfolge erkennen, Kopf-/Fußzeilen und Seitenzahlen entfernen, Silbentrennung auflösen, Blocktyp bestimmen (Überschrift, Absatz, Liste, Bildunterschrift).
4. Tabellen, Abbildungen, Formeln als Bereiche markieren und einmalig als PNG-Ausschnitt rendern.
5. `ReflowDocument` als JSON speichern, mit `engineVersion`. Ändert sich die Engine-Version, bei Bedarf neu berechnen.
6. Verarbeitung im Hintergrund-Isolate; Fortschritt in der Bibliothek sichtbar. Ergebnis des Spikes (Task 02): pdfrx führt PDFium-Aufrufe ohnehin in einem eigenen Worker-Isolate aus; zusätzlich funktionieren Extraktion (`pdfrxInitialize` im Isolate) und Engine in `Isolate.run` (belegt durch `tests/app/core/pdf/background_extraction_test.dart`, auf dem Host; Android in Task 06 prüfen).

### Bibliothek und Import (Task 05)

- Datenbank `lib/core/database/app_database.dart` (drift, Datei `unpaged` im App-Speicher; im Test `AppDatabase(NativeDatabase.memory())`). Tabelle `Books`: `id` (SHA-256, Primärschlüssel), `title` (aus dem Dateinamen; pdfrx bietet keine Metadaten), `pageCount`, `importedAt`, `reflowStatus` (`ReflowStatus`), `reflowProgress`, seit Schema v5 `format` (siehe „Markdown-Dateien“), seit Schema v6 `author` (nullable, nur eBooks, siehe „eBooks“). `schemaVersion` begann bei 1; jede Schemaänderung erhöht sie und bekommt einen `onUpgrade`-Schritt plus Migrationstest.
- Dateiablage `BookFileStore` (`<App-Support-Verzeichnis>/books/<sha256>.pdf`); der Provider wird in `main()` mit dem echten Verzeichnis überschrieben.
- `ImportService` (`lib/features/import/domain/`): Bytes lesen → `%PDF`-Prüfung → SHA-256 → Duplikat? → Kopie schreiben → `PdfAdapter.inspect` (bei Fehler Kopie löschen) → Eintrag. Ergebnis `ImportSuccess` / `ImportDuplicate` / `ImportFailure`.
- Quellen sind `PdfSource`s: Dateiauswahl (`PdfPicker`, liest über `PlatformFile.xFile`, funktioniert auch mit `content://`) und Android-Intents (`IncomingPdfChannel`, MethodChannel `io.github.sphaerox.unpaged/incoming_pdf`; `MainActivity.kt` kopiert geteilte Inhalte nach `cacheDir/incoming/` und meldet Pfad + Name; Intent-Filter für `VIEW` und `SEND` mit `application/pdf`).
- Startbildschirm ist `LibraryScreen` (Liste, Leerzustand, Import-Button, Löschen mit Rückfrage); Antippen öffnet `ViewerScreen` mit der gespeicherten Kopie.

### Markdown-Dateien

- Format: `BookFormat` (`lib/core/files/book_format.dart`; `pdf`, `markdown`) steht als Spalte `format` in `Books` (Schema v5, Migration 4→5 ergänzt sie mit Standard `pdf`). `BookFormat.fromFileName` erkennt Markdown an den Endungen `.md`, `.markdown`, `.mdown`, `.mkd`. Die Kopie liegt unter `books/<sha256>.md` (`BookFileStore.fileFor(id, BookFormat.markdown)`).
- Import: `ImportService.importFile` entscheidet nach dem Dateinamen: Markdown-Endung → `importMarkdown` (kein NUL-Byte in den ersten 8 KiB, nicht leer; UTF-8, sonst Latin-1), alles andere → `importPdf` wie bisher. Markdown-Bücher haben `pageCount` 0 und `reflowStatus` `done`; sie brauchen keine Vorbereitung, `ReflowPipeline.needsWork` ist für sie immer `false` und die Bibliothek reiht sie nicht ein. `ImportFailure.format` sagt der Bibliothek, welche Fehlermeldung passt.
- Quellen: Die Dateiauswahl filtert nicht mehr nach Typ (`FilePicker.pickFile()` ohne Endungen): Android bietet nur Dateien an, deren Anbieter einen passenden MIME-Typ meldet, und `.md` kommt oft als `text/plain` oder unbekannt (vor Android 11 gibt es für `.md` keinen MIME-Typ). Was die App nicht lesen kann, lehnt der Import ab. Die Intent-Filter (`VIEW`, `SEND`) nehmen zusätzlich `text/markdown` und `text/x-markdown` an; `MainActivity.kt` benennt Inhalte ohne Namen dann `shared.md`.
- Parser (`lib/features/markdown/domain/markdown_document.dart`, reines Dart): `parseMarkdown` lässt `package:markdown` den Syntaxbaum bauen (Block-Syntaxen von `ExtensionSet.gitHubWeb`: Tabellen, Aufgabenlisten, Fußnoten, Alerts; dazu Durchstreichung, Emoji-Kürzel, Autolinks) und wandelt ihn in eigene Blöcke um: `MdHeading` (Ebene, Anker wie auf GitHub, doppelte mit `-1`, `-2`), `MdParagraph`, `MdCodeBlock`, `MdQuote` (Alerts mit `label`), `MdList`/`MdListItem` (`checked` bei Aufgaben), `MdTable`/`MdCell`, `MdRule`. Fließtext besteht aus `MdInline`-Läufen mit Schaltern (`bold`, `italic`, `strike`, `code`, `image`, `link`). YAML-Front-Matter am Anfang wird übersprungen; HTML-Tags im Text entfallen (`<br>` wird Zeilenumbruch), HTML-Blöcke zeigen nur ihren Text; Fußnoten stehen als nummerierte Liste am Ende. `MarkdownDocument.anchors` bildet Anker auf den Index des obersten Blocks ab.
- Anzeige: `MarkdownScreen` (`lib/features/markdown/presentation/`) zeigt die obersten Blöcke lazy in derselben Zwei-Sliver-Liste wie der Reader, in `SelectionArea` (Text kopierbar). `MarkdownBlockView`/`MarkdownText` (`markdown_view.dart`) formatieren: Überschriften in sechs Größen (Ebene 1 und 2 eine Stufe kleiner, wenn sie sonst über mehr als zwei Zeilen liefen), fett/kursiv/durchgestrichen, Inline-Code und Codeblöcke in `monospace` auf getönter Fläche (Codeblöcke scrollen seitwärts; solange eine Zeile über den rechten Rand geht, blendet der Rand aus), Zitate mit Randbalken, Listen mit gezeichneten Aufzählungszeichen (`MarkdownBullet`, unabhängig von den Glyphen der Leseschrift; ab der vierten Ebene rückt jede Ebene nur noch knapp ein), Aufgaben mit Kästchen, Tabellen mit Rahmen und Spaltenausrichtung.
- Tabellen (`MarkdownTable`, `markdown_table.dart`) laufen nie über den Rand. Jede Spalte wird mit `TextPainter` vermessen (längstes Wort, längste Zeile, höchstens 16 × Schriftgröße), dann wählt `fitTable` das Layout: passt die Tabelle, bleibt sie, wie sie ist (`natural`); sonst brechen die langen Spalten um, bis sie die Breite füllen, der Platz verteilt nach dem, was jede Spalte schrumpfen kann (`wrapped`); passen schon die längsten Wörter nicht nebeneinander oder bliebe einer umbrechenden Spalte weniger als 10 × Schriftgröße, wird die Tabelle in natürlicher Größe gezeichnet und wie ein Bild auf die Breite verkleinert (`picture`, mit Hinweis „Zum Vergrößern tippen“). Antippen öffnet `MarkdownTableZoomScreen` (Verschieben in alle Richtungen, Zoom mit zwei Fingern); Links in einer Bild-Tabelle funktionieren erst dort. Im eBook-Modus für PDFs sind Tabellen ohnehin Bildausschnitte mit derselben Zoom-Geste. Schrift, Größe, Zeilenabstand und Theme kommen aus den Lese-Einstellungen (`MarkdownStyle.of`); Farben nur aus dem `ColorScheme`.
- Links: `#anker` springt zur Überschrift bzw. Fußnote; `http(s)`-Links öffnet `ExternalLinkChannel` im Browser des Nutzers (Android lässt nur `https://` zu), alles andere meldet „Keine App gefunden, die den Link öffnen kann.“ Bilder werden nie geladen (offline, und importiert wird nur die Datei selbst): Es erscheint ein Bild-Symbol mit der Beschreibung.
- Lesestand: wie im eBook unter `ReadingView.ebook`, `blockId` `m<Index>` (`markdownBlockId`), `page` 1. Suche: `searchMarkdown` (`markdown_search.dart`) durchsucht den Text aller Blöcke; da es keine Seiten gibt, benennt `SearchScreen(hitLabel:)` die Treffer nach ihrer Überschrift (`sectionTitle`). Der Treffer springt zum Block, wird aber nicht markiert.
- Nicht für Markdown: Originalansicht, Markierungen/Notizen, Teilen/Drucken, Schnellscroll-Griff. ⋮-Menü: Suchen, Lese-Einstellungen. In der Bibliothek steht „Markdown“ statt der Seitenzahl, mit eigenem Icon.

### eBooks (EPUB und MOBI)

- Formate: `BookFormat.epub` (`.epub`) und `BookFormat.mobi` (`.mobi`, `.azw3`, `.azw`, `.prc`; MOBI 6 und KF8/AZW3), `BookFormat.isEbook`. Kopie unter `books/<sha256>.epub` bzw. `.mobi`. Kopiergeschützte Bücher (DRM) werden abgelehnt, nicht entschlüsselt.
- Modell (`lib/features/ebook/domain/ebook_document.dart`, reines Dart): `EbookDocument` mit flacher Liste von `EbookBlock`s (`heading`, `paragraph`, `listItem`, `code`, `image`, `table`, `rule`; Text als `MdInline`-Läufe aus dem Markdown-Modell, dazu `level`, `indent`, `quoteDepth`, `marker`, `continued`, `center`), `title`, `author`, `toc` (`TocEntry`: Titel, Blockindex, Tiefe), `images` (Schlüssel → Bytes) und `anchors` (Linkziel → Blockindex; `indexOfLink` fällt auf das Kapitel zurück). Block-IDs `e<Index>` (`ebookBlockId`), `ebookParserVersion` (bei jeder Änderung der Ausgabe erhöhen; Markierungen werden dann neu verankert).
- HTML → Blöcke (`html_blocks.dart`, `HtmlBlockConverter`): Leerraum zusammenfassen, Inline-Stile (fett, kursiv, durchgestrichen, Code), `<br>`, Bilder als eigene Blöcke, `pre`, `hr`, Tabellen (als `MdTable`, gezeichnet mit `MarkdownTable`), Überschriften, Listen mit Nummern, Zitate, `display:none`. CSS (`css_styles.dart`) wertet nur Klassenregeln (`.cls`, `tag.cls`) und `style`-Attribute für fett, kursiv, zentriert und versteckt aus. Jede `id` eines Kapitels wird Anker `<Kapitel>#<id>`.
- EPUB (`epub_parser.dart`): `META-INF/container.xml` → OPF (Metadaten `dc:title`/`dc:creator`, Manifest, Spine) → Kapitel in Spine-Reihenfolge; Inhaltsverzeichnis aus dem EPUB-3-Nav-Dokument oder der NCX, sonst aus den Überschriften h1–h3 (`toc.dart`). `encryption.xml` mit anderen Algorithmen als der Schrift-Verschleierung bedeutet DRM.
- MOBI (`mobi_parser.dart`, `mobi/`): PalmDB → Record 0 (PalmDOC- und MOBI-Header, EXTH 100 Autor, 503 Titel, 121 KF8-Grenze, 201 Titelbild) → Text-Records ohne Trailing Entries, entpackt mit PalmDOC-LZ77 oder HUFF/CDIC (`mobi_compression.dart`). MOBI 6: ein HTML-Dokument, `filepos`-Links und `recindex`-Bilder. KF8 (Version 8 oder Teil hinter der EXTH-121-Grenze): FDST-Flows, Skelett/Fragment-Index (`mobi_index.dart`: INDX/TAGX/IDXT/CNCX) setzen die Kapitel zusammen, `kindle:pos:fid:…:off:…`-Links und `kindle:embed:…`-Bilder. Linkziele werden als `<a id>` an Byte-Positionen eingefügt. Inhaltsverzeichnis aus dem NCX-Index. Das EXTH-Titelbild kommt als erster Block dazu, wenn das Buch es nicht selbst zeigt.
- Parsen: `parseEbook(bytes, format)`; die App nutzt `ebookParserProvider` (Standard `parseEbookInBackground`, `Isolate.run`). Fehler werfen `EbookFormatException` (`drm` für Kopierschutz).
- Import: `ImportService.importEbook` parst vor dem Speichern (kaputt → `ImportFailure`, DRM → `ImportFailure(drm: true)`), Titel aus den Metadaten (sonst Dateiname), `author`, `pageCount` 0, `reflowStatus` `done`; keine Vorbereitung. Android-Intents (`VIEW`, `SEND`) nehmen zusätzlich `application/epub+zip`, `application/x-mobipocket-ebook`, `application/vnd.amazon.ebook` und `application/vnd.amazon.mobi8-ebook` an; ohne Namen benennt `MainActivity.kt` sie `shared.epub` bzw. `shared.mobi`.
- Anzeige: `EbookScreen` (`lib/features/ebook/presentation/`) parst bei jedem Öffnen (`ebookDocumentProvider((bookId, format))`) und zeigt die Blöcke in derselben Zwei-Sliver-Liste wie Reader und Markdown, mit `FastScrollThumb` (Prozent, beim Ziehen mit Kapitel). `EbookBlockView` nutzt `MarkdownStyle` und `markdownInlineStyle`; jeder Textblock ist ein `SelectableText.rich` mit Link-Recognizern. Bilder als `MemoryImage` (höchstens 80 % der Bildschirmhöhe), Antippen öffnet `ImageZoomScreen`.
- ⋮-Menü: Suchen (`searchEbook`, Treffer nach Kapitel benannt, `SearchHitBar` wie im Reader), Inhaltsverzeichnis (Bottom-Sheet, springt zum Block), Markierungen (Liste mit Kapitel statt Seite, springt über `initialBlockId`), Lese-Einstellungen. Links: interne springen, `http(s)` über `ExternalLinkChannel`, sonst SnackBar.
- Markierungen und Lesestand wie im eBook-Modus für PDFs: `ReadingView.ebook`, `page` 1, `blockId` `e<Index>`, `engineVersion` = `ebookParserVersion`; Neuverankerung mit `reanchorInBlocks` über die Textblöcke. Bibliothek: Icon `menu_book`, Untertitel „Autor · EPUB · 25 % gelesen“.

### Reflow-Pipeline in der App (Task 06)

- `ReflowPipeline` (`lib/features/reflow/domain/`): `extractText` (pdfrx, PDFium im pdfrx-Worker-Isolate) → weniger als 20 Glyphen pro Seite ⇒ `noText` → Engine in `Isolate.run` → Bereiche mit `PdfAdapter.renderRegions` als PNG (Skalierung 3 px/pt, längste Seite höchstens `PdfrxAdapter.maxCropSide` = 3000 px; Pixel werden vor `PdfImage.dispose()` in Dart-Speicher kopiert, weil `dispose` den nativen Puffer freigibt, PNG-Kodierung in `Isolate.run`, eigener Encoder `lib/core/pdf/png_encoder.dart`) → `ReflowStore`. Status und Fortschritt (0 → 0,3 → 0,6 → 0,9 → 1) stehen in `Books`; Fehler ⇒ `failed` und Cache gelöscht.
- `ReflowStore`: `<App-Support>/reflow/<sha256>/document.json` (atomar geschrieben) und `…/crops/<blockId>.png`.
- `ReflowScheduler` (Interface `ReflowQueue`, Provider `reflowSchedulerProvider`) arbeitet Bücher nacheinander ab. Beim Start der Bibliothek: alle `pending`/`running` (unterbrochen) und `done` mit älterer `engineVersion` neu; `failed`/`noText` werden nicht automatisch wiederholt. Nach einem Import wird das Buch eingereiht.
- Löschen eines Buchs entfernt auch seinen Reflow-Cache.

### eBook-Ansicht (Task 07)

- `ReaderScreen` (`lib/features/reader/presentation/`) lädt das Dokument über `reflowDocumentProvider(bookId)` und zeigt die Blöcke in einer `ListView.builder` (lazy). Stile: Überschrift nach `level` (`headlineSmall` / `titleLarge` / `titleMedium`), Absatz `bodyLarge`, Listeneintrag eingerückt, Bildunterschrift kursiv. Bereiche als `Image.file` aus dem `ReflowStore`; Antippen öffnet eine Zoom-Ansicht (`InteractiveViewer`, Doppeltipp zoomt).
- Fehlt das Dokument oder ist es beschädigt: Hinweis + „Neu vorbereiten“ (Status `pending`, `reflowSchedulerProvider.enqueue`).
- Umschalten: `ViewerScreen` (mit `bookId`) hat eine Aktion „eBook-Ansicht“, die nur bei `ReflowStatus.done` wechselt (sonst SnackBar mit Status); `ReaderScreen` hat „Originalansicht“. Gewechselt wird per `pushReplacement`; der Sprung an die passende Stelle folgt in Task 09.

### Lese-Einstellungen (Task 08)

- `ReaderSettings` (`lib/features/settings/domain/`): Schrift (`literata`, `atkinson`, `system`), Größe 14–30 in 2er-Schritten (Standard 18), Zeilenabstand 1,2–2,0 in 0,1-Schritten (Standard 1,5), Theme (`light`, `dark`, `sepia`). Gespeichert als Schlüssel/Wert-Zeilen (`reader.*`) in der Tabelle `Preferences` (`schemaVersion` 2, Migration 1→2 legt sie an, Test `tests/app/core/database/migration_test.dart`).
- `readerSettingsProvider` (AsyncNotifier) wendet Änderungen sofort an und speichert sie. Das Theme gilt für die ganze App (`lib/core/theme/app_theme.dart`, Sepia mit eigenem Hintergrund `sepiaBackground`); Schrift/Größe/Zeilenabstand gelten im eBook-Modus. Bedienung über das Bottom-Sheet „Lese-Einstellungen“ im Reader.

### Lesestand (Task 09)

- Tabelle `ReadingPositions` (Schlüssel `bookId` + `view`, `page`, `blockId`, `progress`, `updatedAt`; Schema v3). `ReadingPositionRepository` speichert pro Ansicht, liefert `lastUsed` und den Fortschritt je Buch für die Bibliothek.
- Original: `PdfAdapter.pageView(path, controller:, initialPage:, onPageChanged:)` (pdfrx `initialPageNumber` / `PdfViewerParams.onPageChanged`); jeder Seitenwechsel wird gespeichert.
- eBook: Liste als `CustomScrollView` mit zwei Slivern um einen Mittel-Sliver, damit sie direkt bei einem Block startet; nach Scroll-Ende (im nächsten Frame) wird der oberste Block gespeichert.
- Zuordnung (`lib/features/progress/domain/reading_position.dart`): Seite → erster Block dieser Seite bzw. nächster danach; Block → Quellseite; fehlt die gespeicherte Block-ID (neue Engine-Version), gilt die gespeicherte Seite.
- Bibliothek: Antippen öffnet die zuletzt genutzte Ansicht an der gespeicherten Stelle (eBook nur bei `done`), Fortschritt „· 25 % gelesen“. Löschen entfernt auch die Positionen.

### Markierungen im Original (Task 10)

- Tabelle `Annotations` (Schema v4; für beide Ansichten): Buch, Ansicht, Seite, Zeichenbereich `start`/`end`, Zitat, Farbe (`HighlightColor`), Notiz; für das eBook zusätzlich `blockId`, `prefix`/`suffix` (Kontext), `engineVersion`, `orphaned`. `AnnotationRepository` (`lib/features/annotations/`).
- Original: Die Auswahl kommt aus pdfrx (`customizeContextMenuItems` → `getSelectedTextRanges()`, Zeichenindizes in `PdfPageText.fullText` von `loadStructuredText`). Die App ersetzt das pdfrx-Menü nicht (kein `buildContextMenu`), sondern stellt ihre Aktionen vor „Kopieren“/„Alle auswählen“: Ein eigenes Menü, das selbst ein `Positioned` liefert, wurde von pdfrx ein zweites Mal positioniert und erschien im Release-Build als grauer Kasten. Der Adapter liefert `PdfSelection`s an `SelectionAction`s („Markieren“, „Notiz hinzufügen“), berechnet mit `textRects(path, page, start, end)` die Rechtecke je Zeile und zeichnet `PageHighlight`s als Overlays (`pageOverlaysBuilder`, Tippen über `PdfOverlayInteractionRegion`).
- Antippen einer Markierung öffnet ein Sheet (Zitat, Farbe, Notiz, Löschen); die Liste „Markierungen“ springt zur Seite. Die PDF-Datei wird nie verändert; Löschen eines Buchs entfernt seine Markierungen.

### Markierungen im eBook-Modus (Task 11)

- Reader-Blöcke sind `SelectableText.rich`; Markierungen erscheinen als farbige Spans. Das Kontextmenü stellt „Markieren“ und „Notiz hinzufügen“ vor die Standardeinträge (Android verschiebt hintere Einträge ins ⋮-Menü); Antippen innerhalb einer Markierung öffnet das Bearbeiten-Sheet. Eine Markierung liegt immer in genau einem Block (Auswahl über Blockgrenzen ist nicht möglich).
- Verankerung (`lib/features/annotations/domain/reanchor.dart`; `reanchor` für `ReflowDocument`, `reanchorInBlocks` für beliebige Listen aus ID + Text, genutzt von eBooks): Block-ID + Offsets im Blocktext + Zitat mit je 30 Zeichen Kontext davor/danach + `engineVersion`. Beim Öffnen des Readers werden Markierungen mit anderer Engine-Version (oder verwaiste) neu verankert: gleiche Block-ID mit gleichem Zitat → bleibt; sonst Suche nach dem Zitat im ganzen Dokument, bei mehreren Treffern entscheidet der Kontext; nicht gefunden → `orphaned` (bleibt erhalten, erscheint in der Liste als „In der aktuellen Fassung nicht gefunden“).
- Die Liste „Markierungen“ im Reader springt zum Block (`ReaderScreen.initialBlockId`).

### Schnelllesen (RSVP, experimentell)

- Schalter „Experimentell → Schnelllesen (RSVP)“ unten im Bottom-Sheet „Lese-Einstellungen“ (das Sheet scrollt jetzt). Gespeichert als `ExperimentalSettings` (`lib/features/settings/domain/experimental_settings.dart`: `speedReading`, Standard aus; `wordsPerMinute` 100–1000 in 50er-Schritten, Standard 300) unter den Schlüsseln `experimental.*` in `Preferences` (`ExperimentalSettingsRepository`, `experimentalSettingsProvider`). Keine Schemaänderung.
- Logik (`lib/features/rsvp/domain/rsvp.dart`, reines Dart): `rsvpWords` zerlegt Blocktexte an Leerraum; `orpIndex` liefert den Ankerbuchstaben (Optimal Recognition Point) leicht links der Wortmitte, Satzzeichen davor/danach zählen nicht (1 Buchstabe → 0, 2–5 → 1, 6–9 → 2, 10–13 → 3, länger → 4); `rsvpDelay` = 60 000 ms / WpM, ×2 am Satzende, ×1,5 nach Komma/Semikolon/Doppelpunkt/Gedankenstrich, ×1,3 bei mehr als 8 Buchstaben.
- Anzeige: `RsvpScreen` (`lib/features/rsvp/presentation/rsvp_screen.dart`) zeigt ein Wort nach dem anderen; `RsvpWordView` teilt es in Text davor (rechtsbündig, Flex 2), Ankerbuchstabe (`colorScheme.error`, rot) und Rest (Flex 3), sodass der Anker immer an derselben Stelle bei etwa 40 % der Breite zwischen zwei Markierungsstrichen steht. Schrift aus den Lese-Einstellungen (1,8 × Größe). Bedienung: Antippen des Worts oder Play/Pause, Wort zurück/vor, Schieberegler, „3 / 120“, Tempo −/+ (wird gespeichert). Am letzten Wort stoppt die Wiedergabe; Play beginnt dann von vorn.
- Pausen: Das letzte Wort eines Absatzes (Blockwechsel laut `RsvpScreen.blocks`, bei einer Textauswahl keiner) bleibt 3 Takte stehen (`rsvpDelay(paragraphEnd: true)`). Konzentrationspausen (`ExperimentalSettings.focusBreaks`, Schlüssel `experimental.focusBreaks`, Standard an; Chip „Konzentrationspausen“ unter dem Tempo): Nach mindestens 1 Minute Lesezeit (`rsvpFocusBreakEvery`, Summe der Anzeigedauern) kommt am nächsten Satz- oder Absatzende (`rsvpFocusBreakDue`, nie mitten im Satz) eine Pause von 2,5 s (`rsvpFocusBreakLength`): „Kurze Pause“ und der gerade gelesene Satz (ab `rsvpSentenceStart`, höchstens 40 Wörter) zum nochmal Lesen, danach geht es von selbst weiter. Hintergrund: Bei RSVP fehlt das Zurückspringen mit den Augen, das das Verständnis stützt (Schotter, Tran & Rayner 2014); Absatzpausen sind bei RSVP-Readern üblich.
- Bildschirm bleibt an: Während die Wörter laufen, ruft `RsvpScreen` `ScreenAwakeChannel.keepOn(true)` (`lib/core/platform/screen_awake_channel.dart`, MethodChannel `io.github.sphaerox.unpaged/screen_awake`, Methode `keepOn` mit `on`; Android `ScreenAwake.kt` setzt bzw. löscht `FLAG_KEEP_SCREEN_ON` am Fenster, keine Berechtigung). Pause, letztes Wort und Verlassen geben den Bildschirm wieder frei. Fehlt die Plattformseite (Tests), passiert nichts.
- Zurück an die Lesestelle: Die Einstiege übergeben `RsvpPassage`s (`(block: Index, text: …)`); `rsvpPassageWords` merkt sich zu jedem Wort seinen Block. `RsvpScreen.onStop` meldet das erreichte Wort bei Pause, am Ende und beim Verlassen (`PopScope`); der Leser springt dann mit `jumpTo` zu diesem Block und speichert ihn als Leseposition. Gilt für „Ab hier“ und „Von Anfang an“, nicht für eine Textauswahl.
- Einstiege (nur bei eingeschaltetem Schalter, `speed_read_entries.dart`): ⋮-Eintrag „Schnelllesen“ im eBook-Modus für PDFs, in EPUB/MOBI und Markdown mit Auswahl „Ab hier“ (ab dem obersten sichtbaren Block bis zum Ende) oder „Von Anfang an“; Bereiche, Bilder, Tabellen und Linien werden übersprungen. Textauswahl-Aktion „Schnelllesen“ (nach „Markieren“/„Notiz hinzufügen“) liest nur den markierten Text: im Reader und in eBooks innerhalb eines Blocks, in Markdown (`SelectionArea`) auch über mehrere Absätze. Nicht in der Originalansicht.

### App-Leiste

- Jeder Bildschirm zeigt rechts nur zwei Knöpfe: den GitHub-Link (`GitHubButton`, Tooltip „Unpaged auf GitHub“) und ein ⋮-Menü (Tooltip „Weitere Optionen“) mit allen übrigen Aktionen als `MenuEntry` (Icon + Text). Gebaut über `appBarActions([...])` aus `lib/core/widgets/app_bar_actions.dart`; ohne Einträge (Bibliothek) nur der GitHub-Link. Neue Aktionen kommen als Eintrag ins Menü, nicht als eigenes Icon.
- Original: Suchen, Markierungen, eBook-Ansicht, PDF teilen, Drucken. eBook: Suchen, Markierungen, Lese-Einstellungen, (Schnelllesen), Originalansicht, PDF teilen, Drucken. „Schnelllesen“ erscheint nur, wenn es unter „Experimentell“ eingeschaltet ist.
- `ExternalLinkChannel` (`lib/core/platform/external_link_channel.dart`, MethodChannel `io.github.sphaerox.unpaged/links`, Methode `open` mit `url`; Android `ExternalLink.kt`, nur `https://`) liefert `false`, wenn kein Browser da ist → SnackBar „Keine App gefunden, die den Link öffnen kann.“ URL: `gitHubUrl`.

### Suche und Schnellscrollen

- Reine Suchlogik in `lib/features/search/domain/text_search.dart`: `findMatches` (ohne Groß-/Kleinschreibung; ein Leerzeichen der Anfrage passt auf jede Folge von Leerraum, damit Phrasen über PDF-Zeilenumbrüche gefunden werden; Offsets zeigen immer in den Originaltext), `snippetAround` (Treffer mit Kontext), `searchPages` (Seitentexte als Stream) und `searchBlocks` (Textblöcke des eBooks, Bereiche ausgenommen). Höchstens `searchHitLimit` = 500 Treffer, darüber Hinweis.
- `SearchScreen` (`lib/features/search/presentation/`): Vollbild mit Suchfeld und Trefferliste („Seite N“ + Ausschnitt), gibt den angetippten `SearchHit` zurück; die letzte Anfrage wird beim erneuten Öffnen wieder gezeigt.
- `SearchSession` (`lib/features/search/presentation/search_session.dart`) gehört der jeweiligen Ansicht: hält Anfrage, alle Treffer und den gezeigten Treffer (`select`, `next`/`previous` mit Umlauf am Ende, `close`). `run` reicht die Treffer an die Liste weiter, sucht aber weiter, wenn die Liste früh geschlossen wird, damit das Weitersuchen alle Treffer erreicht.
- `SearchHitBar`: Leiste unter der Ansicht, solange ein Treffer gezeigt wird: Schließen, Position „3 / 17“ (antippen öffnet die Trefferliste wieder), vorheriger und nächster Treffer. Original als `bottomNavigationBar`, eBook unter der Blockliste. Jeder Schritt springt zum Treffer und markiert ihn; Schließen entfernt Leiste und Markierung.
- Original: Texte kommen aus `PdfAdapter.pageTexts(path)` (`loadStructuredText`, Offsets passend zu `textRects`). Der Treffer wird als `PageHighlight` (Id −1, Farbe `colorScheme.tertiary`) markiert und die Ansicht springt per `PageViewController.goToPage` dorthin.
- `PageViewController` (`lib/core/pdf/pdf_adapter.dart`) gehört dem `ViewerScreen` und wird an `pageView(controller:)` übergeben; der pdfrx-Adapter ordnet ihm per `Expando` genau einen `PdfViewerController` zu (pdfrx übernimmt nur den Controller des ersten Builds) und blendet damit `PdfViewerScrollThumb` (Griff mit Seitenzahl, rechts) als `viewerOverlayBuilder` ein.
- eBook: `_BlockList` hält den Startblock als Zustand; ein Sprung (Suche, Griff) setzt ihn neu und scrollt auf 0, damit auch weit entfernte Blöcke ohne Messen der Zwischenhöhen erreicht werden. `FastScrollThumb` zeigt die Seite des obersten Blocks, beim Ziehen zusätzlich eine Blase „Seite N“; die Position wird beim Springen gespeichert. Der Suchtreffer wird im Block als Span markiert (bis zum nächsten Treffer oder bis die Suche geschlossen wird).

### Teilen und Drucken

- `pdfShareEntries` (`lib/features/share/presentation/share_menu.dart`) liefert die Einträge „PDF teilen“ und „Drucken“ für das ⋮-Menü von `ViewerScreen` und `ReaderScreen`. Geteilt bzw. gedruckt wird immer die unveränderte Original-PDF des Buchs, auch aus dem eBook-Modus; Dateiname/Druckauftrag = Buchtitel (`PdfShareChannel.fileNameFor`).
- `PdfShareChannel` (`lib/core/platform/`, MethodChannel `io.github.sphaerox.unpaged/share_pdf`, Methoden `share`/`print` mit `path` + `name`) liefert `false`, wenn kein Ziel verfügbar ist → SnackBar „Keine App zum Teilen oder Drucken gefunden.“
- Android (`PdfShare.kt`): Teilen kopiert die Datei nach `cacheDir/shared/<Titel>.pdf` (Ordner wird je Vorgang geleert) und öffnet `ACTION_SEND` über den Share-Chooser mit `FileProvider`-URI (`${applicationId}.fileprovider`, freigegeben ist nur `cache/shared/`, `res/xml/file_paths.xml`). Drucken übergibt die Datei per `PrintDocumentAdapter` unverändert an `PrintManager` (Systemdruckdialog, auch „Als PDF speichern“).

### Markierungen und Lesestand

- Original: verankert an Seite + Zeichenbereich.
- eBook: verankert an Block-ID + Offset, zusätzlich Textzitat mit Kontext, damit sie nach Neuberechnung wieder zugeordnet werden können.
- Lesestand pro Ansicht; beim Wechsel springt die App über die Quellseite des Blocks an die passende Stelle.
- Markierungen werden nur in der App-Datenbank gespeichert, nie in die PDF geschrieben, und nicht zwischen den Ansichten abgeglichen.

## Umgebung

- Flutter-SDK vom Kanal `stable` (eingerichtet mit Flutter 3.50.0 / Dart 3.14); die SDK-Untergrenze steht in `pubspec.yaml` (`environment`).
- Android: `applicationId`/`namespace` `io.github.sphaerox.unpaged` (festgelegt bei der Umbenennung in Unpaged, 2026-11-18), `minSdk = 24` in `android/app/build.gradle.kts`.
- App-Icon: Master ist `assets/branding/unpaged_icon.svg` (nicht im App-Bundle, Farben `#1F2A5C`, `#F4F1EA`, `#FF8A5B`). Daraus abgeleitet, ohne Generator-Abhängigkeit: Adaptive Icon ab API 26 (`mipmap-anydpi-v26/ic_launcher.xml` mit Vector-Drawables `ic_launcher_foreground`/`ic_launcher_monochrome` und Farbe `ic_launcher_background`; die `<group>` bildet die Master-Koordinaten mit Faktor 0,42 in die 66-dp-Safe-Zone ab) und PNG-Fallbacks `mipmap-*/ic_launcher.png` für API 24/25. Bei Änderungen am Master alle drei Stellen mitziehen.
- Material-Widgets immer aus `package:material_ui/material_ui.dart` importieren. Lokalisierung: `AppLocalizations.delegate` plus `GlobalMaterialLocalizations.delegates` aus `material_ui` (die Delegates aus `flutter_localizations` reichen für Material-Widgets nicht).
- pdfrx in der App vor direkter Dokument-API mit `pdfrxFlutterInitialize()` initialisieren; in Host-Tests (`flutter test`) stattdessen `pdfrxInitialize(tmpPath: ...)` aus pdfrx_engine, da dort keine Flutter-Plugins laufen.
- Abhängigkeiten nur mit `flutter pub add` / `flutter pub get` (im Engine-Paket `dart pub`). `pubspec.lock` der App wird versioniert.

## Offene Entscheidungen

- Copyright-Inhaber der MIT-Lizenz: „The Unpaged authors“ (entschieden, LICENSE folgt in Task 12).

---
Pflege: Bei Änderungen an Stack oder Architektur diese Datei sofort aktualisieren.
