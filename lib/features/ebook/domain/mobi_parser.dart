import 'dart:convert';
import 'dart:typed_data';

import 'package:unpaged/features/ebook/domain/css_styles.dart';
import 'package:unpaged/features/ebook/domain/ebook_document.dart';
import 'package:unpaged/features/ebook/domain/epub_parser.dart' show parseXhtml;
import 'package:unpaged/features/ebook/domain/html_blocks.dart';
import 'package:unpaged/features/ebook/domain/mobi/mobi_compression.dart';
import 'package:unpaged/features/ebook/domain/mobi/mobi_index.dart';
import 'package:unpaged/features/ebook/domain/toc.dart';

/// Reads a Mobipocket/Kindle book without copy protection: classic MOBI 6
/// (PalmDOC or HUFF/CDIC compressed) and KF8 (AZW3), also both in one
/// file, in which case the MOBI 6 part is read.
///
/// Throws [EbookFormatException] for other files and for copy-protected
/// (DRM) books.
EbookDocument parseMobi(Uint8List bytes) {
  final palm = _PalmDb.read(bytes);
  final header = _MobiHeader(palm.records.first);
  if (header.encryption != 0) {
    throw const EbookFormatException('encrypted book', drm: true);
  }
  final title = header.exthText(503) ?? header.fullName ?? palm.name;
  final author = header.exthTexts(100);

  try {
    final boundary = header.exthInt(121);
    if (header.version >= 8) {
      return _Kf8Reader(palm.records, 0, header).read(title, author);
    }
    if (header.textRecords == 0 && boundary != null) {
      final kf8 = _MobiHeader(palm.records[boundary]);
      return _Kf8Reader(palm.records, boundary, kf8).read(title, author);
    }
    return _Mobi6Reader(palm.records, header).read(title, author);
  } on EbookFormatException {
    rethrow;
  } on Object catch (e) {
    throw EbookFormatException('broken MOBI: $e');
  }
}

const _nullIndex = 0xFFFFFFFF;

class _PalmDb {
  factory read(Uint8List bytes) {
    if (bytes.length < 86 ||
        latin1.decode(bytes.sublist(60, 68)) != 'BOOKMOBI') {
      throw const EbookFormatException('not a MOBI file');
    }
    final view = ByteData.sublistView(bytes);
    final count = view.getUint16(76);
    if (count == 0 || 78 + count * 8 > bytes.length) {
      throw const EbookFormatException('broken MOBI record list');
    }
    final offsets = [
      for (var i = 0; i < count; i++) view.getUint32(78 + i * 8),
      bytes.length,
    ];
    final records = <Uint8List>[];
    for (var i = 0; i < count; i++) {
      final start = offsets[i];
      final end = offsets[i + 1];
      if (start > end || end > bytes.length) {
        throw const EbookFormatException('broken MOBI record list');
      }
      records.add(Uint8List.sublistView(bytes, start, end));
    }
    final nameEnd = bytes.sublist(0, 32).indexOf(0);
    final name = latin1
        .decode(bytes.sublist(0, nameEnd < 0 ? 32 : nameEnd))
        .replaceAll('_', ' ')
        .trim();
    return _PalmDb._(records, name.isEmpty ? null : name);
  }

  new _(this.records, this.name);

  final List<Uint8List> records;
  final String? name;
}

/// PalmDOC header, MOBI header and EXTH of a record 0 (of MOBI 6 or KF8).
class _MobiHeader {
  new(this.data) : _view = ByteData.sublistView(data) {
    if (data.length < 16) throw const EbookFormatException('no MOBI header');
    if (!_magic(data, 16, 'MOBI')) {
      throw const EbookFormatException('no MOBI header');
    }
    final length = _u32(20) ?? 0;
    if (_u32(128) case final flags? when flags & 0x40 != 0) {
      final at = 16 + length;
      if (_magic(data, at, 'EXTH')) {
        final count = _u32(at + 8) ?? 0;
        var pos = at + 12;
        for (var i = 0; i < count && pos + 8 <= data.length; i++) {
          final type = _view.getUint32(pos);
          final size = _view.getUint32(pos + 4);
          if (size < 8 || pos + size > data.length) break;
          (_exth[type] ??= []).add(data.sublist(pos + 8, pos + size));
          pos += size;
        }
      }
    }
    headerLength = length;
  }

  final Uint8List data;
  final ByteData _view;
  final _exth = <int, List<Uint8List>>{};
  late final int headerLength;

  int? _u32(int offset) =>
      offset + 4 <= data.length ? _view.getUint32(offset) : null;
  int _u16(int offset) =>
      offset + 2 <= data.length ? _view.getUint16(offset) : 0;

  int get compression => _u16(0);
  int get textLength => _u32(4) ?? 0;
  int get textRecords => _u16(8);
  int get encryption => _u16(12);
  int get encoding => _u32(28) ?? 1252;
  int get version => _u32(36) ?? 6;
  int get firstImage => _u32(108) ?? _nullIndex;
  int get huffRecord => _u32(112) ?? 0;
  int get huffCount => _u32(116) ?? 0;
  int get extraFlags => headerLength >= 0xE4 ? _u16(0xF2) : 0;
  int get ncx => headerLength >= 0xE8 ? _u32(0xF4) ?? _nullIndex : _nullIndex;
  int get fdst => version >= 8 ? _u32(0xC0) ?? _nullIndex : _nullIndex;
  int get fragments => version >= 8 ? _u32(0xF8) ?? _nullIndex : _nullIndex;
  int get skeletons => version >= 8 ? _u32(0xFC) ?? _nullIndex : _nullIndex;

  String? get fullName {
    final offset = _u32(84);
    final length = _u32(88);
    if (offset == null || length == null || length == 0) return null;
    if (offset + length > data.length) return null;
    final name = _decodeText(data.sublist(offset, offset + length), encoding);
    return name.trim().isEmpty ? null : name.trim();
  }

  String? exthText(int type) => switch (_exth[type]) {
    [final first, ...] => _decodeText(first, encoding).trim(),
    _ => null,
  };

  String? exthTexts(int type) {
    final values = [
      for (final v in _exth[type] ?? const <Uint8List>[])
        if (_decodeText(v, encoding).trim() case final s when s.isNotEmpty) s,
    ];
    return values.isEmpty ? null : values.join(', ');
  }

  int? exthInt(int type) => switch (_exth[type]) {
    [final v, ...] when v.length == 4 => ByteData.sublistView(v).getUint32(0),
    _ => null,
  };

  /// The decompressed text records of the book starting at [base].
  Uint8List text(List<Uint8List> records, int base) {
    final Uint8List Function(Uint8List) unpack;
    switch (compression) {
      case 1:
        unpack = (d) => d;
      case 2:
        unpack = palmDocDecompress;
      case 17480:
        final huff = base + huffRecord;
        if (huffCount < 2 || huff + huffCount > records.length) {
          throw const EbookFormatException('missing HUFF records');
        }
        final reader = HuffCdicReader(records[huff], [
          for (var i = 1; i < huffCount; i++) records[huff + i],
        ]);
        unpack = reader.decompress;
      default:
        throw EbookFormatException('unknown compression $compression');
    }
    final out = BytesBuilder(copy: false);
    for (var i = 1; i <= textRecords && base + i < records.length; i++) {
      final record = records[base + i];
      final size = trailingSize(record, extraFlags);
      out.add(unpack(Uint8List.sublistView(record, 0, record.length - size)));
    }
    final text = out.takeBytes();
    return text.length > textLength && textLength > 0
        ? Uint8List.sublistView(text, 0, textLength)
        : text;
  }
}

bool _magic(Uint8List data, int at, String magic) =>
    at >= 0 &&
    at + magic.length <= data.length &&
    String.fromCharCodes(data.sublist(at, at + magic.length)) == magic;

String _decodeText(List<int> bytes, int encoding) => encoding == 65001
    ? utf8.decode(bytes, allowMalformed: true)
    : _cp1252(bytes);

/// Windows-1252: Latin-1 plus typographic characters in 0x80–0x9F.
String _cp1252(List<int> bytes) => String.fromCharCodes([
  for (final b in bytes)
    if (b >= 0x80 && b < 0xA0) _cp1252High[b - 0x80] else b,
]);

const _cp1252High = [
  0x20AC, 0x81, 0x201A, 0x0192, 0x201E, 0x2026, 0x2020, 0x2021, //
  0x02C6, 0x2030, 0x0160, 0x2039, 0x0152, 0x8D, 0x017D, 0x8F,
  0x90, 0x2018, 0x2019, 0x201C, 0x201D, 0x2022, 0x2013, 0x2014,
  0x02DC, 0x2122, 0x0161, 0x203A, 0x0153, 0x9D, 0x017E, 0x0178,
];

/// Whether [data] is a picture Flutter can show.
bool _isPicture(Uint8List data) =>
    data.length > 4 &&
    ((data[0] == 0xFF && data[1] == 0xD8) ||
        (data[0] == 0x89 && data[1] == 0x50 && data[2] == 0x4E) ||
        _magic(data, 0, 'GIF8') ||
        _magic(data, 0, 'BM'));

/// Puts the cover named in EXTH 201 in front of [blocks], unless the text
/// shows it already.
void _addCover(
  List<EbookBlock> blocks,
  Map<String, int> anchors,
  Map<String, Uint8List> images,
  List<Uint8List> records,
  _MobiHeader header,
  int firstImage,
) {
  final offset = header.exthInt(201);
  if (offset == null || offset == _nullIndex || firstImage == _nullIndex) {
    return;
  }
  final key = 'img${offset + 1}';
  final record = firstImage + offset;
  if (images.containsKey(key) || record >= records.length) return;
  if (!_isPicture(records[record])) return;
  images[key] = records[record];
  blocks.insert(0, EbookBlock(EbookBlockKind.image, image: key));
  anchors.updateAll((_, index) => index + 1);
}

/// Inserts `<a id="…"></a>` markers into [html] at byte positions; a
/// position inside a tag moves to the start of that tag.
Uint8List _insertMarkers(Uint8List html, Map<int, String> markers) {
  final positions = markers.keys.toList()..sort();
  final out = BytesBuilder(copy: false);
  var done = 0;
  for (final wanted in positions) {
    var pos = wanted.clamp(0, html.length);
    final lt = html.lastIndexOf(0x3C, pos - 1);
    final gt = html.lastIndexOf(0x3E, pos - 1);
    if (lt > gt && lt >= done) pos = lt;
    if (pos < done) pos = done;
    out
      ..add(Uint8List.sublistView(html, done, pos))
      ..add(utf8.encode('<a id="${markers[wanted]}"></a>'));
    done = pos;
  }
  out.add(Uint8List.sublistView(html, done));
  return out.takeBytes();
}

/// The one HTML document of a MOBI 6 book.
class _Mobi6Reader {
  new(this.records, this.header);

  final List<Uint8List> records;
  final _MobiHeader header;

  static const _key = 'mobi';
  static final _filepos = RegExp(r'''filepos\s*=\s*["']?0*(\d+)''');

  EbookDocument read(String? title, String? author) {
    final raw = header.text(records, 0);
    final ascii = latin1.decode(raw);

    final ncx = _ncx();
    final targets = <int>{
      for (final m in _filepos.allMatches(ascii)) int.parse(m[1]!),
      for (final entry in ncx) ?entry[1],
    };
    final html = _insertMarkers(raw, {for (final t in targets) t: 'filepos$t'});

    final blocks = <EbookBlock>[];
    final anchors = <String, int>{};
    final images = <String, Uint8List>{};
    HtmlBlockConverter(
      blocks: blocks,
      anchors: anchors,
      resolveLink: (a) {
        final filepos = a.attributes['filepos'];
        if (filepos != null) {
          final n = int.tryParse(filepos.replaceAll(RegExp('[^0-9]'), ''));
          return n == null ? null : '#$_key#filepos$n';
        }
        final href = a.attributes['href']?.trim();
        if (href == null || href.isEmpty) return null;
        return href.startsWith('#') ? '#$_key$href' : href;
      },
      resolveImage: (img) {
        final index = int.tryParse(
          img.attributes['recindex'] ??
              img.attributes['hirecindex'] ??
              img.attributes['lorecindex'] ??
              '',
        );
        if (index == null || header.firstImage == _nullIndex) return null;
        final record = header.firstImage + index - 1;
        if (record <= 0 || record >= records.length) return null;
        final data = records[record];
        if (!_isPicture(data)) return null;
        final key = 'img$index';
        images[key] = data;
        return key;
      },
    ).addChapter(parseXhtml(_decodeText(html, header.encoding)), _key);
    _addCover(blocks, anchors, images, records, header, header.firstImage);

    final raw0 = [
      for (final entry in ncx)
        if (entry[1] case final offset?)
          RawTocEntry(_label(entry), '$_key#filepos$offset', entry[4] ?? 0),
    ];
    return EbookDocument(
      title: title,
      author: author,
      blocks: List.unmodifiable(blocks),
      anchors: Map.unmodifiable(anchors),
      toc: resolveToc(raw0, anchors, blocks),
      images: images,
    );
  }

  late final MobiIndex? _index = header.ncx == _nullIndex
      ? null
      : _tryIndex(records, header.ncx);

  List<MobiIndexEntry> _ncx() => _index?.entries ?? const [];

  String _label(MobiIndexEntry entry) =>
      (_index?.strings[entry[3]] ?? entry.name).trim();
}

MobiIndex? _tryIndex(List<Uint8List> records, int index) {
  try {
    return MobiIndex.read(records, index);
  } on Object {
    return null;
  }
}

/// A KF8 book: files put together from skeletons and fragments.
class _Kf8Reader {
  new(this.records, this.base, this.header);

  final List<Uint8List> records;

  /// Record 0 of the KF8 part; its indexes count from here.
  final int base;
  final _MobiHeader header;

  static final _posLink = RegExp(
    'kindle:pos:fid:([0-9A-Va-v]+):off:([0-9A-Va-v]+)',
  );
  static final _embed = RegExp('kindle:embed:([0-9A-Va-v]+)');

  int _abs(int index) => index == _nullIndex ? _nullIndex : base + index;

  EbookDocument read(String? title, String? author) {
    final raw = header.text(records, base);

    // Flows: the first is the markup, the others style sheets and SVG.
    var flows = <(int, int)>[(0, raw.length)];
    final fdst = _abs(header.fdst);
    if (fdst != _nullIndex && fdst < records.length) {
      final f = records[fdst];
      if (_magic(f, 0, 'FDST')) {
        final v = ByteData.sublistView(f);
        final start = v.getUint32(4);
        final count = v.getUint32(8);
        flows = [
          for (var i = 0; i < count; i++)
            (
              v.getUint32(start + i * 8).clamp(0, raw.length),
              v.getUint32(start + i * 8 + 4).clamp(0, raw.length),
            ),
        ];
      }
    }
    final text = Uint8List.sublistView(raw, flows.first.$1, flows.first.$2);
    var styles = CssStyles.none;
    for (final (start, end) in flows.skip(1)) {
      final flow = _decodeText(raw.sublist(start, end), header.encoding);
      if (!flow.trimLeft().startsWith('<') && flow.contains('{')) {
        styles = styles.add(flow);
      }
    }

    // Skeletons and the fragments inserted into them.
    final parts = <Uint8List>[];
    final starts = <int>[];
    final ends = <int>[];
    final fragments = <(int insert, int length)>[];
    final skeletons = _tryIndex(records, _abs(header.skeletons));
    final fragIndex = _tryIndex(records, _abs(header.fragments));
    if (skeletons == null || fragIndex == null) {
      parts.add(text);
      starts.add(0);
      ends.add(text.length);
    } else {
      for (final e in fragIndex.entries) {
        fragments.add((
          int.tryParse(e.name) ?? 0,
          e.tags[6]?.elementAtOrNull(1) ?? 0,
        ));
      }
      var next = 0;
      for (final skeleton in skeletons.entries) {
        final count = skeleton[1] ?? 0;
        final skelPos = skeleton.tags[6]?.elementAtOrNull(0) ?? 0;
        final skelLength = skeleton.tags[6]?.elementAtOrNull(1) ?? 0;
        var basePtr = (skelPos + skelLength).clamp(0, text.length);
        var part = text.sublist(skelPos.clamp(0, text.length), basePtr);
        for (var i = 0; i < count && next < fragments.length; i++, next++) {
          final (insert, length) = fragments[next];
          final at = (insert - skelPos).clamp(0, part.length);
          final end = (basePtr + length).clamp(basePtr, text.length);
          part = Uint8List.fromList([
            ...part.sublist(0, at),
            ...text.sublist(basePtr, end),
            ...part.sublist(at),
          ]);
          basePtr = end;
        }
        parts.add(part);
        starts.add(skelPos);
        ends.add(basePtr);
      }
    }

    // Link and table-of-contents targets become markers in their file.
    final ncx = _tryIndex(records, _abs(header.ncx));
    int? position(int fid, int offset) =>
        fid < fragments.length ? fragments[fid].$1 + offset : null;
    final wanted = <int>{};
    for (final part in parts) {
      for (final m in _posLink.allMatches(latin1.decode(part))) {
        if (position(_base32(m[1]!), _base32(m[2]!)) case final p?) {
          wanted.add(p);
        }
      }
    }
    int? ncxPosition(MobiIndexEntry e) => switch (e.tags[6]) {
      [final fid, final off, ...] => position(fid, off),
      _ => e[1],
    };
    for (final entry in ncx?.entries ?? const <MobiIndexEntry>[]) {
      if (ncxPosition(entry) case final p?) wanted.add(p);
    }
    int? partOf(int pos) {
      for (var i = 0; i < parts.length; i++) {
        if (pos >= starts[i] && pos < ends[i]) return i;
      }
      return null;
    }

    final markers = List.generate(parts.length, (_) => <int, String>{});
    for (final pos in wanted) {
      if (partOf(pos) case final i?) markers[i][pos - starts[i]] = 'pos$pos';
    }
    String? target(int pos) => switch (partOf(pos)) {
      final i? => 'part$i#pos$pos',
      null => null,
    };

    final blocks = <EbookBlock>[];
    final anchors = <String, int>{};
    final images = <String, Uint8List>{};
    var current = 0;
    final converter = HtmlBlockConverter(
      blocks: blocks,
      anchors: anchors,
      styles: styles,
      resolveLink: (a) {
        final href = a.attributes['href']?.trim();
        if (href == null || href.isEmpty) return null;
        final m = _posLink.firstMatch(href);
        if (m != null) {
          final p = position(_base32(m[1]!), _base32(m[2]!));
          return p == null
              ? null
              : switch (target(p)) {
                  final t? => '#$t',
                  null => null,
                };
        }
        if (href.startsWith('#')) return '#part$current$href';
        return href.startsWith('kindle:') ? null : href;
      },
      resolveImage: (img) {
        final m = _embed.firstMatch(imageSource(img) ?? '');
        if (m == null || header.firstImage == _nullIndex) return null;
        final index = _base32(m[1]!);
        final record = _abs(header.firstImage) + index - 1;
        if (record <= base || record >= records.length) return null;
        final data = records[record];
        if (!_isPicture(data)) return null;
        final key = 'img$index';
        images[key] = data;
        return key;
      },
    );
    for (var i = 0; i < parts.length; i++) {
      current = i;
      final html = _insertMarkers(parts[i], markers[i]);
      converter.addChapter(
        parseXhtml(_decodeText(html, header.encoding)),
        'part$i',
      );
    }
    _addCover(
      blocks,
      anchors,
      images,
      records,
      header,
      _abs(header.firstImage),
    );

    final raw0 = <RawTocEntry>[
      for (final entry in ncx?.entries ?? const <MobiIndexEntry>[])
        if (ncxPosition(entry) case final p?)
          if (target(p) case final t?)
            RawTocEntry(
              (ncx!.strings[entry[3]] ?? entry.name).trim(),
              t,
              entry[4] ?? 0,
            ),
    ];
    return EbookDocument(
      title: title,
      author: author,
      blocks: List.unmodifiable(blocks),
      anchors: Map.unmodifiable(anchors),
      toc: resolveToc(raw0, anchors, blocks),
      images: images,
    );
  }

  static int _base32(String s) => int.parse(s, radix: 32);
}
