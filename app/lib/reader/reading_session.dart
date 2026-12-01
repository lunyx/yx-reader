import 'dart:async';
import 'dart:collection';

import 'package:storage/storage.dart';

import '../core/app_log.dart';
import '../core/services.dart';
import '../book_folders/book_folder_source.dart' show isBookFolder;
import '../novel/sections.dart';
import '../settings/app_settings.dart';
import 'content.dart';

/// A chapter's load: its content, or why it failed. Neither while it is loading.
class LoadedChapter {
  ChapterContent? content;
  Object? error;
  bool get done => content != null || error != null;
}

/// A novel's chapters while it is being read: which are loaded, loading them through the chapter
/// service (which saves them when "Save chapters as you read" is on), and a chapter's neighbours.
/// Shared by the reader screen and TTS, so a chapter is loaded once, and TTS keeps loading ahead
/// as it plays whether or not the screen is open.
class ReadingSession {
  ReadingSession({required this.services, required this.novel, required this.chapters, required this.grouped, required ReaderSettings settings}) : _settings = settings {
    // Kept current, so a load starts at once (the setting decides whether it's saved).
    _settingsWatch = services.db.settingsDao.watchSetting(readerSettingsKey).map(ReaderSettings.fromJson).listen((s) => _settings = s);
  }

  ReaderSettings _settings;
  late final StreamSubscription<ReaderSettings> _settingsWatch;

  /// Opens [novelId]'s chapters for reading.
  static Future<ReadingSession?> open(AppServices services, String novelId) async {
    final lib = services.db.libraryDao;
    await services.novels.orderStoredChapters(novelId); // e.g. opened from History
    final novel = await lib.novelById(novelId);
    if (novel == null) return null;
    final chapters = await lib.watchChapters(novelId).first;
    final grouped = await groupedBySection(services, novel, chapters);
    final settings = ReaderSettings.fromJson(await services.db.settingsDao.getSetting(readerSettingsKey));
    return ReadingSession(services: services, novel: novel, chapters: chapters, grouped: grouped, settings: settings);
  }

  /// Whether [novel]'s [chapters] are grouped by section (its own setting, else the default).
  static Future<bool> groupedBySection(AppServices services, NovelRow novel, List<ChapterWithState> chapters) async {
    final mode = groupModeFromJson((await services.db.settingsDao.novelSettings(novel.id))[groupModeKey]);
    final defaultOn = ChapterListSettings.fromJson(await services.db.settingsDao.getSetting(chapterListSettingsKey)).groupOnlineBySection;
    return isGrouped(sectionCount: sectionsOf(chapters).length, bookFolder: isBookFolder(novel.pluginId), mode: mode, defaultOn: defaultOn);
  }

  final AppServices services;
  final NovelRow novel;
  final List<ChapterWithState> chapters;

  /// The chapters are grouped by section: a section's ends end the column.
  final bool grouped;

  final _loaded = <int, LoadedChapter>{};
  final _done = <int, Completer<LoadedChapter>>{};
  final _changes = StreamController<int>.broadcast();

  /// Chapters loaded or loading, by index.
  late final Map<int, LoadedChapter> loaded = UnmodifiableMapView(_loaded);

  /// The index of each chapter as its load finishes (content or error).
  Stream<int> get changes => _changes.stream;

  /// The chapter [step] away from [index], or -1 when the column ends there:
  /// at the list's ends, and with sections at the section's ends.
  int neighbour(int index, int step) {
    final n = index + step;
    if (n < 0 || n >= chapters.length) return -1;
    return grouped && chapters[n].chapter.section != chapters[index].chapter.section ? -1 : n;
  }

  /// Loads chapter [index] unless it is loaded or loading; completes when it is done.
  Future<void> ensure(int index) async {
    if (index < 0 || index >= chapters.length || _loaded.containsKey(index)) return;
    final slot = _loaded[index] = LoadedChapter();
    try {
      // Every fetched chapter (current or preloaded) is saved by the novel service: one place.
      final html = await services.novels.chapterHtml(novel, chapters[index].chapter.path, saveAsRead: _settings.savesChapter(inLibrary: novel.inLibrary));
      slot.content = cleanChapter(html);
      services.log.debug(LogSource.reader,
          'Loaded ${chapters[index].chapter.path}: ${slot.content!.blocks.length} blocks, ${slot.content!.length} chars${chapters[index].downloaded ? ' (downloaded)' : ''}');
    } catch (e, st) {
      slot.error = e;
      services.log.error(LogSource.reader, 'Loading ${chapters[index].chapter.path} failed', error: e, stack: st);
    }
    if (identical(_loaded[index], slot)) {
      _done.remove(index)?.complete(slot);
      if (!_changes.isClosed) _changes.add(index);
    }
  }

  /// Loads chapter [index] and both its neighbours (what's being read, and what comes next and
  /// before), together: each is its own request.
  Future<void> loadAround(int index) => Future.wait([ensure(index), ensure(neighbour(index, 1)), ensure(neighbour(index, -1))]);

  /// Loads chapter [index] again (after a failure, or a login).
  Future<void> retry(int index) {
    _loaded.remove(index);
    return ensure(index);
  }

  /// Chapter [index] once its load is done, without starting one (TTS reading ahead: the load
  /// comes from [loadAround] as playback reaches the chapter before it).
  Future<LoadedChapter> whenLoaded(int index) {
    final slot = _loaded[index];
    if (slot != null && slot.done) return Future.value(slot);
    return (_done[index] ??= Completer<LoadedChapter>()).future;
  }

  var _users = 0;

  /// The reader screen or TTS starts using the session; each calls [release] when done, and the
  /// session ends when neither uses it.
  void retain() => _users++;

  void release() {
    if (--_users == 0) _dispose();
  }

  void _dispose() {
    unawaited(_settingsWatch.cancel());
    unawaited(_changes.close());
  }
}
