import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/services.dart';

enum AppThemeMode { system, light, dark, amoled }

/// Reader typography and colors.
class ReaderSettings {
  const ReaderSettings({
    this.fontSize = 18,
    this.lineHeight = 1.6,
    this.paragraphSpacing = 0.8,
    this.horizontalPadding = 20,
    this.maxLineChars = 70,
    this.serif = false,
    this.justify = false,
    this.theme = ReaderTheme.dark,
    this.disableScrolling = false,
    this.saveChaptersAsRead = true,
  });

  final double fontSize;
  final double lineHeight;

  /// Space between paragraphs, in em.
  final double paragraphSpacing;
  final double horizontalPadding;

  /// Column width cap, in characters, on wide screens.
  final int maxLineChars;
  final bool serif;
  final bool justify;
  final ReaderTheme theme;

  /// Only taps move the text.
  final bool disableScrolling;
  final bool saveChaptersAsRead;

  ReaderSettings copyWith({
    double? fontSize,
    double? lineHeight,
    double? paragraphSpacing,
    double? horizontalPadding,
    int? maxLineChars,
    bool? serif,
    bool? justify,
    ReaderTheme? theme,
    bool? disableScrolling,
    bool? saveChaptersAsRead,
  }) =>
      ReaderSettings(
        fontSize: fontSize ?? this.fontSize,
        lineHeight: lineHeight ?? this.lineHeight,
        paragraphSpacing: paragraphSpacing ?? this.paragraphSpacing,
        horizontalPadding: horizontalPadding ?? this.horizontalPadding,
        maxLineChars: maxLineChars ?? this.maxLineChars,
        serif: serif ?? this.serif,
        justify: justify ?? this.justify,
        theme: theme ?? this.theme,
        disableScrolling: disableScrolling ?? this.disableScrolling,
        saveChaptersAsRead: saveChaptersAsRead ?? this.saveChaptersAsRead,
      );

  Map<String, Object?> toJson() => {
        'fontSize': fontSize,
        'lineHeight': lineHeight,
        'paragraphSpacing': paragraphSpacing,
        'horizontalPadding': horizontalPadding,
        'maxLineChars': maxLineChars,
        'serif': serif,
        'justify': justify,
        'theme': theme.name,
        'disableScrolling': disableScrolling,
        'saveChaptersAsRead': saveChaptersAsRead,
      };

  static ReaderSettings fromJson(Object? json) {
    if (json is! Map) return const ReaderSettings();
    const d = ReaderSettings();
    T read<T>(String k, T fallback) => json[k] is T ? json[k] as T : fallback;
    return ReaderSettings(
      fontSize: (json['fontSize'] as num?)?.toDouble() ?? d.fontSize,
      lineHeight: (json['lineHeight'] as num?)?.toDouble() ?? d.lineHeight,
      paragraphSpacing: (json['paragraphSpacing'] as num?)?.toDouble() ?? d.paragraphSpacing,
      horizontalPadding: (json['horizontalPadding'] as num?)?.toDouble() ?? d.horizontalPadding,
      maxLineChars: (json['maxLineChars'] as num?)?.toInt() ?? d.maxLineChars,
      serif: read('serif', d.serif),
      justify: read('justify', d.justify),
      theme: ReaderTheme.values.firstWhere((t) => t.name == json['theme'], orElse: () => d.theme),
      disableScrolling: read('disableScrolling', d.disableScrolling),
      saveChaptersAsRead: read('saveChaptersAsRead', d.saveChaptersAsRead),
    );
  }
}

enum ReaderTheme {
  light(Color(0xFFFAFAFA), Color(0xFF1F1F1F)),
  sepia(Color(0xFFF4ECD8), Color(0xFF5B4636)),
  dark(Color(0xFF1E1E1E), Color(0xFFD6D6D6)),
  black(Color(0xFF000000), Color(0xFFB8B8B8));

  const ReaderTheme(this.background, this.text);
  final Color background;
  final Color text;
}

const _readerKey = 'reader';
const _themeKey = 'app.theme';

final readerSettingsProvider = StreamProvider<ReaderSettings>((ref) =>
    ref.watch(servicesProvider).db.settingsDao.watchSetting(_readerKey).map(ReaderSettings.fromJson));

final appThemeModeProvider = StreamProvider<AppThemeMode>((ref) => ref
    .watch(servicesProvider)
    .db
    .settingsDao
    .watchSetting(_themeKey)
    .map((v) => AppThemeMode.values.firstWhere((m) => m.name == v, orElse: () => AppThemeMode.system)));

Future<void> saveReaderSettings(WidgetRef ref, ReaderSettings s) =>
    ref.read(servicesProvider).db.settingsDao.setSetting(_readerKey, s.toJson());

Future<void> saveThemeMode(WidgetRef ref, AppThemeMode m) =>
    ref.read(servicesProvider).db.settingsDao.setSetting(_themeKey, m.name);
