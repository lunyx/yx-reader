import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:yx_reader/book_folders/saf_folder_access.dart';

void main() {
  test('a big range is read in pieces of a megabyte, with the event loop turning between them, and stops at the end of the file', () async {
    final calls = <(int, int)>[];
    var ticks = 0;
    final timer = Stream.periodic(Duration.zero).listen((_) => ticks++);
    Future<Uint8List> fake(int start, int count) async {
      calls.add((start, count));
      return Uint8List(count);
    }

    const m = SafFolderAccess.piece;
    final bytes = await SafFolderAccess.readInPieces(10, m * 2 + 5, fake);
    await timer.cancel();
    expect(calls, [(10, m), (10 + m, m), (10 + 2 * m, 5)]);
    expect(bytes.length, m * 2 + 5);
    expect(ticks, greaterThanOrEqualTo(2), reason: 'other work (the screen) ran between the pieces');

    calls.clear();
    final short = await SafFolderAccess.readInPieces(0, m * 4, (s, c) async {
      calls.add((s, c));
      return Uint8List(s == 0 ? c : 100); // the file ends in the second piece
    });
    expect(short.length, m + 100, reason: 'a short read is the end of the file');
    expect(calls.length, 2);

    calls.clear();
    await SafFolderAccess.readInPieces(7, 1000, fake);
    expect(calls, [(7, 1000)], reason: 'a small read is one call');
  });

  test('a stream is pulled chunk by chunk with the event loop turning after each, until the end', () async {
    final chunks = [Uint8List(5), Uint8List(5), Uint8List(3)];
    var i = 0;
    final order = <String>[];
    final out = <int>[];
    await for (final c in SafFolderAccess.pullChunks(() async => i < chunks.length ? chunks[i++] : null)) {
      out.add(c.length);
      order.add('chunk');
      Timer.run(() => order.add('other work'));
    }
    expect(out, [5, 5, 3]);
    expect(order.take(4), ['chunk', 'other work', 'chunk', 'other work'], reason: 'something else ran between chunks');
    // An empty chunk also ends it.
    expect(await SafFolderAccess.pullChunks(() async => Uint8List(0)).toList(), isEmpty);
  });
}
