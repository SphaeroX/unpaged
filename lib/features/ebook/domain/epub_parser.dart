import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html;
import 'package:path/path.dart' as p;
import 'package:unpaged/features/ebook/domain/css_styles.dart';
import 'package:unpaged/features/ebook/domain/ebook_document.dart';
import 'package:unpaged/features/ebook/domain/html_blocks.dart';
import 'package:unpaged/features/ebook/domain/toc.dart';
import 'package:xml/xml.dart';

/// Reads an EPUB (2 or 3): metadata, the chapters of the spine, the table
/// of contents (navigation document or NCX) and the pictures shown.
///
/// Throws [EbookFormatException] for files that are not EPUBs and for
/// copy-protected (DRM) books.
EbookDocument parseEpub(Uint8List bytes) {
  final Archive archive;
  try {
    archive = ZipDecoder().decodeBytes(bytes);
  } on Object {
    throw const EbookFormatException('not a ZIP archive');
  }
  final files = {
    for (final file in archive.files)
      if (file.isFile) file.name: file,
  };
  Uint8List? read(String path) => files[path]?.content;
  String? text(String path) => switch (read(path)) {
    final b? => _decode(b),
    null => null,
  };

  _checkEncryption(text('META-INF/encryption.xml'));

  final container = _xml(text('META-INF/container.xml'), 'container');
  final opfPath = container
      .findAllElements('rootfile')
      .map((e) => e.getAttribute('full-path'))
      .nonNulls
      .firstOrNull;
  if (opfPath == null) throw const EbookFormatException('no package document');
  final package = _xml(text(opfPath), 'package document');
  final opfDir = p.url.dirname(opfPath);

  final manifest = <String, _Item>{};
  for (final item in package.findAllElements('item')) {
    final id = item.getAttribute('id');
    final href = item.getAttribute('href');
    if (id == null || href == null) continue;
    manifest[id] = _Item(
      path: _resolve(opfDir, href),
      mediaType: item.getAttribute('media-type') ?? '',
      properties: (item.getAttribute('properties') ?? '').split(' '),
    );
  }

  var styles = CssStyles.none;
  for (final item in manifest.values) {
    if (item.mediaType != 'text/css') continue;
    if (text(item.path) case final css?) styles = styles.add(css);
  }

  final blocks = <EbookBlock>[];
  final anchors = <String, int>{};
  final shown = <String>{};
  var chapter = '';
  final converter = HtmlBlockConverter(
    blocks: blocks,
    anchors: anchors,
    styles: styles,
    resolveLink: (a) => _link(chapter, a.attributes['href']),
    resolveImage: (img) {
      final src = imageSource(img);
      if (src == null || src.startsWith('data:')) return null;
      final path = _resolve(p.url.dirname(chapter), src);
      if (!files.containsKey(path) || !_isPicture(path)) return null;
      shown.add(path);
      return path;
    },
  );
  final spine = package.findAllElements('spine').firstOrNull;
  for (final ref in spine?.findElements('itemref') ?? <XmlElement>[]) {
    final item = manifest[ref.getAttribute('idref')];
    if (item == null || !_isDocument(item.mediaType)) continue;
    final source = text(item.path);
    if (source == null) continue;
    chapter = item.path;
    converter.addChapter(parseXhtml(source), chapter);
  }
  if (anchors.isEmpty) throw const EbookFormatException('no chapters');

  final navItem = manifest.values
      .where((i) => i.properties.contains('nav'))
      .firstOrNull;
  final ncxItem =
      manifest[spine?.getAttribute('toc')] ??
      manifest.values
          .where((i) => i.mediaType == 'application/x-dtbncx+xml')
          .firstOrNull;
  var raw = <RawTocEntry>[];
  if (navItem != null) raw = _navToc(text(navItem.path), navItem.path);
  if (raw.isEmpty && ncxItem != null) {
    raw = _ncxToc(text(ncxItem.path), ncxItem.path);
  }

  final metadata = package.findAllElements('metadata').firstOrNull;
  String? meta(String name) {
    final values = [
      for (final e in metadata?.childElements ?? <XmlElement>[])
        if (e.localName == name && e.innerText.trim().isNotEmpty)
          e.innerText.trim().replaceAll(RegExp(r'\s+'), ' '),
    ];
    return values.isEmpty ? null : values.join(', ');
  }

  final title = meta('title');
  return EbookDocument(
    title: title,
    author: meta('creator'),
    blocks: List.unmodifiable(blocks),
    anchors: Map.unmodifiable(anchors),
    toc: resolveToc(raw, anchors, blocks),
    images: {for (final path in shown) path: read(path)!},
  );
}

/// An XHTML document, parsed leniently: self-closed tags such as
/// `<title/>` or `<div/>`, which an HTML parser would leave open, are
/// closed first.
dom.Document parseXhtml(String source) => html.parse(
  source.replaceAllMapped(_selfClosed, (m) {
    final tag = m[1]!;
    return _voidTags.contains(tag.toLowerCase())
        ? m[0]!
        : '<$tag${m[2]}></$tag>';
  }),
);

class _Item {
  const new({
    required this.path,
    required this.mediaType,
    required this.properties,
  });

  final String path;
  final String mediaType;
  final List<String> properties;
}

final _selfClosed = RegExp(r'<([a-zA-Z][\w:-]*)((?:\s[^<>]*?)?)\s*/>');

const _voidTags = {
  'area',
  'base',
  'br',
  'col',
  'embed',
  'hr',
  'img',
  'input',
  'link',
  'meta',
  'param',
  'source',
  'track',
  'wbr',
  // SVG and MathML elements may be empty.
  'image',
  'path',
  'rect',
  'circle',
  'line',
  'polygon',
  'polyline',
  'ellipse',
  'use',
  'mspace',
};

/// Algorithms that only obfuscate embedded fonts; anything else in
/// `encryption.xml` is copy protection.
const _fontObfuscation = {
  'http://www.idpf.org/2008/embedding',
  'http://ns.adobe.com/pdf/enc#RC',
};

void _checkEncryption(String? encryption) {
  if (encryption == null) return;
  final XmlDocument doc;
  try {
    doc = XmlDocument.parse(encryption);
  } on Object {
    return;
  }
  for (final method in doc.findAllElements(
    'EncryptionMethod',
    namespaceUri: '*',
  )) {
    final algorithm = method.getAttribute('Algorithm');
    if (algorithm != null && !_fontObfuscation.contains(algorithm)) {
      throw const EbookFormatException('encrypted content', drm: true);
    }
  }
}

XmlDocument _xml(String? source, String what) {
  if (source == null) throw EbookFormatException('no $what');
  try {
    return XmlDocument.parse(source);
  } on Object {
    throw EbookFormatException('broken $what');
  }
}

String _decode(Uint8List bytes) {
  final text = utf8.decode(bytes, allowMalformed: true);
  return text.startsWith('﻿') ? text.substring(1) : text;
}

bool _isDocument(String mediaType) =>
    mediaType == 'application/xhtml+xml' ||
    mediaType == 'text/html' ||
    mediaType == 'application/x-dtbook+xml';

bool _isPicture(String path) => const {
  '.jpg',
  '.jpeg',
  '.png',
  '.gif',
  '.webp',
  '.bmp',
}.contains(p.url.extension(path).toLowerCase());

/// [href] relative to [dir], percent escapes decoded, without fragment.
String _resolve(String dir, String href) {
  final path = href.split('#').first;
  String decoded;
  try {
    decoded = Uri.decodeFull(path);
  } on Object {
    decoded = path;
  }
  final joined = dir.isEmpty || dir == '.' ? decoded : p.url.join(dir, decoded);
  return p.url.normalize(joined);
}

final _scheme = RegExp('^[a-zA-Z][a-zA-Z0-9+.-]*:');

/// An internal link (`#<path>#<id>`) or a web address; `null` for none.
String? _link(String chapter, String? href) {
  if (href == null || href.trim().isEmpty) return null;
  final target = href.trim();
  if (_scheme.hasMatch(target)) return target;
  final hash = target.indexOf('#');
  final fragment = hash < 0 ? null : target.substring(hash + 1);
  final path = hash == 0 ? chapter : _resolve(p.url.dirname(chapter), target);
  return fragment == null || fragment.isEmpty ? '#$path' : '#$path#$fragment';
}

/// The `toc` navigation of an EPUB 3 navigation document.
List<RawTocEntry> _navToc(String? source, String navPath) {
  if (source == null) return const [];
  final doc = parseXhtml(source);
  final navs = doc.querySelectorAll('nav');
  final nav =
      navs.where((n) {
        final type = n.attributes.entries
            .where((a) => a.key.toString().endsWith('type'))
            .map((a) => a.value)
            .join(' ');
        return type.split(' ').contains('toc');
      }).firstOrNull ??
      navs.firstOrNull;
  final list = nav?.children.where((c) => c.localName == 'ol').firstOrNull;
  if (list == null) return const [];
  final out = <RawTocEntry>[];
  void walk(dom.Element ol, int depth) {
    for (final li in ol.children.where((c) => c.localName == 'li')) {
      final a = li.children.where((c) => c.localName == 'a').firstOrNull;
      final href = a?.attributes['href'];
      final title = (a?.text ?? '').replaceAll(RegExp(r'\s+'), ' ').trim();
      if (href != null && title.isNotEmpty) {
        out.add(RawTocEntry(title, _link(navPath, href)!.substring(1), depth));
      }
      for (final inner in li.children.where((c) => c.localName == 'ol')) {
        walk(inner, depth + 1);
      }
    }
  }

  walk(list, 0);
  return out;
}

/// The `navMap` of an EPUB 2 NCX file.
List<RawTocEntry> _ncxToc(String? source, String ncxPath) {
  if (source == null) return const [];
  final XmlDocument doc;
  try {
    doc = XmlDocument.parse(source);
  } on Object {
    return const [];
  }
  final out = <RawTocEntry>[];
  void walk(XmlElement parent, int depth) {
    for (final point in parent.childElements.where(
      (e) => e.localName == 'navPoint',
    )) {
      final label = point.childElements
          .where((e) => e.localName == 'navLabel')
          .firstOrNull
          ?.innerText
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
      final src = point.childElements
          .where((e) => e.localName == 'content')
          .firstOrNull
          ?.getAttribute('src');
      if (label != null && label.isNotEmpty && src != null) {
        out.add(RawTocEntry(label, _link(ncxPath, src)!.substring(1), depth));
      }
      walk(point, depth + 1);
    }
  }

  final navMap = doc.findAllElements('navMap', namespaceUri: '*').firstOrNull;
  if (navMap != null) walk(navMap, 0);
  return out;
}
