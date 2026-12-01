import 'package:storage/storage.dart';

import '../core/services.dart';
import '../novel/sections.dart';
import '../reader/reading_session.dart';
import 'media_controls.dart';

/// What a car library entry's id names: a novel (play: resume it), or a chapter of one (play:
/// start there), or a folder.
sealed class CarItem {
  const CarItem();

  /// The tabs: recently read novels, and the library.
  static const continueId = 'continue', libraryId = 'library';

  static String novelId(String novel) => _id(['novel', novel]);

  /// A novel's folder in the Library tab (its Continue entry, sections and chapters).
  static String novelFolderId(String novel) => _id(['novels', novel]);
  static String chapterId(String novel, String path) => _id(['chapter', novel, path]);
  static String sectionId(String novel, int section) => _id(['section', novel, '$section']);

  /// Chapters [start] to [start] + [CarLibrary.groupSize] of a section (null: the novel's chapters).
  static String rangeId(String novel, int? section, int start) => _id(['range', novel, '${section ?? ''}', '$start']);

  /// Parts can hold anything (a chapter path has slashes): each is encoded.
  static String _id(List<String> parts) => parts.map(Uri.encodeComponent).join('/');

  /// The item [id] names, or null for one that isn't (or no longer is) valid.
  static CarItem? parse(String id) {
    final p = id.split('/').map(Uri.decodeComponent).toList();
    return switch (p) {
      ['novel', final novel] => CarNovel(novel),
      ['novels', final novel] => CarNovelFolder(novel),
      ['chapter', final novel, final path] => CarChapter(novel, path),
      ['section', final novel, final s] when int.tryParse(s) != null => CarSection(novel, int.parse(s)),
      ['range', final novel, final s, final start] when int.tryParse(start) != null => CarRange(novel, int.tryParse(s), int.parse(start)),
      _ => null,
    };
  }
}

class CarNovel extends CarItem {
  const CarNovel(this.novel);
  final String novel;
}

class CarNovelFolder extends CarItem {
  const CarNovelFolder(this.novel);
  final String novel;
}

class CarChapter extends CarItem {
  const CarChapter(this.novel, this.path);
  final String novel, path;
}

class CarSection extends CarItem {
  const CarSection(this.novel, this.section);
  final String novel;
  final int section;
}

class CarRange extends CarItem {
  const CarRange(this.novel, this.section, this.start);
  final String novel;
  final int? section;
  final int start;
}

/// The library Android Auto browses: two tabs, Continue (recently read novels; picking one resumes
/// it) and Library (the library's novels, each a folder: Continue first, then its sections when
/// the novel is grouped by section, then chapters, in groups of [groupSize] when there are more).
/// A novel there is a folder only: Android Auto plays an entry that is both when it's tapped, so
/// its chapters couldn't be reached.
class CarLibrary {
  CarLibrary(this.services);
  final AppServices services;

  /// The most chapters listed at once; longer lists are split into groups.
  static const groupSize = 100;

  /// How many recently read novels Continue lists.
  static const recent = 20;

  LibraryDao get _lib => services.db.libraryDao;

  Future<List<LibraryEntry>> children(String parentId) async {
    if (parentId == LibraryEntry.rootId) {
      return const [
        LibraryEntry(id: CarItem.continueId, title: 'Continue', browsable: true, playable: false),
        LibraryEntry(id: CarItem.libraryId, title: 'Library', browsable: true, playable: false),
      ];
    }
    if (parentId == CarItem.continueId) {
      final history = await _lib.watchHistory(limit: recent).first;
      return [
        for (final h in history)
          LibraryEntry(id: CarItem.novelId(h.novel.id), title: _name(h.novel), subtitle: h.chapterName, artworkUri: _cover(h.novel)),
      ];
    }
    if (parentId == CarItem.libraryId) {
      final novels = [for (final n in await _lib.watchLibrary().first) n.novel]
        ..sort((a, b) => _name(a).toLowerCase().compareTo(_name(b).toLowerCase()));
      return [
        for (final n in novels) LibraryEntry(id: CarItem.novelFolderId(n.id), title: _name(n), artworkUri: _cover(n), browsable: true, playable: false),
      ];
    }
    return switch (CarItem.parse(parentId)) {
      CarNovelFolder(:final novel) => _novel(novel),
      CarSection(:final novel, :final section) => _section(novel, section),
      CarRange(:final novel, :final section, :final start) => _range(novel, section, start),
      _ => const [],
    };
  }

  Future<List<LibraryEntry>> _novel(String novelId) async {
    final novel = await _lib.novelById(novelId);
    if (novel == null) return const [];
    final chapters = await _lib.watchChapters(novelId).first;
    // Where Continue resumes (the first unread chapter when it hasn't been opened).
    final at = await _lib.continueChapter(novelId);
    final resume = chapters.where((c) => c.chapter.path == at).firstOrNull ?? chapters.where((c) => !c.read).firstOrNull;
    final continueEntry = LibraryEntry(id: CarItem.novelId(novelId), title: at == null ? 'Start reading' : 'Continue', subtitle: resume?.chapter.name);
    if (await ReadingSession.groupedBySection(services, novel, chapters)) {
      final sections = sectionsOf(chapters);
      return [
        continueEntry,
        for (var i = 0; i < sections.length; i++)
          LibraryEntry(
            id: CarItem.sectionId(novelId, i),
            title: sections[i].name,
            subtitle: '${sections[i].chapters.length} chapters',
            browsable: true,
            playable: false,
          ),
      ];
    }
    return [continueEntry, ..._chapters(novelId, null, chapters)];
  }

  Future<List<LibraryEntry>> _section(String novelId, int section) async {
    final sections = sectionsOf(await _lib.watchChapters(novelId).first);
    return section < sections.length ? _chapters(novelId, section, sections[section].chapters) : const [];
  }

  Future<List<LibraryEntry>> _range(String novelId, int? section, int start) async {
    final all = await _lib.watchChapters(novelId).first;
    final List<ChapterWithState> chapters;
    if (section == null) {
      chapters = all;
    } else {
      final sections = sectionsOf(all);
      chapters = section < sections.length ? sections[section].chapters : const [];
    }
    if (start >= chapters.length) return const [];
    return [for (final c in chapters.skip(start).take(groupSize)) _chapter(novelId, c)];
  }

  /// [chapters] (of a section, or of the novel), split into groups when there are many.
  List<LibraryEntry> _chapters(String novelId, int? section, List<ChapterWithState> chapters) {
    if (chapters.length <= groupSize) return [for (final c in chapters) _chapter(novelId, c)];
    return [
      for (var start = 0; start < chapters.length; start += groupSize)
        LibraryEntry(
          id: CarItem.rangeId(novelId, section, start),
          title: 'Chapters ${start + 1}–${(start + groupSize).clamp(0, chapters.length)}',
          subtitle: chapters[start].chapter.name,
          browsable: true,
          playable: false,
        ),
    ];
  }

  LibraryEntry _chapter(String novelId, ChapterWithState c) =>
      LibraryEntry(id: CarItem.chapterId(novelId, c.chapter.path), title: c.chapter.name, subtitle: c.read ? 'Read' : null);

  static String _name(NovelRow n) => n.customName ?? n.name;
  static String? _cover(NovelRow n) => systemArtwork(n.customCover ?? n.cover);

  /// The entry the system resumes for [novel] (see [MediaControls.setResumption]).
  static LibraryEntry resumption(NovelRow novel) => LibraryEntry(id: CarItem.novelId(novel.id), title: _name(novel), artworkUri: _cover(novel));
}
