import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:yx_reader/core/image_size.dart';

Uint8List bytes(List<int> b) => Uint8List.fromList([...b, ...List.filled(40, 0)]);

void main() {
  test('PNG, GIF, JPEG and WebP sizes come from the header', () {
    // 1x1 PNG header with width 300, height 400.
    final png = bytes([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0, 0, 0, 13, 0x49, 0x48, 0x44, 0x52, 0, 0, 1, 44, 0, 0, 1, 144]);
    expect(imageSize(png), (width: 300, height: 400));
    final gif = bytes([0x47, 0x49, 0x46, 0x38, 0x39, 0x61, 0x20, 0x01, 0x58, 0x02]); // 288 x 600
    expect(imageSize(gif), (width: 288, height: 600));
    // JPEG: SOI, an APP0 segment, then SOF0 with height 800, width 600.
    final jpeg = bytes([0xFF, 0xD8, 0xFF, 0xE0, 0, 4, 0, 0, 0xFF, 0xC0, 0, 17, 8, 0x03, 0x20, 0x02, 0x58, 3]);
    expect(imageSize(jpeg), (width: 600, height: 800));
    // WebP lossy: VP8 chunk, 14-bit width 640 and height 480.
    final webp = bytes([...ascii.encode('RIFF'), 0, 0, 0, 0, ...ascii.encode('WEBP'), ...ascii.encode('VP8 '), 0, 0, 0, 0, 0, 0, 0, 0x9D, 0x01, 0x2A, 0x80, 0x02, 0xE0, 0x01]);
    expect(imageSize(webp), (width: 640, height: 480));
    // WebP extended: 24-bit sizes minus one.
    final vp8x = bytes([...ascii.encode('RIFF'), 0, 0, 0, 0, ...ascii.encode('WEBP'), ...ascii.encode('VP8X'), 10, 0, 0, 0, 0, 0, 0, 0, 0x7F, 0x02, 0, 0xDF, 0x01, 0]);
    expect(imageSize(vp8x), (width: 640, height: 480));
  });

  test('anything else, or a cut-off header, has no size', () {
    expect(imageSize(Uint8List.fromList(List.filled(100, 7))), isNull);
    expect(imageSize(Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 1, 2, 3])), isNull);
    expect(imageSize(Uint8List(0)), isNull);
  });
}
