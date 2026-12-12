import 'dart:convert';
import 'dart:typed_data';

/// One entry of a MOBI index: its name and the values of its tags.
class MobiIndexEntry {
  const new(this.name, this.tags);

  final String name;

  /// Tag number → values.
  final Map<int, List<int>> tags;

  /// The first value of [tag], if present.
  int? operator [](int tag) => tags[tag]?.firstOrNull;
}

/// A MOBI index (INDX records): table of contents, KF8 skeletons and
/// fragments.
class MobiIndex {
  const new(this.entries, this.strings);

  /// Reads the index whose header record is `records[first]`.
  factory read(List<Uint8List> records, int first) {
    if (first < 0 || first >= records.length) {
      throw const FormatException('index outside the file');
    }
    final header = records[first];
    _check(header, 'INDX');
    final h = ByteData.sublistView(header);
    final headerLength = h.getUint32(4);
    final recordCount = h.getUint32(24);
    final cncxCount = header.length >= 56 ? h.getUint32(52) : 0;

    var tagx = headerLength;
    if (!_hasMagic(header, tagx, 'TAGX')) {
      tagx = _find(header, 'TAGX');
      if (tagx < 0) throw const FormatException('index without TAGX');
    }
    final tagxLength = h.getUint32(tagx + 4);
    final controlBytes = h.getUint32(tagx + 8);
    final tags = <(int, int, int, int)>[
      for (var i = tagx + 12; i + 4 <= tagx + tagxLength; i += 4)
        (header[i], header[i + 1], header[i + 2], header[i + 3]),
    ];

    final strings = <int, String>{};
    for (var c = 0; c < cncxCount; c++) {
      final index = first + recordCount + 1 + c;
      if (index >= records.length) break;
      final raw = records[index];
      var pos = 0;
      while (pos < raw.length) {
        final (length, consumed) = _forwardInt(raw, pos);
        if (consumed == 0) break;
        final start = pos + consumed;
        final end = (start + length).clamp(start, raw.length);
        if (length > 0) {
          strings[c * 0x10000 + pos] = utf8.decode(
            raw.sublist(start, end),
            allowMalformed: true,
          );
        }
        pos = end;
      }
    }

    final entries = <MobiIndexEntry>[];
    for (
      var r = first + 1;
      r <= first + recordCount && r < records.length;
      r++
    ) {
      final data = records[r];
      _check(data, 'INDX');
      final d = ByteData.sublistView(data);
      final idxt = d.getUint32(20);
      final count = d.getUint32(24);
      final positions = [
        for (var j = 0; j < count; j++) d.getUint16(idxt + 4 + 2 * j),
        idxt,
      ];
      for (var j = 0; j < count; j++) {
        final start = positions[j];
        final end = positions[j + 1];
        if (start >= end || end > data.length) continue;
        final nameLength = data[start];
        final name = latin1.decode(
          data.sublist(start + 1, start + 1 + nameLength),
        );
        entries.add(
          MobiIndexEntry(
            name,
            _tagValues(
              Uint8List.sublistView(data, start + 1 + nameLength, end),
              controlBytes,
              tags,
            ),
          ),
        );
      }
    }
    return MobiIndex(entries, strings);
  }

  final List<MobiIndexEntry> entries;

  /// The CNCX strings by offset (labels of the table of contents).
  final Map<int, String> strings;

  static Map<int, List<int>> _tagValues(
    Uint8List data,
    int controlByteCount,
    List<(int, int, int, int)> tags,
  ) {
    var control = 0;
    var pos = controlByteCount;
    final pending = <(int tag, int? count, int? byteCount, int perEntry)>[];
    for (final (tag, perEntry, mask, endFlag) in tags) {
      if (endFlag == 1) {
        control++;
        continue;
      }
      if (control >= controlByteCount || control >= data.length) break;
      var value = data[control] & mask;
      if (value == 0) continue;
      if (value == mask) {
        if (_bitCount(mask) > 1) {
          final (bytes, consumed) = _forwardInt(data, pos);
          pos += consumed;
          pending.add((tag, null, bytes, perEntry));
        } else {
          pending.add((tag, 1, null, perEntry));
        }
      } else {
        var m = mask;
        while (m & 1 == 0) {
          m >>= 1;
          value >>= 1;
        }
        pending.add((tag, value, null, perEntry));
      }
    }
    final result = <int, List<int>>{};
    for (final (tag, count, byteCount, perEntry) in pending) {
      final values = <int>[];
      if (count != null) {
        for (var k = 0; k < count * perEntry && pos < data.length; k++) {
          final (v, consumed) = _forwardInt(data, pos);
          pos += consumed;
          values.add(v);
        }
      } else {
        var used = 0;
        while (used < byteCount! && pos < data.length) {
          final (v, consumed) = _forwardInt(data, pos);
          pos += consumed;
          used += consumed;
          values.add(v);
        }
      }
      result[tag] = values;
    }
    return result;
  }
}

/// Forward variable-width integer at [pos]: value and bytes used.
(int, int) _forwardInt(Uint8List data, int pos) {
  var value = 0;
  var consumed = 0;
  while (pos + consumed < data.length && consumed < 4) {
    final b = data[pos + consumed];
    consumed++;
    value = (value << 7) | (b & 0x7F);
    if (b & 0x80 != 0) break;
  }
  return (value, consumed);
}

int _bitCount(int v) {
  var n = 0;
  for (var x = v; x != 0; x >>= 1) {
    n += x & 1;
  }
  return n;
}

bool _hasMagic(Uint8List data, int at, String magic) =>
    at >= 0 &&
    at + magic.length <= data.length &&
    String.fromCharCodes(data.sublist(at, at + magic.length)) == magic;

int _find(Uint8List data, String magic) {
  for (var i = 0; i + magic.length <= data.length; i++) {
    if (_hasMagic(data, i, magic)) return i;
  }
  return -1;
}

void _check(Uint8List data, String magic) {
  if (!_hasMagic(data, 0, magic)) throw FormatException('no $magic record');
}
