import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:meta/meta.dart';

import '../engine/default_engine.dart';
import '../engine/js_engine.dart';
import '../runtime/plugin_bridge.dart';
import '../runtime/plugin_runtime.dart';
import '../worker/plugin_worker.dart';
import 'errors.dart';
import 'host_services.dart';
import 'json_read.dart';
import 'models.dart';
import 'plugin_metadata.dart';
import 'result_summary.dart';

/// Plugin code to load, as installed from a repository.
@immutable
final class PluginSource {
  const PluginSource({required this.id, required this.code});

  /// The id the repository lists; the code must declare the same id.
  final String id;
  final String code;
}

@immutable
final class PluginLogRecord {
  const PluginLogRecord(this.pluginId, this.level, this.message, this.time);
  final String pluginId;

  /// `log`, `info`, `warn`, `error`, `debug`, `host` for host-side notes, or
  /// `result` for a summary of what a call returned (for debug logs).
  final String level;
  final String message;
  final DateTime time;

  @override
  String toString() => '[$pluginId] $level: $message';
}

@immutable
final class PluginHostConfig {
  const PluginHostConfig({
    this.callTimeout = const Duration(seconds: 60),
    this.memoryLimitBytes = defaultMemoryLimitBytes,
    this.syncTimeout = const Duration(seconds: 10),
    this.idleTimeout = const Duration(minutes: 5),
  });

  /// Wall-clock limit for one plugin call, including its network requests.
  final Duration callTimeout;
  final int memoryLimitBytes;

  /// Longest uninterrupted JS execution before it is interrupted.
  final Duration syncTimeout;

  /// Idle plugin runtimes are disposed after this long and restart on demand.
  final Duration idleTimeout;
}

/// Runs LNReader plugins off the UI isolate and returns validated results.
///
/// Plugins run in a worker isolate (one JS runtime each). Network and storage
/// requests come back to this isolate through [HostServices].
/// What the app asks of a source. [PluginHost] answers for JavaScript plugins;
/// the app answers for its built-in Local source and routes between them.
abstract interface class SourceCalls {
  Future<List<NovelItem>> popularNovels(String pluginId, int page, {bool showLatest = false, Map<String, Object?>? filters});
  Future<List<NovelItem>> searchNovels(String pluginId, String term, int page);
  Future<SourceNovel> parseNovel(String pluginId, String novelPath);
  Future<SourcePage> parsePage(String pluginId, String novelPath, String page);

  /// Chapter HTML, unsanitized.
  Future<String> parseChapter(String pluginId, String chapterPath);
  Future<String> resolveUrl(String pluginId, String path, {bool isNovel = false});
}

final class PluginHost implements SourceCalls {
  PluginHost._(this._services, this._config, this._engineFactory);

  static Future<PluginHost> start({
    required HostServices services,
    PluginHostConfig config = const PluginHostConfig(),
    JsEngineFactory engineFactory = defaultJsEngineFactory,
  }) async {
    final host = PluginHost._(services, config, engineFactory);
    await host._ensureWorker();
    return host;
  }

  final HostServices _services;
  final PluginHostConfig _config;
  final JsEngineFactory _engineFactory;
  final _logs = StreamController<PluginLogRecord>.broadcast();
  final _sources = <String, PluginSource>{};
  final _metadata = <String, PluginMetadata>{};
  final _loadedInWorker = <String>{};
  PluginWorker? _worker;
  Future<PluginWorker>? _spawning;
  var _disposed = false;

  /// Console output from plugins and host-side warnings about them.
  Stream<PluginLogRecord> get logs => _logs.stream;

  /// Metadata of a loaded plugin, or null.
  PluginMetadata? metadata(String pluginId) => _metadata[pluginId];

  Iterable<PluginMetadata> get loadedPlugins => _metadata.values;

  /// Loads (or reloads) a plugin. Throws [PluginLoadError] if the code doesn't
  /// load or declares a different id than [PluginSource.id].
  Future<PluginMetadata> load(PluginSource source) async {
    final metaJson = await _loadIntoWorker(source);
    final meta = PluginMetadata.tryParse(metaJson, warn: (w) => _note(source.id, w));
    if (meta == null) {
      await unload(source.id);
      throw PluginLoadError(source.id, 'load', 'Plugin metadata is incomplete');
    }
    if (meta.id != source.id) {
      await unload(source.id);
      throw PluginLoadError(source.id, 'load', 'Code declares id "${meta.id}", expected "${source.id}"');
    }
    _sources[source.id] = source;
    _metadata[source.id] = meta;
    return meta;
  }

  Future<void> unload(String pluginId) async {
    _sources.remove(pluginId);
    _metadata.remove(pluginId);
    if (_loadedInWorker.remove(pluginId)) _worker?.unload(pluginId);
  }

  /// [filters] maps filter keys to selected values (types as in
  /// [FilterDefinition.defaultValue]). Like LNReader, the plugin receives its
  /// own filter definitions with the selected values merged in.
  @override
  Future<List<NovelItem>> popularNovels(String pluginId, int page,
      {bool showLatest = false, Map<String, Object?>? filters}) async {
    final meta = _require(pluginId, 'popularNovels');
    final source = meta.filterSource;
    final merged = source == null
        ? null
        : {
            for (final e in source.entries)
              e.key: filters != null && filters.containsKey(e.key)
                  ? {...?readMap(e.value), 'value': filters[e.key]}
                  : e.value,
          };
    final watch = Stopwatch()..start();
    final result = await _call(pluginId, 'popularNovels', [
      page,
      {'showLatestNovels': showLatest, 'filters': merged},
    ]);
    final list = _novelList(pluginId, 'popularNovels', result);
    _log(pluginId, 'result', '${showLatest ? 'latest' : 'popular'} page $page → ${summarizeNovelList(list, watch.elapsed)}');
    return list;
  }

  @override
  Future<List<NovelItem>> searchNovels(String pluginId, String term, int page) async {
    _require(pluginId, 'searchNovels');
    final watch = Stopwatch()..start();
    final list = _novelList(pluginId, 'searchNovels', await _call(pluginId, 'searchNovels', [term, page]));
    _log(pluginId, 'result', 'search "$term" page $page → ${summarizeNovelList(list, watch.elapsed)}');
    return list;
  }

  @override
  Future<SourceNovel> parseNovel(String pluginId, String novelPath) async {
    _require(pluginId, 'parseNovel');
    final watch = Stopwatch()..start();
    final m = readMap(await _call(pluginId, 'parseNovel', [novelPath]));
    if (m == null) throw PluginOutputError(pluginId, 'parseNovel', 'Expected a novel object');
    final name = readInline(m['name']);
    if (name == null) throw PluginOutputError(pluginId, 'parseNovel', 'Novel has no name');
    final novel = SourceNovel(
      path: readNonEmpty(m['path']) ?? novelPath,
      name: name,
      cover: readNonEmpty(m['cover']),
      summary: readNonEmpty(m['summary']),
      author: readInline(m['author']),
      artist: readInline(m['artist']),
      genres: parseGenres(m['genres']),
      status: NovelStatus.parse(m['status']),
      chapters: _chapters(pluginId, 'parseNovel', m['chapters']),
      totalPages: readInt(m['totalPages']),
    );
    _log(pluginId, 'result', 'parseNovel $novelPath → ${summarizeNovel(novel, watch.elapsed)}');
    return novel;
  }

  @override
  Future<SourcePage> parsePage(String pluginId, String novelPath, String page) async {
    final meta = _require(pluginId, 'parsePage');
    if (!meta.hasParsePage) throw PluginOutputError(pluginId, 'parsePage', 'Plugin has no chapter pages');
    final watch = Stopwatch()..start();
    final m = readMap(await _call(pluginId, 'parsePage', [novelPath, page]));
    if (m == null) throw PluginOutputError(pluginId, 'parsePage', 'Expected a page object');
    final chapters = _chapters(pluginId, 'parsePage', m['chapters']);
    _log(pluginId, 'result',
        'parsePage $novelPath page $page → ${chapters.length} chapters in ${watch.elapsedMilliseconds} ms'
        '${chapters.isEmpty ? '' : '. Sample (source order): ${summarizeChapters(chapters)}'}');
    return SourcePage(chapters: chapters);
  }

  /// Chapter HTML, unsanitized.
  @override
  Future<String> parseChapter(String pluginId, String chapterPath) async {
    _require(pluginId, 'parseChapter');
    final watch = Stopwatch()..start();
    final result = await _call(pluginId, 'parseChapter', [chapterPath]);
    if (result is! String) throw PluginOutputError(pluginId, 'parseChapter', 'Expected chapter HTML');
    _log(pluginId, 'result', 'parseChapter $chapterPath → ${summarizeChapterHtml(result, watch.elapsed)}');
    return result;
  }

  /// Absolute URL for a novel or chapter path, following LNReader's rules:
  /// absolute paths pass through, then the plugin's `resolveUrl` if it has one
  /// (falling back to the path on error), else `site + path`.
  @override
  Future<String> resolveUrl(String pluginId, String path, {bool isNovel = false}) async {
    if (isUrlAbsolute(path)) return path;
    final meta = _require(pluginId, 'resolveUrl');
    if (!meta.hasResolveUrl) return meta.site + path;
    try {
      return readString(await _call(pluginId, 'resolveUrl', [path, isNovel])) ?? path;
    } on PluginException {
      return path;
    }
  }

  /// Stores a plugin setting the way LNReader does (in the plugin's storage
  /// under [key]) and makes it visible to the running plugin.
  void setSetting(String pluginId, String key, Object? value) {
    final itemJson = jsonEncode({'created': DateTime.now().toUtc().toIso8601String(), 'value': value});
    _services.writeStorage(pluginId, key, itemJson);
    if (_loadedInWorker.contains(pluginId)) _worker?.updateStorage(pluginId, key, itemJson);
  }

  /// Pushes newly captured web storage to a running plugin. Persisting it is
  /// the caller's job ([HostServices.readWebStorage] serves later loads).
  void setWebStorage(String pluginId, WebStorageSnapshot snapshot) {
    if (_loadedInWorker.contains(pluginId)) {
      _worker?.setWebStorage(pluginId,
          localStorage: snapshot.localStorage, sessionStorage: snapshot.sessionStorage);
    }
  }

  Future<void> dispose() async {
    _disposed = true;
    await _worker?.dispose();
    await _logs.close();
  }

  // --- internals ---

  PluginMetadata _require(String pluginId, String method) {
    if (_disposed) throw StateError('PluginHost is disposed');
    return _metadata[pluginId] ?? (throw PluginNotLoaded(pluginId, method));
  }

  Future<PluginWorker> _ensureWorker() async {
    final current = _worker;
    if (current != null && current.isAlive) return current;
    return _spawning ??= () async {
      try {
        _loadedInWorker.clear();
        final worker = await PluginWorker.spawn(
          _WorkerHostAdapter(this),
          WorkerConfig(
            engineFactory: _engineFactory,
            memoryLimitBytes: _config.memoryLimitBytes,
            syncTimeout: _config.syncTimeout,
            idleTimeout: _config.idleTimeout,
          ),
        );
        _worker = worker;
        return worker;
      } finally {
        _spawning = null;
      }
    }();
  }

  Future<Map<String, Object?>> _loadIntoWorker(PluginSource source) async {
    final worker = await _ensureWorker();
    final storage = await _services.readStorage(source.id);
    final web = await _services.readWebStorage(source.id);
    try {
      final meta = await worker.load(
        source.id,
        source.code,
        PluginRuntimeContext(
          pluginId: source.id,
          storage: storage,
          localStorage: web.localStorage,
          sessionStorage: web.sessionStorage,
        ),
      ).timeout(_config.callTimeout);
      _loadedInWorker.add(source.id);
      return meta;
    } on TimeoutException {
      throw PluginTimeout(source.id, 'load', 'Loading took longer than ${_config.callTimeout.inSeconds} s');
    } on WorkerFailure catch (f) {
      throw PluginLoadError(source.id, 'load', '${f.name}: ${f.message}', stack: f.stack);
    }
  }

  Future<Object?> _call(String pluginId, String method, List<Object?> args) async {
    for (var attempt = 1;; attempt++) {
      try {
        var worker = await _ensureWorker();
        if (!_loadedInWorker.contains(pluginId)) {
          // The worker was respawned: reload from the latest persisted state.
          await _loadIntoWorker(_sources[pluginId]!);
          worker = _worker!;
        }
        return await worker.call(pluginId, method, args).timeout(_config.callTimeout);
      } on TimeoutException {
        throw PluginTimeout(pluginId, method, 'No result after ${_config.callTimeout.inSeconds} s');
      } on WorkerFailure catch (f) {
        // Out of memory: the runtime was recycled; try once more on the fresh
        // one (plugin methods only read, so a retry is safe).
        if (attempt == 1 && f.kind == FailureKind.outOfMemory && !f.workerDied) continue;
        throw _convert(pluginId, method, f);
      } on PluginLoadError catch (e) {
        throw PluginCrashed(pluginId, method, 'Plugin could not be restarted: ${e.message}');
      }
    }
  }

  static PluginException _convert(String pluginId, String method, WorkerFailure f) {
    if (f.workerDied) return PluginCrashed(pluginId, method, f.message);
    return switch (f.kind) {
      FailureKind.outOfMemory => PluginCrashed(pluginId, method, 'Plugin ran out of memory'),
      FailureKind.interrupted => PluginTimeout(pluginId, method, 'Plugin ran JavaScript too long without yielding'),
      FailureKind.internal => PluginCrashed(pluginId, method, '${f.name}: ${f.message}'),
      FailureKind.script when f.name == 'TypeError' && f.message.startsWith('Failed to fetch') =>
        PluginNetworkError(pluginId, method, f.message),
      FailureKind.script => PluginScriptError(pluginId, method, f.message, jsName: f.name, stack: f.stack),
    };
  }

  List<NovelItem> _novelList(String pluginId, String method, Object? result) {
    final list = readList(result);
    if (list == null) throw PluginOutputError(pluginId, method, 'Expected a list of novels');
    final items = list.map(NovelItem.tryParse).whereType<NovelItem>().toList();
    if (items.length < list.length) _note(pluginId, '$method: dropped ${list.length - items.length} novels without a path');
    return items;
  }

  List<ChapterItem> _chapters(String pluginId, String method, Object? value) {
    if (value == null) return const [];
    final list = readList(value);
    if (list == null) throw PluginOutputError(pluginId, method, 'Expected a list of chapters');
    final chapters = list.map(ChapterItem.tryParse).whereType<ChapterItem>().toList();
    if (chapters.length < list.length) _note(pluginId, '$method: dropped ${list.length - chapters.length} chapters without a path');
    return chapters;
  }

  void _note(String pluginId, String message) => _log(pluginId, 'host', message);

  void _log(String pluginId, String level, String message) {
    if (!_logs.isClosed) _logs.add(PluginLogRecord(pluginId, level, message, DateTime.now()));
  }
}

final class _WorkerHostAdapter implements WorkerHost {
  _WorkerHostAdapter(this._host);
  final PluginHost _host;

  @override
  Future<BridgeResponse> fetch(String pluginId, BridgeRequest request) => _host._services.fetch(pluginId, request);

  @override
  Future<String> decodeText(String pluginId, List<int> bytes, String encoding) =>
      _host._services.decodeText(bytes is Uint8List ? bytes : Uint8List.fromList(bytes), encoding);

  @override
  void writeStorage(String pluginId, String key, String? itemJson) => _host._services.writeStorage(pluginId, key, itemJson);

  @override
  void log(String pluginId, String level, String message) => _host._log(pluginId, level, message);
}

/// LNReader's `isUrlAbsolute`.
bool isUrlAbsolute(String url) {
  if (url.isEmpty) return false;
  if (url.startsWith('//')) return true;
  if (!url.contains('://')) return false;
  if (!url.contains('.')) return false;
  if (!url.contains('/')) return false;
  if (url.indexOf(':') > url.indexOf('/')) return false;
  if (url.indexOf('://') < url.indexOf('.')) return true;
  return false;
}
