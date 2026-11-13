import 'dart:collection';
import 'dart:io';

import 'package:flutter/foundation.dart';

enum LogLevel { debug, info, warn, error }

/// Where an entry comes from (used for filtering).
enum LogSource { network, plugin, reader, browser, app }

class LogEntry {
  LogEntry(this.time, this.level, this.source, this.message, {this.details});
  final DateTime time;
  final LogLevel level;
  final LogSource source;
  final String message;
  final String? details;

  String format() {
    final t = time.toIso8601String().substring(11, 23);
    final d = details == null ? '' : '\n    ${details!.replaceAll('\n', '\n    ')}';
    return '$t ${level.name.toUpperCase().padRight(5)} ${source.name.padRight(7)} $message$d';
  }
}

/// In-memory app log. Warnings and errors are always kept (a small buffer),
/// so a failure can be inspected after the fact; everything else is only
/// recorded while debug logging is on. Debug logging resets when the app
/// restarts, so it can't be left on by accident.
///
/// Secrets are masked before anything is stored (see [redact]).
class AppLog extends ChangeNotifier {
  AppLog({this.capacity = 3000, this.alwaysKept = 300});

  final int capacity;
  final int alwaysKept;
  final _entries = ListQueue<LogEntry>();
  var _debug = false;

  bool get debugEnabled => _debug;
  set debugEnabled(bool v) {
    if (_debug == v) return;
    _debug = v;
    add(LogLevel.info, LogSource.app, 'Debug logging ${v ? 'on (until restart)' : 'off'}');
    notifyListeners();
  }

  List<LogEntry> get entries => List.unmodifiable(_entries);

  void add(LogLevel level, LogSource source, String message, {Object? details}) {
    final important = level.index >= LogLevel.warn.index;
    if (!important && !_debug && !(level == LogLevel.info && source == LogSource.app)) return;
    _entries.add(LogEntry(DateTime.now(), level, source, redact(message), details: details == null ? null : redact('$details')));
    final limit = _debug ? capacity : alwaysKept;
    while (_entries.length > limit) {
      _entries.removeFirst();
    }
    if (kDebugMode) debugPrint('[${source.name}] $message');
    notifyListeners();
  }

  void debug(LogSource s, String m, {Object? details}) => add(LogLevel.debug, s, m, details: details);
  void info(LogSource s, String m, {Object? details}) => add(LogLevel.info, s, m, details: details);
  void warn(LogSource s, String m, {Object? details}) => add(LogLevel.warn, s, m, details: details);
  void error(LogSource s, String m, {Object? error, StackTrace? stack}) =>
      add(LogLevel.error, s, m, details: [if (error != null) '$error', if (stack != null) '$stack'].join('\n'));

  void clear() {
    _entries.clear();
    notifyListeners();
  }

  /// Plain-text export with a header describing the app and device.
  String export({required String appVersion}) {
    final b = StringBuffer()
      ..writeln('yx reader $appVersion log')
      ..writeln('Exported ${DateTime.now().toIso8601String()}')
      ..writeln('${Platform.operatingSystem} ${Platform.operatingSystemVersion} · ${Platform.localeName} · Dart ${Platform.version.split(' ').first}')
      ..writeln('Debug logging: ${_debug ? 'on' : 'off (warnings, errors and app events only)'}')
      ..writeln('Secrets (auth headers, cookies, tokens) are masked.')
      ..writeln();
    for (final e in _entries) {
      b.writeln(e.format());
    }
    return b.toString();
  }

  static String _mask(String s) => s.length <= 8 ? '***' : '${s.substring(0, 6)}… (${s.length} chars)';

  static final _bearer = RegExp(r'(Bearer\s+)([A-Za-z0-9._~+/=-]{8,})', caseSensitive: false);
  static final _headerSecret = RegExp(r'((?:authorization|cookie|set-cookie|x-[a-z-]*token)\s*[:=]\s*)([^\n]+)', caseSensitive: false);
  static final _queryToken = RegExp(r'([?&](?:token|access_token|refresh_token|id_token|key|api_key|apikey|auth|session|sid|sig|signature)=)([^&#\s]+)', caseSensitive: false);
  static final _jwt = RegExp(r'\beyJ[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{5,}\b');

  /// Masks auth headers, cookies, bearer tokens, JWTs and token-like URL
  /// parameters. URLs, statuses and messages otherwise stay readable.
  static String redact(String s) => s
      .replaceAllMapped(_headerSecret, (m) => '${m[1]}${_mask(m[2]!)}')
      .replaceAllMapped(_bearer, (m) => '${m[1]}${_mask(m[2]!)}')
      .replaceAllMapped(_jwt, (m) => _mask(m[0]!))
      .replaceAllMapped(_queryToken, (m) => '${m[1]}${_mask(m[2]!)}');
}
