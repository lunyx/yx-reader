import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:storage/storage.dart';
import 'package:yx_reader/core/services.dart';
import 'package:yx_reader/core/widgets.dart';
import 'package:yx_reader/book_folders/epub.dart';
import 'package:yx_reader/book_folders/zip_reader.dart';

import 'support/epub_builder.dart';

void main() {
  testWidgets('a local book\'s cover (a picture inside the EPUB) is shown like any other cover', (tester) async {
    late AppServices services;
    late Directory dir;
    await tester.runAsync(() async {
      dir = await Directory.systemTemp.createTemp('yx_local_cover');
      services = await AppServices.create(db: AppDatabase.memory(), dataDir: dir, cookies: MemoryCookieStore(), scheduleCleanup: false);
      services.covers.bookImageBytes = (ref) async => Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, ...List.filled(200, 1)]);
    });
    await tester.pumpWidget(ProviderScope(
      overrides: [servicesProvider.overrideWithValue(services)],
      child: const MaterialApp(home: SizedBox(width: 100, height: 150, child: Cover(url: 'epub-image:Book/Vol 1.epub|OEBPS/cover.jpg'))),
    ));
    expect(find.byIcon(Icons.menu_book_outlined), findsOneWidget, reason: 'the placeholder first');
    // On the real clock, as long as it takes (a busy machine is slower).
    for (var i = 0; i < 100 && find.byType(Image).evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.byType(Image), findsOneWidget, reason: 'then the picture, read from the book');
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(() async {
      await services.dispose();
      await dir.delete(recursive: true);
    });
  });

  test('opening a big book leaves this isolate free: its timers keep ticking while the pages are worked through', () async {
    final filler = '<p>${'The young master looked at the ancient sect and smiled as the elders trembled. ' * 400}</p>';
    final bytes = buildEpub(
      docs: [for (var i = 0; i < 120; i++) Doc('c$i.xhtml', '<h1>Chapter $i</h1>$filler')],
      toc: tocOf([for (var i = 0; i < 120; i++) ('Chapter $i', 'c$i.xhtml')]),
    );
    var worst = Duration.zero;
    var last = Stopwatch()..start();
    final ticker = Stream.periodic(const Duration(milliseconds: 10)).listen((_) {
      if (last.elapsed > worst) worst = last.elapsed;
      last = Stopwatch()..start();
    });
    final timer = Stopwatch()..start();
    final book = await EpubBook.open(MemoryRangeSource(Uint8List.fromList(bytes)));
    final took = timer.elapsed;
    if (last.elapsed > worst) worst = last.elapsed; // a wait that was still going when it finished
    await ticker.cancel();
    expect(book.chapters.length, 120);
    expect(took, greaterThan(const Duration(milliseconds: 200)), reason: 'a big book: there was real work to do');
    expect(worst.inMicroseconds, lessThan(took.inMicroseconds * 0.7), reason: 'but this isolate was not held for the whole of it (took $took, longest wait $worst)');
  });
}
