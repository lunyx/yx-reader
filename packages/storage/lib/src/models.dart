import 'package:meta/meta.dart';

import 'database.dart';

/// Novel details from a source, as stored on refresh.
@immutable
class NovelInput {
  const NovelInput({
    required this.pluginId,
    required this.path,
    required this.name,
    this.cover,
    this.summary,
    this.author,
    this.artist,
    this.status = 'Unknown',
    this.genres = const [],
    this.totalPages,
  });

  final String pluginId;
  final String path;
  final String name;
  final String? cover;
  final String? summary;
  final String? author;
  final String? artist;
  final String status;
  final List<String> genres;
  final int? totalPages;
}

/// One chapter of a source's chapter list.
@immutable
class ChapterInput {
  const ChapterInput({
    required this.path,
    required this.name,
    required this.position,
    this.number,
    this.section = '1',
    this.releaseTime,
    this.scanlator,
  });

  final String path;
  final String name;
  final int position;
  final double? number;
  final String section;
  final String? releaseTime;
  final String? scanlator;
}

/// A point in a chapter's text (see docs/architecture/local-data.md).
@immutable
class TextAnchor {
  const TextAnchor({
    required this.offset,
    required this.length,
    required this.prefix,
    required this.suffix,
    this.version = 1,
  });

  /// Offset into the chapter's normalized text.
  final int offset;

  /// Normalized text length when saved.
  final int length;
  final String prefix;
  final String suffix;
  final int version;

  /// Only for display or as a last-resort fallback.
  double get fraction => length == 0 ? 0 : offset / length;

  static TextAnchor? fromRow(ChapterStateRow r) =>
      r.posOffset == null || r.posLength == null || r.posVersion == null
          ? null
          : TextAnchor(
              offset: r.posOffset!,
              length: r.posLength!,
              prefix: r.posPrefix ?? '',
              suffix: r.posSuffix ?? '',
              version: r.posVersion!,
            );

  @override
  bool operator ==(Object other) =>
      other is TextAnchor &&
      other.offset == offset &&
      other.length == length &&
      other.prefix == prefix &&
      other.suffix == suffix &&
      other.version == version;

  @override
  int get hashCode => Object.hash(offset, length, prefix, suffix, version);
}

/// A cached chapter joined with what the user did with it.
@immutable
class ChapterWithState {
  const ChapterWithState(this.chapter, this.state, {required this.downloaded});
  final ChapterRow chapter;
  final ChapterStateRow? state;
  final bool downloaded;

  bool get read => state?.read ?? false;
  bool get bookmarked => state?.bookmark ?? false;
}

/// A library novel with its counts.
@immutable
class LibraryNovel {
  const LibraryNovel(this.novel, {required this.unread, required this.downloaded, required this.total, this.started = false, this.lastReadAt, this.lastFoundAt, this.categoryIds = const {}, this.inExcludedCategory = false});
  final NovelRow novel;
  final int unread;
  final int downloaded;
  final int total;

  /// Reading has begun: a chapter is marked read or has been opened. The same
  /// test as "Continue" versus "Start reading" on the novel screen.
  final bool started;

  /// When a chapter of this novel was last opened (null: never).
  final DateTime? lastReadAt;

  /// When the latest new chapter was found by an update (null: none yet).
  final DateTime? lastFoundAt;

  /// The categories the novel is in (empty: Default).
  final Set<String> categoryIds;

  /// In at least one category that is left out of library updates.
  final bool inExcludedCategory;
}

/// A chapter found by a library update.
@immutable
class UpdateEntry {
  const UpdateEntry({
    required this.novel,
    required this.chapterPath,
    required this.chapterName,
    required this.foundAt,
    required this.read,
    this.section = '1',
    this.sectionCount = 1,
  });
  final NovelRow novel;
  final String chapterPath;
  final String chapterName;

  /// The chapter's section, and how many sections its novel has.
  final String section;
  final int sectionCount;
  final DateTime foundAt;
  final bool read;
}

/// The latest chapter read in a novel.
@immutable
class HistoryEntry {
  const HistoryEntry(this.novel, this.state, this.chapterName, {this.section, this.sectionCount = 1});
  final NovelRow novel;
  final ChapterStateRow state;

  /// Null when the chapter is no longer in the cached list.
  final String? chapterName;

  /// The chapter's section (null with the name) and how many sections the novel has.
  final String? section;
  final int sectionCount;
}
