import 'dart:convert';
import 'dart:typed_data';

import 'package:charset/charset.dart' as cs;
import 'package:enough_convert/big5.dart' as big5;

import 'euc_kr.dart';

/// Decodes bytes using a WHATWG / IANA encoding label (`gbk`, `big5`,
/// `shift_jis`, `euc-kr`, `windows-1252`, …). Invalid sequences become U+FFFD
/// where the codec allows it. Throws [UnsupportedError] for unknown labels.
String decodeText(Uint8List bytes, String label) {
  final name = label.trim().toLowerCase();
  if (const {'euc-kr', 'ks_c_5601-1987', 'ks_c_5601-1989', 'korean', 'csksc56011987', 'windows-949', 'cseuckr', 'ksc5601'}.contains(name)) {
    return decodeEucKr(bytes);
  }
  final Encoding? codec = switch (name) {
    'utf-8' || 'utf8' || 'unicode-1-1-utf-8' => const Utf8Codec(allowMalformed: true),
    // GB18030 is a superset of GBK; GBK covers nearly all web-novel text.
    'gb18030' || 'x-gbk' || 'gb_2312-80' || 'chinese' || 'csgb2312' => cs.gbk,
    'big5' || 'big5-hkscs' || 'cn-big5' || 'csbig5' || 'x-x-big5' => const big5.Big5Codec(allowInvalid: true),
    'sjis' || 'ms_kanji' || 'windows-31j' || 'x-sjis' || 'csshiftjis' => cs.shiftJis,
    'latin1' || 'iso-8859-1' || 'us-ascii' || 'ascii' => latin1,
    _ => cs.Charset.getByName(name),
  };
  if (codec == null) throw UnsupportedError('Unsupported text encoding "$label"');
  return codec.decode(bytes);
}
