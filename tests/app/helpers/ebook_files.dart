// HTML fixtures are split into adjacent strings at tag boundaries, where
// no whitespace belongs.
// ignore_for_file: no_adjacent_strings_in_list

import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

/// A tiny valid PNG (1 × 1 pixel).
final Uint8List tinyPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAE'
  'hQGAhKmMIQAAAABJRU5ErkJggg==',
);

/// Builds an EPUB in memory: [files] are paths inside the archive with
/// their content (String or bytes). `mimetype` and the container come
/// first, as the format wants.
Uint8List buildZip(Map<String, Object> files) {
  final archive = Archive();
  files.forEach((path, content) {
    final bytes = content is String
        ? utf8.encode(content)
        : content as List<int>;
    archive.addFile(ArchiveFile.bytes(path, bytes));
  });
  return Uint8List.fromList(ZipEncoder().encode(archive));
}

/// The files of a ZIP archive, by path.
Map<String, Object> unzip(Uint8List zip) => {
  for (final file in ZipDecoder().decodeBytes(zip).files)
    if (file.isFile) file.name: file.content,
};

const containerXml = '''
<?xml version="1.0"?>
<container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container">
  <rootfiles>
    <rootfile full-path="OEBPS/content.opf" media-type="application/oebps-package+xml"/>
  </rootfiles>
</container>''';

/// An XHTML chapter with [body].
String xhtml(String body, {String head = ''}) =>
    '''
<?xml version="1.0" encoding="utf-8"?>
<!DOCTYPE html>
<html xmlns="http://www.w3.org/1999/xhtml" xmlns:epub="http://www.idpf.org/2007/ops">
<head><title/>$head</head>
<body>$body</body>
</html>''';

/// An OPF package document.
String opf({
  required String manifest,
  required String spine,
  String metadata = '<dc:title>Book</dc:title>',
  String spineAttributes = '',
}) =>
    '''
<?xml version="1.0" encoding="UTF-8"?>
<package xmlns="http://www.idpf.org/2007/opf" version="3.0" unique-identifier="id">
  <metadata xmlns:dc="http://purl.org/dc/elements/1.1/">$metadata</metadata>
  <manifest>$manifest</manifest>
  <spine $spineAttributes>$spine</spine>
</package>''';

/// An EPUB with chapters `OEBPS/Text/ch<n>.xhtml` holding [chapters], plus
/// [extra] files (paths below `OEBPS/`) listed in the manifest with
/// [extraItems].
Uint8List simpleEpub(
  List<String> chapters, {
  String metadata = '<dc:title>Book</dc:title>',
  Map<String, Object> extra = const {},
  String extraItems = '',
  String spineAttributes = '',
}) => buildZip({
  'mimetype': 'application/epub+zip',
  'META-INF/container.xml': containerXml,
  'OEBPS/content.opf': opf(
    metadata: metadata,
    manifest: [
      for (var i = 0; i < chapters.length; i++)
        '<item id="c${i + 1}" href="Text/ch${i + 1}.xhtml" '
            'media-type="application/xhtml+xml"/>',
      extraItems,
    ].join('\n'),
    spine: [
      for (var i = 0; i < chapters.length; i++) '<itemref idref="c${i + 1}"/>',
    ].join(),
    spineAttributes: spineAttributes,
  ),
  for (var i = 0; i < chapters.length; i++)
    'OEBPS/Text/ch${i + 1}.xhtml': xhtml(chapters[i]),
  for (final MapEntry(:key, :value) in extra.entries) 'OEBPS/$key': value,
});
