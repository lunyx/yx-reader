import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yx_reader/book_folders/folder_access.dart';
import 'package:yx_reader/book_folders/saf_folder_access.dart';

void main() {
  late Directory dir;
  final access = FileSystemFolderAccess();
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('yx_folder_access');
    addTearDown(() => dir.delete(recursive: true));
  });

  test('lists folders and files with size and times; a missing folder cannot be opened', () async {
    await Directory('${dir.path}/Overlord').create();
    await File('${dir.path}/Overlord/Vol 1.epub').writeAsBytes(List.filled(1000, 7));
    await File('${dir.path}/notes.txt').writeAsString('hi');

    final top = {for (final e in await access.list(dir.path)) e.name: e};
    expect(top.keys, {'Overlord', 'notes.txt'});
    expect(top['Overlord']!.isDir, isTrue);
    expect(top['notes.txt']!.size, 2);
    final inner = (await access.list(top['Overlord']!.id)).single;
    expect((inner.name, inner.isDir, inner.size), ('Vol 1.epub', false, 1000));
    expect(inner.modified, isNotNull);
    expect(await access.canOpen(dir.path), isTrue);
    expect(await access.canOpen('${dir.path}/gone'), isFalse);
  });

  test('reads a byte range (the end of a file, as a zip index is read) and the whole file as a stream', () async {
    final f = File('${dir.path}/b.bin');
    await f.writeAsBytes(List.generate(100, (i) => i));
    expect(await access.readRange(f.path, 90, 10), List.generate(10, (i) => 90 + i));
    expect((await access.readRange(f.path, 95, 50)).length, 5, reason: 'fewer at the end of the file');
    final streamed = <int>[for (final chunk in await access.openRead(f.path).toList()) ...chunk];
    expect(streamed.length, 100);
  });

  test('an Android tree URI is shown as a readable location', () {
    expect(SafFolderAccess.readablePath('content://com.android.externalstorage.documents/tree/primary%3ABooks%2FNovels', 'x'), 'primary:Books/Novels');
    expect(SafFolderAccess.readablePath('content://other/provider', 'Novels'), 'Novels');
  });
}
