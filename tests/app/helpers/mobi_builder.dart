import 'dart:convert';
import 'dart:typed_data';

/// Builds MOBI files (PalmDB containers) for tests, following the layout
/// calibre and kindlegen write.

const nullIndex = 0xFFFFFFFF;

class Bytes {
  final _b = BytesBuilder();

  int get length => _b.length;
  void u8(int v) => _b.addByte(v & 0xFF);
  void u16(int v) => _b.add([(v >> 8) & 0xFF, v & 0xFF]);
  void u32(int v) =>
      _b.add([(v >> 24) & 0xFF, (v >> 16) & 0xFF, (v >> 8) & 0xFF, v & 0xFF]);
  void add(List<int> bytes) => _b.add(bytes);
  void ascii(String s) => _b.add(latin1.encode(s));
  void padTo(int multiple) {
    while (_b.length % multiple != 0) {
      _b.addByte(0);
    }
  }

  Uint8List take() => _b.takeBytes();
}

/// Overwrites a big-endian u32 at [offset].
void putU32(Uint8List data, int offset, int v) {
  data[offset] = (v >> 24) & 0xFF;
  data[offset + 1] = (v >> 16) & 0xFF;
  data[offset + 2] = (v >> 8) & 0xFF;
  data[offset + 3] = v & 0xFF;
}

/// A PalmDB file with [records].
Uint8List palmDb(List<Uint8List> records, {String name = 'Test_Book'}) {
  final out = Bytes();
  final nameBytes = latin1.encode(name);
  out
    ..add([
      ...nameBytes.take(31),
      for (var i = nameBytes.length; i < 32; i++) 0,
    ])
    ..u16(0)
    ..u16(0)
    ..u32(0)
    ..u32(0)
    ..u32(0)
    ..u32(0)
    ..u32(0)
    ..u32(0)
    ..ascii('BOOKMOBI')
    ..u32(0)
    ..u32(0)
    ..u16(records.length);
  var offset = 78 + records.length * 8 + 2;
  for (final (i, record) in records.indexed) {
    out
      ..u32(offset)
      ..u32(i * 2);
    offset += record.length;
  }
  out.u16(0);
  records.forEach(out.add);
  return out.take();
}

/// PalmDOC "compression" that only uses literals (escaping bytes the
/// decompressor would read as commands).
Uint8List palmDocLiterals(List<int> data) {
  final out = Bytes();
  for (final b in data) {
    if (b == 0 || (b >= 0x09 && b < 0x80)) {
      out.u8(b);
    } else {
      out
        ..u8(1)
        ..u8(b);
    }
  }
  return out.take();
}

/// The forward variable-width integer of MOBI indexes: 7 bits per byte,
/// high bit set on the last byte.
List<int> forwardInt(int value) {
  final groups = <int>[value & 0x7F];
  var v = value >> 7;
  while (v > 0) {
    groups.insert(0, v & 0x7F);
    v >>= 7;
  }
  groups[groups.length - 1] |= 0x80;
  return groups;
}

/// The backward variable-width integer of trailing entries: high bit set
/// on the first byte.
List<int> backwardInt(int value) {
  final groups = <int>[value & 0x7F];
  var v = value >> 7;
  while (v > 0) {
    groups.insert(0, v & 0x7F);
    v >>= 7;
  }
  groups[0] |= 0x80;
  return groups;
}

/// A tag of an index: number, values per entry, control byte bit.
typedef Tag = (int tag, int values, int mask);

/// The records of a MOBI index: header (with TAGX), one record of
/// entries, and the CNCX record if [cncx] has strings. Every entry gives
/// values for some of [tags]; each tag uses one control-byte bit.
List<Uint8List> indexRecords(
  List<Tag> tags,
  List<(String name, Map<int, List<int>> values)> entries, {
  List<String> cncx = const [],
}) {
  const headerLength = 0xC0;
  final header = Bytes()
    ..ascii('INDX')
    ..u32(headerLength);
  // nul1, type, gen, start, count, code, lng, total, ordt, ligt, nligt,
  // ncncx
  [
    ...[0, 0, 0, 0, 1, 65001, 0, entries.length, 0, 0, 0],
    if (cncx.isEmpty) 0 else 1,
  ].forEach(header.u32);
  while (header.length < headerLength) {
    header.u8(0);
  }
  header
    ..ascii('TAGX')
    ..u32(12 + (tags.length + 1) * 4)
    ..u32(1);
  for (final (tag, values, mask) in tags) {
    header.add([tag, values, mask, 0]);
  }
  header.add([0, 0, 0, 1]);

  final record = Bytes()
    ..ascii('INDX')
    ..u32(headerLength);
  final body = Bytes();
  final offsets = <int>[];
  for (final (name, values) in entries) {
    offsets.add(headerLength + body.length);
    final nameBytes = utf8.encode(name);
    body
      ..u8(nameBytes.length)
      ..add(nameBytes);
    // The control byte holds how many value groups each tag has.
    var control = 0;
    for (final (tag, per, mask) in tags) {
      final count = (values[tag]?.length ?? 0) ~/ per;
      var shift = 0;
      while ((mask >> shift) & 1 == 0) {
        shift++;
      }
      control |= count << shift;
    }
    body.u8(control);
    for (final (tag, _, _) in tags) {
      for (final v in values[tag] ?? const <int>[]) {
        body.add(forwardInt(v));
      }
    }
  }
  final idxt = headerLength + body.length;
  // nul1, type, gen, start, count
  [0, 0, 0, idxt, entries.length].forEach(record.u32);
  while (record.length < headerLength) {
    record.u8(0);
  }
  record
    ..add(body.take())
    ..ascii('IDXT');
  offsets.forEach(record.u16);
  record.padTo(4);

  final records = [header.take(), record.take()];
  if (cncx.isNotEmpty) {
    final c = Bytes();
    for (final s in cncx) {
      final bytes = utf8.encode(s);
      c
        ..add(forwardInt(bytes.length))
        ..add(bytes);
    }
    records.add(c.take());
  }
  return records;
}

/// Offsets of [strings] in the CNCX record built by [indexRecords].
List<int> cncxOffsets(List<String> strings) {
  final out = <int>[];
  var pos = 0;
  for (final s in strings) {
    out.add(pos);
    final length = utf8.encode(s).length;
    pos += forwardInt(length).length + length;
  }
  return out;
}

/// Record 0 of a MOBI file: PalmDOC header, MOBI header, EXTH.
Uint8List record0({
  required int textLength,
  required int textRecords,
  int compression = 1,
  int encryption = 0,
  int encoding = 65001,
  int version = 6,
  int firstImage = nullIndex,
  int huffRecord = 0,
  int huffCount = 0,
  int extraFlags = 0,
  int ncx = nullIndex,
  int fdst = nullIndex,
  int fragments = nullIndex,
  int skeletons = nullIndex,
  String fullName = 'Full Name',
  Map<int, List<Object>> exth = const {},
}) {
  const headerLength = 264;
  final data = Uint8List(16 + headerLength);
  final bd = ByteData.sublistView(data)
    ..setUint16(0, compression)
    ..setUint32(4, textLength)
    ..setUint16(8, textRecords)
    ..setUint16(10, 4096)
    ..setUint16(12, encryption);
  data.setAll(16, latin1.encode('MOBI'));
  bd
    ..setUint32(20, headerLength)
    ..setUint32(24, 2)
    ..setUint32(28, encoding)
    ..setUint32(36, version);
  for (var o = 40; o < 80; o += 4) {
    bd.setUint32(o, nullIndex);
  }
  bd
    ..setUint32(80, nullIndex)
    ..setUint32(108, firstImage)
    ..setUint32(112, huffRecord)
    ..setUint32(116, huffCount)
    ..setUint32(128, exth.isEmpty ? 0 : 0x40)
    ..setUint32(192, version >= 8 ? fdst : 0)
    ..setUint32(240, extraFlags)
    ..setUint32(244, ncx)
    ..setUint32(248, fragments)
    ..setUint32(252, skeletons)
    ..setUint32(256, nullIndex)
    ..setUint32(260, nullIndex);

  final out = Bytes()..add(data);
  if (exth.isNotEmpty) {
    final entries = Bytes();
    var count = 0;
    exth.forEach((type, values) {
      for (final value in values) {
        final bytes = value is int
            ? [
                (value >> 24) & 0xFF,
                (value >> 16) & 0xFF,
                (value >> 8) & 0xFF,
                value & 0xFF,
              ]
            : utf8.encode(value as String);
        entries
          ..u32(type)
          ..u32(bytes.length + 8)
          ..add(bytes);
        count++;
      }
    });
    final body = entries.take();
    out
      ..ascii('EXTH')
      ..u32(body.length + 12)
      ..u32(count)
      ..add(body)
      ..padTo(4);
  }
  final nameOffset = out.length;
  final name = utf8.encode(fullName);
  out
    ..add(name)
    ..add([0, 0])
    ..padTo(4);
  final result = out.take();
  putU32(result, 84, nameOffset);
  putU32(result, 88, name.length);
  return result;
}

/// Splits [text] into records of 4096 bytes, compressed with PalmDOC
/// literals if [compression] is 2, each followed by [trailer].
List<Uint8List> textRecords(
  List<int> text, {
  int compression = 1,
  List<int> trailer = const [],
}) => [
  for (var i = 0; i < text.length; i += 4096)
    Uint8List.fromList([
      ...switch (text.sublist(
        i,
        i + 4096 > text.length ? text.length : i + 4096,
      )) {
        final chunk when compression == 2 => palmDocLiterals(chunk),
        final chunk => chunk,
      },
      ...trailer,
    ]),
];

/// A MOBI 6 book whose text is [html].
Uint8List mobi6(
  String html, {
  String name = 'Test_Book',
  int compression = 1,
  int encoding = 65001,
  int encryption = 0,
  Map<int, List<Object>> exth = const {},
  List<Uint8List> images = const [],
  List<Tag>? ncxTags,
  List<(String, Map<int, List<int>>)> ncxEntries = const [],
  List<String> ncxLabels = const [],
  int extraFlags = 0,
  List<int> trailer = const [],
}) {
  final text = encoding == 1252 ? latin1.encode(html) : utf8.encode(html);
  final texts = textRecords(text, compression: compression, trailer: trailer);
  final firstImage = images.isEmpty ? nullIndex : 1 + texts.length;
  final ncx = ncxEntries.isEmpty
      ? const <Uint8List>[]
      : indexRecords(ncxTags!, ncxEntries, cncx: ncxLabels);
  final ncxIndex = ncx.isEmpty ? nullIndex : 1 + texts.length + images.length;
  return palmDb(name: name, [
    record0(
      textLength: text.length,
      textRecords: texts.length,
      compression: compression,
      encoding: encoding,
      encryption: encryption,
      firstImage: firstImage,
      exth: exth,
      ncx: ncxIndex,
      extraFlags: extraFlags,
    ),
    ...texts,
    ...images,
    ...ncx,
  ]);
}

/// Tags of a MOBI NCX index: offset, length, label, depth, position fid.
const ncxTags = <Tag>[
  (1, 1, 0x01),
  (2, 1, 0x02),
  (3, 1, 0x04),
  (4, 1, 0x08),
  (6, 2, 0x10),
];

/// Tags of the KF8 skeleton index: fragment count, [start, length].
const skeletonTags = <Tag>[(1, 1, 0x03), (6, 2, 0x0C)];

/// Tags of the KF8 fragment index: selector, file, sequence, [start,
/// length].
const fragmentTags = <Tag>[
  (2, 1, 0x01),
  (3, 1, 0x02),
  (4, 1, 0x04),
  (6, 2, 0x08),
];

/// A KF8 file (AZW3): each file is a skeleton with one fragment inserted
/// at the skeleton's `@@` mark. [css] goes into a second flow.
Uint8List kf8(
  List<(String skeleton, String fragment)> files, {
  String css = '',
  List<Uint8List> images = const [],
  List<(String, Map<int, List<int>>)> ncxEntries = const [],
  List<String> ncxLabels = const [],
  Map<int, List<Object>> exth = const {},
}) {
  final text = BytesBuilder();
  final skeletons = <(String, Map<int, List<int>>)>[];
  final fragments = <(String, Map<int, List<int>>)>[];
  final selectors = <String>[];
  for (final (i, (skeleton, fragment)) in files.indexed) {
    final mark = utf8
        .encode(skeleton.substring(0, skeleton.indexOf('@@')))
        .length;
    final skel = utf8.encode(skeleton.replaceFirst('@@', ''));
    final frag = utf8.encode(fragment);
    final skelPos = text.length;
    text
      ..add(skel)
      ..add(frag);
    skeletons.add((
      'SKEL${i.toString().padLeft(7, '0')}',
      {
        // kindlegen repeats both values.
        1: [1, 1],
        6: [skelPos, skel.length, skelPos, skel.length],
      },
    ));
    selectors.add("P-//*[@aid='$i']");
    fragments.add((
      (skelPos + mark).toString().padLeft(10, '0'),
      {
        2: [cncxOffsets(selectors).last],
        3: [i],
        4: [i],
        6: [0, frag.length],
      },
    ));
  }
  final flow0 = text.length;
  text.add(utf8.encode(css));
  final raw = text.takeBytes();
  final texts = textRecords(raw);

  final fdst =
      (Bytes()
            ..ascii('FDST')
            ..u32(12)
            ..u32(css.isEmpty ? 1 : 2)
            ..u32(0)
            ..u32(flow0)
            ..add(
              css.isEmpty
                  ? const <int>[]
                  : [
                      ...(Bytes()
                            ..u32(flow0)
                            ..u32(raw.length))
                          .take(),
                    ],
            ))
          .take();
  var next = 1 + texts.length;
  final firstImage = images.isEmpty ? nullIndex : next;
  next += images.length;
  final fdstIndex = next++;
  final skel = indexRecords(skeletonTags, skeletons);
  final skelIndex = next;
  next += skel.length;
  final frag = indexRecords(fragmentTags, fragments, cncx: selectors);
  final fragIndex = next;
  next += frag.length;
  final ncx = ncxEntries.isEmpty
      ? const <Uint8List>[]
      : indexRecords(ncxTags, ncxEntries, cncx: ncxLabels);
  final ncxIndex = ncx.isEmpty ? nullIndex : next;
  return palmDb([
    record0(
      textLength: raw.length,
      textRecords: texts.length,
      version: 8,
      firstImage: firstImage,
      fdst: fdstIndex,
      skeletons: skelIndex,
      fragments: fragIndex,
      ncx: ncxIndex,
      exth: exth,
    ),
    ...texts,
    ...images,
    fdst,
    ...skel,
    ...frag,
    ...ncx,
  ]);
}
