import 'package:storage/storage.dart';
import 'package:test/test.dart';

/// A controllable clock and sequential ids for deterministic tests.
class TestEnv {
  DateTime time = DateTime.utc(2026, 11, 9, 12);
  var _id = 0;
  late final AppDatabase db = AppDatabase.memory(clock: () => time, newId: () => 'id-${++_id}');

  void advance(Duration d) => time = time.add(d);
}

TestEnv setUpDb() {
  final env = TestEnv();
  addTearDown(env.db.close);
  return env;
}

NovelInput novelInput(String path, {String plugin = 'anf.net', String name = 'Novel'}) =>
    NovelInput(pluginId: plugin, path: path, name: name, genres: const ['Action']);

List<ChapterInput> chapters(int n, {String prefix = '/c', int perPage = 0}) => [
      for (var i = 0; i < n; i++)
        ChapterInput(
          path: '$prefix/$i',
          name: 'Chapter ${i + 1}',
          position: i,
          number: i + 1.0,
          section: perPage == 0 ? '1' : '${i ~/ perPage + 1}',
        ),
    ];

const anchor = TextAnchor(offset: 120, length: 4000, prefix: 'before the point', suffix: 'after the point');
