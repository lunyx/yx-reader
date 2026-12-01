import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:plugin_host/plugin_host.dart';

import '../sources/plugin_manager.dart';

enum UninstalledState { waiting, searching, done, failed, skipped }

/// One not-installed source's part of a search.
class UninstalledResult {
  UninstalledResult(this.plugin);
  final AvailablePlugin plugin;
  var state = UninstalledState.waiting;
  List<NovelItem> novels = const [];
  Object? error;
}

typedef UninstalledSearcher = Future<List<NovelItem>> Function(AvailablePlugin plugin, String term);

/// Searches sources that aren't installed. Each source is its own action;
/// up to [concurrency] run at once and, as one finishes, the next starts, so
/// a slow source never holds up the rest. Results show as they arrive, and
/// [cancel] skips every source that hasn't started.
class UninstalledSearch extends ChangeNotifier {
  UninstalledSearch({required UninstalledSearcher search, this.onError, this.concurrency = 8}) : _search = search;

  final UninstalledSearcher _search;
  final void Function(AvailablePlugin plugin, String term, Object error, StackTrace stack)? onError;
  final int concurrency;

  var _generation = 0;
  var _disposed = false;
  var _running = false;
  String query = '';
  List<UninstalledResult> sources = const [];

  bool get running => _running;
  int get total => sources.length;
  int get finished => sources.where((s) => s.state == UninstalledState.done || s.state == UninstalledState.failed).length;
  List<UninstalledResult> get withResults => [for (final s in sources) if (s.state == UninstalledState.done && s.novels.isNotEmpty) s];
  List<UninstalledResult> get failed => [for (final s in sources) if (s.state == UninstalledState.failed) s];
  int get failedCount => sources.where((s) => s.state == UninstalledState.failed).length;
  int get skippedCount => sources.where((s) => s.state == UninstalledState.skipped).length;

  Future<void> run(String term, List<AvailablePlugin> plugins) async {
    final generation = ++_generation;
    query = term.trim();
    sources = [for (final p in plugins) UninstalledResult(p)];
    _running = query.isNotEmpty && sources.isNotEmpty;
    notifyListeners();
    if (!_running) return;
    var next = 0;
    Future<void> worker() async {
      while (generation == _generation && !_disposed && next < sources.length) {
        final s = sources[next++];
        s.state = UninstalledState.searching;
        notifyListeners();
        try {
          final found = await _search(s.plugin, query);
          if (generation != _generation || _disposed) return;
          s
            ..novels = found
            ..state = UninstalledState.done;
        } catch (e, st) {
          onError?.call(s.plugin, query, e, st);
          if (generation != _generation || _disposed) return;
          s
            ..error = e
            ..state = UninstalledState.failed;
        }
        notifyListeners();
      }
    }

    await Future.wait([for (var i = 0; i < concurrency; i++) worker()]);
    if (generation != _generation || _disposed) return;
    _running = false;
    notifyListeners();
  }

  /// Searches one source again (after a failure), apart from the running window.
  Future<void> retry(UninstalledResult s) async {
    final generation = _generation;
    s
      ..state = UninstalledState.searching
      ..error = null;
    notifyListeners();
    try {
      final found = await _search(s.plugin, query);
      if (generation != _generation || _disposed) return;
      s
        ..novels = found
        ..state = UninstalledState.done;
    } catch (e, st) {
      onError?.call(s.plugin, query, e, st);
      if (generation != _generation || _disposed) return;
      s
        ..error = e
        ..state = UninstalledState.failed;
    }
    notifyListeners();
  }

  /// Stops starting new sources; those already searching are dropped (their answers are ignored).
  void cancel() {
    if (!_running) return;
    _generation++;
    for (final s in sources) {
      if (s.state == UninstalledState.waiting || s.state == UninstalledState.searching) s.state = UninstalledState.skipped;
    }
    _running = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
