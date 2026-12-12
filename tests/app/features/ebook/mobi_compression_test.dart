import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:unpaged/features/ebook/domain/mobi/mobi_compression.dart';

import '../../helpers/mobi_builder.dart';

Uint8List bytes(List<int> b) => Uint8List.fromList(b);

/// A HUFF record whose codes are all 8 bits long: byte `c` stands for
/// dictionary entry `255 - c`.
Uint8List flatHuff() {
  final out = Bytes()
    ..ascii('HUFF')
    ..u32(24)
    ..u32(24)
    ..u32(24 + 256 * 4)
    ..u32(0)
    ..u32(0);
  for (var i = 0; i < 256; i++) {
    out.u32((255 << 8) | 0x80 | 8);
  }
  for (var i = 0; i < 64; i++) {
    out.u32(0);
  }
  return out.take();
}

/// A CDIC record with 256 phrases; [phrases] maps a code byte to its
/// phrase and whether it is still compressed.
Uint8List cdic(Map<int, (List<int>, bool)> phrases) {
  final entries = Bytes();
  final offsets = <int>[];
  for (var r = 0; r < 256; r++) {
    offsets.add(256 * 2 + entries.length);
    final (data, compressed) = phrases[255 - r] ?? (const <int>[], false);
    entries
      ..u16(data.length | (compressed ? 0 : 0x8000))
      ..add(data);
  }
  final out = Bytes()
    ..ascii('CDIC')
    ..u32(16)
    ..u32(256)
    ..u32(8);
  offsets.forEach(out.u16);
  out.add(entries.take());
  return out.take();
}

void main() {
  group('PalmDOC', () {
    test('literals, escaped bytes, spaces and back references', () {
      expect(
        latin1.decode(
          palmDocDecompress(
            bytes([
              0x61, 0x62, 0x63, // abc
              0x80, 0x18, // distance 3, length 3: abc
              0xE4, // " d"
              0x02, 0xE9, 0x41, // two literal bytes
            ]),
          ),
        ),
        'abcabc déA',
      );
    });

    test('overlapping back references repeat', () {
      // "a", then distance 1 length 5.
      expect(
        latin1.decode(palmDocDecompress(bytes([0x61, 0x80, 0x0A]))),
        'aaaaaa',
      );
    });
  });

  group('trailing entries', () {
    test('sizes of the entries flagged in the header are found', () {
      final record = bytes([
        ...'text'.codeUnits,
        0x41, 0x01, // multibyte overlap: one byte plus its count
        0xAA, 0xBB, ...backwardInt(3), // one entry of 3 bytes
      ]);
      expect(trailingSize(record, 0x3), 5);
      expect(trailingSize(record, 0x0), 0);
    });
  });

  group('HUFF/CDIC', () {
    test('codes stand for phrases, which may be compressed themselves', () {
      final reader = HuffCdicReader(flatHuff(), [
        cdic({
          0x10: ('Hello'.codeUnits, false),
          0x11: (' world'.codeUnits, false),
          // A compressed phrase: codes 0x10 and 0x11 again.
          0x12: ([0x10, 0x11], true),
        }),
      ]);
      expect(
        latin1.decode(reader.decompress(bytes([0x10, 0x11, 0x12]))),
        'Hello worldHello world',
      );
    });
  });
}
