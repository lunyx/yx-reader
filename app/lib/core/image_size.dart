import 'dart:typed_data';

/// Width and height of a PNG, JPEG, GIF or WebP image, read from its header
/// (no decoding). Null if it isn't one of those or the header is cut short.
({int width, int height})? imageSize(Uint8List b) {
  if (b.length < 12) return null;
  final d = ByteData.sublistView(b);
  // PNG: signature, then the IHDR chunk with big-endian width and height.
  if (b[0] == 0x89 && b[1] == 0x50 && b[2] == 0x4E && b[3] == 0x47 && b.length >= 24) {
    return (width: d.getUint32(16), height: d.getUint32(20));
  }
  // GIF: "GIF8", little-endian width and height at 6.
  if (b[0] == 0x47 && b[1] == 0x49 && b[2] == 0x46 && b[3] == 0x38) {
    return (width: d.getUint16(6, Endian.little), height: d.getUint16(8, Endian.little));
  }
  // JPEG: walk the markers to the first start-of-frame.
  if (b[0] == 0xFF && b[1] == 0xD8) {
    var i = 2;
    while (i + 9 < b.length) {
      if (b[i] != 0xFF) {
        i++;
        continue;
      }
      final marker = b[i + 1];
      if (marker == 0xFF) {
        i++;
        continue;
      }
      if (marker == 0xD8 || (marker >= 0xD0 && marker <= 0xD7) || marker == 0x01) {
        i += 2;
        continue;
      }
      final length = d.getUint16(i + 2);
      final frame = marker >= 0xC0 && marker <= 0xCF && marker != 0xC4 && marker != 0xC8 && marker != 0xCC;
      if (frame) return (width: d.getUint16(i + 7), height: d.getUint16(i + 5));
      i += 2 + length;
    }
    return null;
  }
  // WebP: "RIFF....WEBP", then VP8 (lossy), VP8L (lossless) or VP8X (extended).
  if (b[0] == 0x52 && b[1] == 0x49 && b[2] == 0x46 && b[3] == 0x46 && b[8] == 0x57 && b[9] == 0x45 && b[10] == 0x42 && b[11] == 0x50 && b.length >= 30) {
    final kind = String.fromCharCodes(b.sublist(12, 16));
    if (kind == 'VP8 ') return (width: d.getUint16(26, Endian.little) & 0x3FFF, height: d.getUint16(28, Endian.little) & 0x3FFF);
    if (kind == 'VP8L') {
      final bits = d.getUint32(21, Endian.little);
      return (width: (bits & 0x3FFF) + 1, height: ((bits >> 14) & 0x3FFF) + 1);
    }
    if (kind == 'VP8X') {
      return (width: 1 + (b[24] | (b[25] << 8) | (b[26] << 16)), height: 1 + (b[27] | (b[28] << 8) | (b[29] << 16)));
    }
  }
  return null;
}
