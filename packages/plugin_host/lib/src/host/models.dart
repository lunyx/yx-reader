import 'package:meta/meta.dart';

import 'json_read.dart';

/// Novel status values LNReader plugins use.
enum NovelStatus {
  unknown('Unknown'),
  ongoing('Ongoing'),
  completed('Completed'),
  licensed('Licensed'),
  publishingFinished('Publishing Finished'),
  cancelled('Cancelled'),
  onHiatus('On Hiatus'),
  stub('STUB'),
  inactive('Inactive');

  const NovelStatus(this.label);

  /// The string plugins use.
  final String label;

  static NovelStatus parse(Object? v) {
    final s = readNonEmpty(v)?.toLowerCase();
    return values.firstWhere((e) => e.label.toLowerCase() == s, orElse: () => unknown);
  }
}

/// A novel in a listing (popular, latest, search).
@immutable
final class NovelItem {
  const NovelItem({required this.name, required this.path, this.cover});

  final String name;

  /// Plugin-relative path identifying the novel.
  final String path;

  /// Cover URL, or null for the default cover.
  final String? cover;

  /// Null if the item is unusable (no path).
  static NovelItem? tryParse(Object? json) {
    final m = readMap(json);
    final path = readNonEmpty(m?['path']);
    if (m == null || path == null) return null;
    return NovelItem(name: readInline(m['name']) ?? path, path: path, cover: readNonEmpty(m['cover']));
  }

  @override
  String toString() => 'NovelItem($name, $path)';
}

@immutable
final class ChapterItem {
  const ChapterItem({
    required this.name,
    required this.path,
    this.chapterNumber,
    this.releaseTime,
    this.page,
    this.scanlator,
  });

  final String name;
  final String path;
  final num? chapterNumber;

  /// As provided by the plugin (usually ISO 8601, sometimes free text).
  final String? releaseTime;

  /// Chapter-list page this chapter belongs to (plugins with `parsePage`).
  final String? page;

  /// Joined with ", " when the plugin gives a list, as LNReader does.
  final String? scanlator;

  static ChapterItem? tryParse(Object? json) {
    final m = readMap(json);
    final path = readNonEmpty(m?['path']);
    if (m == null || path == null) return null;
    final scanlator = m['scanlator'];
    return ChapterItem(
      name: readInline(m['name']) ?? path,
      path: path,
      chapterNumber: readNum(m['chapterNumber']),
      releaseTime: readNonEmpty(m['releaseTime']),
      page: readNonEmpty(m['page']),
      scanlator: scanlator is List ? readStringList(scanlator).map(tidyInline).whereType<String>().join(', ') : readInline(scanlator),
    );
  }
}

/// Full novel details from `parseNovel`.
@immutable
final class SourceNovel {
  const SourceNovel({
    required this.path,
    required this.name,
    required this.chapters,
    this.cover,
    this.summary,
    this.author,
    this.artist,
    this.genres = const [],
    this.status = NovelStatus.unknown,
    this.totalPages,
  });

  final String path;
  final String name;
  final String? cover;
  final String? summary;
  final String? author;
  final String? artist;

  /// Split from the plugin's comma-separated string (or taken from a list).
  final List<String> genres;
  final NovelStatus status;

  /// Chapters on the first page (all chapters for plugins without pages).
  final List<ChapterItem> chapters;

  /// Number of chapter-list pages, for plugins with `parsePage`.
  final int? totalPages;
}

/// One page of chapters from `parsePage`.
@immutable
final class SourcePage {
  const SourcePage({required this.chapters});
  final List<ChapterItem> chapters;
}

/// Splits LNReader's comma-separated genres.
List<String> parseGenres(Object? v) {
  final parts = v is List ? readStringList(v) : (readString(v)?.split(',') ?? const <String>[]);
  return parts.map(tidyInline).whereType<String>().toList();
}
