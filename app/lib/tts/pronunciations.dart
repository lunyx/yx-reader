import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/services.dart';

/// One respelling for TTS: text [written] in the novel is spoken as [sayAs] ("Li Qi Ye" → "Lee Chee Yeh").
typedef Pronunciation = ({String written, String sayAs});

/// Where the global pronunciations are stored (app setting), and each novel's (novel setting).
const globalPronunciationsKey = 'ttsDictionary';
const novelPronunciationsKey = 'tts.dictionary';

/// Respellings applied to the text TTS speaks (never to what is shown), for every engine:
/// whole words, ignoring case, longest first (so "Li Qi Ye" wins over "Li").
class Pronunciations {
  Pronunciations(Iterable<Pronunciation> entries)
      : entries = [
          for (final e in entries)
            if (e.written.trim().isNotEmpty) (written: e.written.trim(), sayAs: e.sayAs.trim()),
        ] {
    final keys = {for (final e in this.entries) e.written.toLowerCase(): e.sayAs};
    _sayAs = keys;
    final sorted = keys.keys.toList()..sort((a, b) => b.length.compareTo(a.length));
    _pattern = sorted.isEmpty
        ? null
        : RegExp('(?<![\\p{L}\\p{N}])(${sorted.map(RegExp.escape).join('|')})(?![\\p{L}\\p{N}])', unicode: true, caseSensitive: false);
  }

  /// A novel's entries over the global ones: an entry written the same way (ignoring case) in
  /// the novel's list replaces the global one.
  factory Pronunciations.merged(List<Pronunciation> global, List<Pronunciation> novel) {
    final byKey = <String, Pronunciation>{
      for (final e in global) e.written.trim().toLowerCase(): e,
      for (final e in novel) e.written.trim().toLowerCase(): e,
    };
    return Pronunciations(byKey.values);
  }

  static final empty = Pronunciations(const []);

  final List<Pronunciation> entries;
  late final Map<String, String> _sayAs;
  RegExp? _pattern;

  /// [text] with every listed word or phrase replaced by how it should be said.
  String apply(String text) {
    final p = _pattern;
    if (p == null) return text;
    return text.replaceAllMapped(p, (m) => _sayAs[m.group(1)!.toLowerCase()] ?? m.group(1)!);
  }

  static List<Pronunciation> fromJson(Object? json) => [
        if (json is List)
          for (final e in json)
            if (e is Map && e['written'] is String && e['sayAs'] is String) (written: e['written'] as String, sayAs: e['sayAs'] as String),
      ];

  static List<Map<String, String>> toJson(List<Pronunciation> entries) => [
        for (final e in entries) {'written': e.written, 'sayAs': e.sayAs},
      ];
}

/// The pronunciations for all novels.
final globalPronunciationsProvider = StreamProvider<List<Pronunciation>>((ref) =>
    ref.watch(servicesProvider).db.settingsDao.watchSetting(globalPronunciationsKey).map(Pronunciations.fromJson));

/// One novel's own pronunciations.
final novelPronunciationsProvider = StreamProvider.family<List<Pronunciation>, String>((ref, novelId) =>
    ref.watch(servicesProvider).db.settingsDao.watchNovelSetting(novelId, novelPronunciationsKey).map(Pronunciations.fromJson));

/// Saves the global list ([novelId] null) or a novel's; an empty list removes it.
Future<void> savePronunciations(WidgetRef ref, List<Pronunciation> entries, {String? novelId}) {
  final dao = ref.read(servicesProvider).db.settingsDao;
  final value = entries.isEmpty ? null : Pronunciations.toJson(entries);
  return novelId == null ? dao.setSetting(globalPronunciationsKey, value) : dao.setNovelSetting(novelId, novelPronunciationsKey, value);
}

/// The global and [novelId]'s pronunciations merged, read once (for starting TTS). Not through
/// the providers: an unlistened provider is paused in Riverpod 3, so its future would never complete.
Future<Pronunciations> loadPronunciations(AppServices services, String novelId) async {
  final dao = services.db.settingsDao;
  final novel = await dao.novelSettings(novelId);
  return Pronunciations.merged(Pronunciations.fromJson(await dao.getSetting(globalPronunciationsKey)), Pronunciations.fromJson(novel[novelPronunciationsKey]));
}
