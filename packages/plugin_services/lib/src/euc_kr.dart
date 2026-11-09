import 'dart:typed_data';

import 'euc_kr_index.g.dart';

/// EUC-KR decoder per the WHATWG Encoding Standard. (The `charset` package's
/// EUC-KR decoder produces wrong characters, so it isn't used.)
String decodeEucKr(Uint8List bytes) {
  final out = StringBuffer();
  var lead = 0;
  for (final byte in bytes) {
    if (lead != 0) {
      final l = lead;
      lead = 0;
      if (byte >= 0x41 && byte <= 0xFE) {
        final pointer = (l - 0x81) * 190 + (byte - 0x41);
        final cp = pointer < eucKrIndex.length ? eucKrIndex.codeUnitAt(pointer) : 0xFFFD;
        out.writeCharCode(cp);
        continue;
      }
      out.writeCharCode(0xFFFD);
      if (byte < 0x80) out.writeCharCode(byte); // ASCII byte isn't consumed by a bad pair
      continue;
    }
    if (byte < 0x80) {
      out.writeCharCode(byte);
    } else if (byte >= 0x81 && byte <= 0xFE) {
      lead = byte;
    } else {
      out.writeCharCode(0xFFFD);
    }
  }
  if (lead != 0) out.writeCharCode(0xFFFD);
  return out.toString();
}
