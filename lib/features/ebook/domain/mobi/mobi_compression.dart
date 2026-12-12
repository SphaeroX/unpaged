import 'dart:typed_data';

/// Decompresses a PalmDOC (LZ77) text record.
Uint8List palmDocDecompress(Uint8List data) {
  final out = BytesBuilder(copy: false);
  final buffer = <int>[];
  var i = 0;
  while (i < data.length) {
    final c = data[i++];
    if (c >= 0x01 && c <= 0x08) {
      // The next c bytes are literals.
      for (var k = 0; k < c && i < data.length; k++) {
        buffer.add(data[i++]);
      }
    } else if (c < 0x80) {
      buffer.add(c);
    } else if (c >= 0xC0) {
      buffer
        ..add(0x20)
        ..add(c ^ 0x80);
    } else {
      if (i >= data.length) break;
      final pair = (c << 8) | data[i++];
      final distance = (pair >> 3) & 0x07FF;
      final length = (pair & 0x07) + 3;
      if (distance == 0 || distance > buffer.length) continue;
      final start = buffer.length - distance;
      for (var k = 0; k < length; k++) {
        buffer.add(buffer[start + k]);
      }
    }
  }
  out.add(buffer);
  return out.takeBytes();
}

/// Bytes at the end of a text record that are not text: the entries the
/// header's extra flags announce, and (flag bit 0) the overlap of a
/// multibyte character.
int trailingSize(Uint8List record, int flags) {
  var size = 0;
  var bits = flags >> 1;
  while (bits != 0) {
    if (bits & 1 != 0) size += _backwardInt(record, record.length - size);
    bits >>= 1;
  }
  if (flags & 1 != 0) {
    final at = record.length - size - 1;
    if (at >= 0) size += (record[at] & 0x3) + 1;
  }
  return size.clamp(0, record.length);
}

/// The variable-width integer that ends at [end] (read backwards).
int _backwardInt(Uint8List data, int end) {
  var result = 0;
  var shift = 0;
  var pos = end;
  while (pos > 0) {
    final v = data[--pos];
    result |= (v & 0x7F) << shift;
    shift += 7;
    if (v & 0x80 != 0 || shift >= 28) break;
  }
  return result;
}

/// Decompresses text records compressed with HUFF/CDIC (Huffman codes
/// for dictionary phrases), as Mobipocket did for larger books.
class HuffCdicReader {
  new(Uint8List huff, List<Uint8List> cdics) {
    if (huff.length < 24 ||
        String.fromCharCodes(huff.sublist(0, 4)) != 'HUFF') {
      throw const FormatException('no HUFF record');
    }
    final h = ByteData.sublistView(huff);
    final off1 = h.getUint32(8);
    final off2 = h.getUint32(12);
    for (var i = 0; i < 256; i++) {
      final v = h.getUint32(off1 + i * 4);
      final codeLength = v & 0x1F;
      _dict1Length.add(codeLength);
      _dict1Term.add(v & 0x80 != 0);
      _dict1Max.add((((v >> 8) + 1) << (32 - codeLength)) - 1);
    }
    _minCode.add(0);
    _maxCode.add(0);
    for (var codeLength = 1; codeLength <= 32; codeLength++) {
      final min = h.getUint32(off2 + (codeLength - 1) * 8);
      final max = h.getUint32(off2 + (codeLength - 1) * 8 + 4);
      _minCode.add(min << (32 - codeLength));
      _maxCode.add(((max + 1) << (32 - codeLength)) - 1);
    }
    for (final cdic in cdics) {
      if (cdic.length < 16 ||
          String.fromCharCodes(cdic.sublist(0, 4)) != 'CDIC') {
        throw const FormatException('no CDIC record');
      }
      final c = ByteData.sublistView(cdic);
      final phrases = c.getUint32(8);
      final bits = c.getUint32(12);
      final n = (1 << bits) < phrases - _phrases.length
          ? 1 << bits
          : phrases - _phrases.length;
      for (var i = 0; i < n; i++) {
        final offset = c.getUint16(16 + i * 2);
        final length = c.getUint16(16 + offset);
        final start = 18 + offset;
        final end = (start + (length & 0x7FFF)).clamp(start, cdic.length);
        _phrases.add(Uint8List.sublistView(cdic, start, end));
        _done.add(length & 0x8000 != 0);
      }
    }
  }

  final _dict1Length = <int>[];
  final _dict1Term = <bool>[];
  final _dict1Max = <int>[];
  final _minCode = <int>[];
  final _maxCode = <int>[];
  final _phrases = <Uint8List>[];
  final _done = <bool>[];

  Uint8List decompress(Uint8List data) {
    final out = BytesBuilder(copy: false);
    _unpack(data, out, 0);
    return out.takeBytes();
  }

  void _unpack(Uint8List data, BytesBuilder out, int depth) {
    if (depth > 32) throw const FormatException('HUFF phrases nest too deep');
    var bitsLeft = data.length * 8;
    final padded = Uint8List(data.length + 8)..setAll(0, data);
    final view = ByteData.sublistView(padded);
    var pos = 0;
    var x = _u64(view, pos);
    var n = 32;
    while (true) {
      if (n <= 0) {
        pos += 4;
        x = _u64(view, pos);
        n += 32;
      }
      final code = (x >> n) & 0xFFFFFFFF;
      final top = code >> 24;
      var codeLength = _dict1Length[top];
      var maxCode = _dict1Max[top];
      if (!_dict1Term[top]) {
        while (codeLength < 32 && code < _minCode[codeLength]) {
          codeLength++;
        }
        maxCode = _maxCode[codeLength];
      }
      if (codeLength == 0) throw const FormatException('broken HUFF table');
      n -= codeLength;
      bitsLeft -= codeLength;
      if (bitsLeft < 0) break;
      final r = (maxCode - code) >> (32 - codeLength);
      if (r < 0 || r >= _phrases.length) {
        throw const FormatException('HUFF code outside the dictionary');
      }
      if (!_done[r]) {
        final inner = BytesBuilder(copy: false);
        _unpack(_phrases[r], inner, depth + 1);
        _phrases[r] = inner.takeBytes();
        _done[r] = true;
      }
      out.add(_phrases[r]);
    }
  }

  /// 64 bits from [pos], as an unsigned value in two halves joined; Dart
  /// integers are 64-bit, so the top bit may make it negative, which the
  /// masking above tolerates.
  static int _u64(ByteData view, int pos) =>
      (view.getUint32(pos) << 32) | view.getUint32(pos + 4);
}
