import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yx_reader/local/zip_reader.dart';

/// Counts what was asked of the source, to show that only pieces are read.
class _Counting extends MemoryRangeSource {
  _Counting(super.bytes);
  var bytesRead = 0;
  @override
  Future<Uint8List> read(int start, int count) async {
    final r = await super.read(start, count);
    bytesRead += r.length;
    return r;
  }
}

Uint8List zip(Map<String, List<int>> files, {Set<String> stored = const {}}) {
  final a = Archive();
  files.forEach((name, bytes) {
    final f = ArchiveFile(name, bytes.length, bytes);
    if (stored.contains(name)) f.compression = CompressionType.none;
    a.add(f);
  });
  return Uint8List.fromList(ZipEncoder().encodeBytes(a));
}

void main() {
  test('reads deflated and stored entries, including UTF-8 names', () async {
    final big = List.generate(200000, (i) => i % 251);
    final bytes = zip({
      'mimetype': utf8.encode('application/epub+zip'),
      'OEBPS/ch1.xhtml': utf8.encode('<p>${'hello ' * 500}</p>'),
      'OEBPS/图/図1.png': big,
    }, stored: {'mimetype'});
    final z = await ZipReader.open(MemoryRangeSource(bytes));
    expect(z.names.toSet(), {'mimetype', 'OEBPS/ch1.xhtml', 'OEBPS/图/図1.png'});
    expect(utf8.decode(await z.read('mimetype')), 'application/epub+zip');
    expect(utf8.decode(await z.read('OEBPS/ch1.xhtml')), startsWith('<p>hello hello'));
    expect(await z.read('OEBPS/图/図1.png'), big);
    expect(z.entry('mimetype')!.method, 0);
    expect(z.entry('OEBPS/ch1.xhtml')!.method, 8);
    await expectLater(z.read('nope'), throwsA(isA<ZipFormatError>()));
  });

  test('reading one entry touches only the end of the file and that entry', () async {
    final random = Random(1);
    final filler = List.generate(3 * 1024 * 1024, (_) => random.nextInt(256)); // incompressible: the zip stays large
    final bytes = zip({'big.bin': filler, 'small.txt': utf8.encode('tiny')});
    final source = _Counting(bytes);
    final z = await ZipReader.open(source);
    expect(utf8.decode(await z.read('small.txt')), 'tiny');
    expect(bytes.length, greaterThan(3 * 1024 * 1024));
    expect(source.bytesRead, lessThan(bytes.length ~/ 10), reason: 'not the whole file');
  });

  test('a file that is not a zip, or is cut short, says so', () async {
    await expectLater(ZipReader.open(MemoryRangeSource(Uint8List.fromList(List.filled(100, 7)))), throwsA(isA<ZipFormatError>()));
    final bytes = zip({'a.txt': utf8.encode('x' * 1000)});
    await expectLater(ZipReader.open(MemoryRangeSource(Uint8List.sublistView(bytes, 0, bytes.length - 30))), throwsA(isA<ZipFormatError>()));
  });
}
