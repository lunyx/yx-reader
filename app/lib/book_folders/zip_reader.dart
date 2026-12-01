import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// A file that can be read in pieces: a zip's index is at its end, so reading
/// one entry needs only the end of the file and that entry's bytes.
abstract class RangeSource {
  int get length;

  /// [count] bytes from [start]; fewer at the end of the file.
  Future<Uint8List> read(int start, int count);
}

/// A [RangeSource] over bytes in memory (tests, small files).
class MemoryRangeSource implements RangeSource {
  MemoryRangeSource(this.bytes);
  final Uint8List bytes;
  @override
  int get length => bytes.length;
  @override
  Future<Uint8List> read(int start, int count) async => Uint8List.sublistView(bytes, start, (start + count).clamp(0, bytes.length));
}

class ZipFormatError implements Exception {
  const ZipFormatError(this.message);
  final String message;
  @override
  String toString() => 'Not a readable zip file: $message';
}

class ZipEntry {
  const ZipEntry({required this.name, required this.method, required this.compressedSize, required this.size, required this.localOffset});
  final String name;

  /// 0 stored, 8 deflate.
  final int method;
  final int compressedSize;
  final int size;
  final int localOffset;
}

/// Reads entries of a zip file (an EPUB is one) through a [RangeSource],
/// without loading the whole file. Stored and deflated entries; no ZIP64
/// (files over 4 GB) and no encryption.
class ZipReader {
  ZipReader._(this._source, this._entries);
  final RangeSource _source;
  final Map<String, ZipEntry> _entries;

  static const _eocdSignature = 0x06054b50;
  static const _centralSignature = 0x02014b50;
  static const _localSignature = 0x04034b50;

  static Future<ZipReader> open(RangeSource source) async {
    final length = source.length;
    if (length < 22) throw const ZipFormatError('too small');
    // The end-of-central-directory record is in the last 22 bytes plus a comment of up to 64 KiB.
    final tailSize = length < 22 + 65535 ? length : 22 + 65535;
    final tail = await source.read(length - tailSize, tailSize);
    final t = ByteData.sublistView(tail);
    var eocd = -1;
    for (var i = tail.length - 22; i >= 0; i--) {
      if (t.getUint32(i, Endian.little) == _eocdSignature) {
        eocd = i;
        break;
      }
    }
    if (eocd < 0) throw const ZipFormatError('no central directory');
    final count = t.getUint16(eocd + 10, Endian.little);
    final cdSize = t.getUint32(eocd + 12, Endian.little);
    final cdOffset = t.getUint32(eocd + 16, Endian.little);
    if (count == 0xFFFF || cdSize == 0xFFFFFFFF || cdOffset == 0xFFFFFFFF) throw const ZipFormatError('ZIP64 is not supported');
    if (cdOffset + cdSize > length) throw const ZipFormatError('central directory is out of range');
    final cd = await source.read(cdOffset, cdSize);
    final d = ByteData.sublistView(cd);
    final entries = <String, ZipEntry>{};
    var p = 0;
    for (var i = 0; i < count; i++) {
      if (p + 46 > cd.length || d.getUint32(p, Endian.little) != _centralSignature) throw const ZipFormatError('damaged central directory');
      final flags = d.getUint16(p + 8, Endian.little);
      final nameLength = d.getUint16(p + 28, Endian.little);
      final extraLength = d.getUint16(p + 30, Endian.little);
      final commentLength = d.getUint16(p + 32, Endian.little);
      if (p + 46 + nameLength + extraLength + commentLength > cd.length) throw const ZipFormatError('damaged central directory');
      final nameBytes = cd.sublist(p + 46, p + 46 + nameLength);
      final name = (flags & 0x800) != 0 ? utf8.decode(nameBytes, allowMalformed: true) : _legacyName(nameBytes);
      if ((flags & 1) != 0) throw const ZipFormatError('encrypted entries are not supported');
      entries[name] = ZipEntry(
        name: name,
        method: d.getUint16(p + 10, Endian.little),
        compressedSize: d.getUint32(p + 20, Endian.little),
        size: d.getUint32(p + 24, Endian.little),
        localOffset: d.getUint32(p + 42, Endian.little),
      );
      p += 46 + nameLength + extraLength + commentLength;
    }
    return ZipReader._(source, entries);
  }

  /// Names without the UTF-8 flag are usually ASCII; fall back to Latin-1 for the rest.
  static String _legacyName(List<int> bytes) {
    try {
      return utf8.decode(bytes);
    } on FormatException {
      return latin1.decode(bytes);
    }
  }

  Iterable<String> get names => _entries.keys;
  bool has(String name) => _entries.containsKey(name);
  ZipEntry? entry(String name) => _entries[name];

  /// The first [maxBytes] of an entry's contents (all of it if it is smaller),
  /// without reading the rest: enough to see how big an image is.
  Future<Uint8List> readPrefix(String name, int maxBytes) async {
    final e = _entries[name];
    if (e == null) throw ZipFormatError('no entry "$name"');
    if (e.size <= maxBytes) return read(name);
    final start = await _dataStart(e);
    if (e.method == 0) return _source.read(start, maxBytes);
    if (e.method != 8) throw ZipFormatError('entry "$name" uses compression method ${e.method}');
    // Deflate can be cut anywhere: feed it the start of the compressed bytes and take what comes out.
    final out = BytesBuilder(copy: false);
    final input = ZLibDecoder(raw: true).startChunkedConversion(_Collect(out));
    input.add(await _source.read(start, e.compressedSize < maxBytes ? e.compressedSize : maxBytes));
    try {
      input.close();
    } on Object {
      // Cut short on purpose.
    }
    final all = out.takeBytes();
    return all.length <= maxBytes ? all : Uint8List.sublistView(all, 0, maxBytes);
  }

  Future<int> _dataStart(ZipEntry e) async {
    final header = await _source.read(e.localOffset, 30);
    final h = ByteData.sublistView(header);
    if (header.length < 30 || h.getUint32(0, Endian.little) != _localSignature) throw ZipFormatError('damaged entry "${e.name}"');
    return e.localOffset + 30 + h.getUint16(26, Endian.little) + h.getUint16(28, Endian.little);
  }

  /// The entry's contents. Throws [ZipFormatError] if it isn't there.
  Future<Uint8List> read(String name) async {
    final e = _entries[name];
    if (e == null) throw ZipFormatError('no entry "$name"');
    final start = await _dataStart(e);
    final data = await _source.read(start, e.compressedSize);
    if (data.length != e.compressedSize) throw ZipFormatError('entry "$name" is cut short');
    switch (e.method) {
      case 0:
        return data;
      case 8:
        return Uint8List.fromList(ZLibDecoder(raw: true).convert(data));
      default:
        throw ZipFormatError('entry "$name" uses compression method ${e.method}');
    }
  }
}

class _Collect implements Sink<List<int>> {
  _Collect(this.out);
  final BytesBuilder out;
  @override
  void add(List<int> data) => out.add(data);
  @override
  void close() {}
}
