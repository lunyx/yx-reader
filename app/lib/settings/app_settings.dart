import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/cloudflare_solver.dart' show SolverSettings, solverSettingKey;
import '../core/services.dart';

enum AppThemeMode { system, light, dark, amoled }

/// What the reader does with images in chapters.
enum ImageMode {
  always('Always show'),
  link('Show a link'),
  hide('Hide all');

  const ImageMode(this.label);
  final String label;
}

/// Reader typography, colors and display options.
class ReaderSettings {
  const ReaderSettings({
    this.fontSize = 18,
    this.lineHeight = 1.6,
    this.paragraphSpacing = 0.8,
    this.horizontalPadding = 20,
    this.verticalPadding = 0,
    this.maxLineChars = 70,
    this.serif = false,
    this.justify = false,
    this.theme = ReaderTheme.dark,
    this.customBackground,
    this.customText,
    this.disableScrolling = false,
    this.saveChaptersAsRead = true,
    this.saveChaptersOutsideLibrary = false,
    this.imageMode = ImageMode.always,
    this.shortcuts = true,
    this.fullscreen = true,
    this.showProgress = true,
    this.hideNotes = true,
    this.accentColor,
  });

  final double fontSize;
  final double lineHeight;

  /// Space between paragraphs, in em.
  final double paragraphSpacing;
  final double horizontalPadding;

  /// Space kept clear at the top and bottom of the screen; text scrolls between.
  final double verticalPadding;

  /// Column width cap, in characters, on wide screens.
  final int maxLineChars;
  final bool serif;
  final bool justify;
  /// The selected color preset; [customBackground] / [customText] override
  /// its colors, and resetting one goes back to the preset's.
  final ReaderTheme theme;
  final Color? customBackground;
  final Color? customText;

  Color get background => customBackground ?? theme.background;
  Color get text => customText ?? theme.text;

  /// Only taps move the text.
  final bool disableScrolling;
  final bool saveChaptersAsRead;

  /// Also save the chapters of novels that are not in the library (opened to
  /// preview). Off by default; only matters while [saveChaptersAsRead] is on.
  final bool saveChaptersOutsideLibrary;

  /// Images in chapters: shown, a tap-to-show link, or hidden. For every source, book folders included.
  final ImageMode imageMode;

  /// Keys and buttons turn pages (see [shortcutGroups]) while
  /// reading without the controls shown. One switch for all of them.
  final bool shortcuts;

  /// Whether a chapter opened now is saved, by whether its novel is in the library.
  bool savesChapter({required bool inLibrary}) => saveChaptersAsRead && (inLibrary || saveChaptersOutsideLibrary);

  /// Hide the status and navigation bars while reading. When off, the text
  /// stays clear of them (and of camera cutouts).
  final bool fullscreen;

  /// Footer with the chapter name and progress through it.
  final bool showProgress;

  /// Leave out chapter notes whose markers open them in a popup.
  final bool hideNotes;

  /// Accent for note markers like [1] and search highlights; null picks one
  /// automatically from the background ([autoAccentColor]).
  final Color? accentColor;

  Color get accent => accentColor ?? autoAccentColor(background, text);

  ReaderSettings copyWith({
    double? fontSize,
    double? lineHeight,
    double? paragraphSpacing,
    double? horizontalPadding,
    double? verticalPadding,
    int? maxLineChars,
    bool? serif,
    bool? justify,
    bool? disableScrolling,
    bool? saveChaptersAsRead,
    bool? saveChaptersOutsideLibrary,
    ImageMode? imageMode,
    bool? shortcuts,
    bool? fullscreen,
    bool? showProgress,
    bool? hideNotes,
    Color? accentColor,
    bool automaticAccent = false,
    ReaderTheme? theme,
    Color? customBackground,
    Color? customText,
    bool presetBackground = false,
    bool presetText = false,
  }) =>
      ReaderSettings(
        fontSize: fontSize ?? this.fontSize,
        lineHeight: lineHeight ?? this.lineHeight,
        paragraphSpacing: paragraphSpacing ?? this.paragraphSpacing,
        horizontalPadding: horizontalPadding ?? this.horizontalPadding,
        verticalPadding: verticalPadding ?? this.verticalPadding,
        maxLineChars: maxLineChars ?? this.maxLineChars,
        serif: serif ?? this.serif,
        justify: justify ?? this.justify,
        theme: theme ?? this.theme,
        customBackground: presetBackground ? null : customBackground ?? this.customBackground,
        customText: presetText ? null : customText ?? this.customText,
        disableScrolling: disableScrolling ?? this.disableScrolling,
        saveChaptersAsRead: saveChaptersAsRead ?? this.saveChaptersAsRead,
        saveChaptersOutsideLibrary: saveChaptersOutsideLibrary ?? this.saveChaptersOutsideLibrary,
        imageMode: imageMode ?? this.imageMode,
        shortcuts: shortcuts ?? this.shortcuts,
        fullscreen: fullscreen ?? this.fullscreen,
        showProgress: showProgress ?? this.showProgress,
        hideNotes: hideNotes ?? this.hideNotes,
        accentColor: automaticAccent ? null : accentColor ?? this.accentColor,
      );

  /// Settings that change how text wraps; changing any of them reflows the
  /// chapter, after which the reader returns to the same place.
  Object get layoutSignature => (fontSize, lineHeight, paragraphSpacing, horizontalPadding, maxLineChars, serif, justify, hideNotes);

  Map<String, Object?> toJson() => {
        'fontSize': fontSize,
        'lineHeight': lineHeight,
        'paragraphSpacing': paragraphSpacing,
        'horizontalPadding': horizontalPadding,
        'verticalPadding': verticalPadding,
        'maxLineChars': maxLineChars,
        'serif': serif,
        'justify': justify,
        'theme': theme.name,
        'customBackground': customBackground?.toARGB32(),
        'customText': customText?.toARGB32(),
        'disableScrolling': disableScrolling,
        'saveChaptersAsRead': saveChaptersAsRead,
        'saveChaptersOutsideLibrary': saveChaptersOutsideLibrary,
        'imageMode': imageMode.name,
        'shortcuts': shortcuts,
        'fullscreen': fullscreen,
        'showProgress': showProgress,
        'hideNotes': hideNotes,
        'accentColor': accentColor?.toARGB32(),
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
      verticalPadding: (json['verticalPadding'] as num?)?.toDouble() ?? d.verticalPadding,
      maxLineChars: (json['maxLineChars'] as num?)?.toInt() ?? d.maxLineChars,
      serif: read('serif', d.serif),
      justify: read('justify', d.justify),
      theme: ReaderTheme.values.where((t) => t.name == json['theme']).firstOrNull ?? d.theme,
      customBackground: json['customBackground'] is int ? Color(json['customBackground'] as int) : null,
      customText: json['customText'] is int ? Color(json['customText'] as int) : null,
      disableScrolling: read('disableScrolling', d.disableScrolling),
      saveChaptersAsRead: read('saveChaptersAsRead', d.saveChaptersAsRead),
      saveChaptersOutsideLibrary: read('saveChaptersOutsideLibrary', d.saveChaptersOutsideLibrary),
      imageMode: ImageMode.values.where((m) => m.name == json['imageMode']).firstOrNull ?? d.imageMode,
      shortcuts: read('shortcuts', d.shortcuts),
      fullscreen: read('fullscreen', d.fullscreen),
      showProgress: read('showProgress', d.showProgress),
      hideNotes: read('hideNotes', d.hideNotes),
      accentColor: json['accentColor'] is int ? Color(json['accentColor'] as int) : null,
    );
  }
}

/// Color presets: starting points for the custom colors.
enum ReaderTheme {
  light('Light', Color(0xFFFAFAFA), Color(0xFF1F1F1F)),
  sepia('Sepia', Color(0xFFF4ECD8), Color(0xFF5B4636)),
  gray('Gray', Color(0xFF3A3A3C), Color(0xFFE5E5EA)),
  dark('Dark', Color(0xFF1E1E1E), Color(0xFFD6D6D6)),
  black('Black', Color(0xFF000000), Color(0xFFB8B8B8));

  const ReaderTheme(this.label, this.background, this.text);
  final String label;
  final Color background;
  final Color text;
}

/// WCAG contrast ratio between two colors (1–21; 4.5+ is comfortable for body text).
/// The automatic accent: a blue that stands out from the text on [background]: light on dark
/// backgrounds, deep on light ones, with at least 3:1 contrast (the usual
/// minimum for small accents); else the text color.
Color autoAccentColor(Color background, Color text) {
  final dark = background.computeLuminance() < 0.3;
  final candidates = dark
      ? const [Color(0xFF8AB4F8), Color(0xFFA8C7FA), Color(0xFFD3E3FD)]
      : const [Color(0xFF1A57C9), Color(0xFF0B3D91), Color(0xFF062A66)];
  for (final c in candidates) {
    if (contrastRatio(c, background) >= 3) return c;
  }
  return text;
}

double contrastRatio(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  final hi = la > lb ? la : lb, lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

/// Settings key for [ReaderSettings].
const readerSettingsKey = 'reader';
const _themeKey = 'app.theme';

final readerSettingsProvider = StreamProvider<ReaderSettings>((ref) =>
    ref.watch(servicesProvider).db.settingsDao.watchSetting(readerSettingsKey).map(ReaderSettings.fromJson));

final appThemeModeProvider = StreamProvider<AppThemeMode>((ref) => ref
    .watch(servicesProvider)
    .db
    .settingsDao
    .watchSetting(_themeKey)
    .map((v) => AppThemeMode.values.firstWhere((m) => m.name == v, orElse: () => AppThemeMode.system)));

Future<void> saveReaderSettings(WidgetRef ref, ReaderSettings s) =>
    ref.read(servicesProvider).db.settingsDao.setSetting(readerSettingsKey, s.toJson());

Future<void> saveThemeMode(WidgetRef ref, AppThemeMode m) =>
    ref.read(servicesProvider).db.settingsDao.setSetting(_themeKey, m.name);

/// How library updates behave.
class UpdateSettings {
  const UpdateSettings({this.intervalHours = 0, this.skipCompleted = true, this.skipNotStarted = true, this.autoDownload = false});

  /// Check for new chapters automatically every this many hours (0: off):
  /// when the app starts or comes back to the front and the last check is
  /// older than that.
  final int intervalHours;
  bool get automatic => intervalHours > 0;
  Duration get interval => Duration(hours: intervalHours);

  /// Don't check novels whose source says they're finished.
  final bool skipCompleted;

  /// Don't check novels you haven't started reading.
  final bool skipNotStarted;

  /// Download the new chapters of novels you've started (not locked ones).
  final bool autoDownload;

  UpdateSettings copyWith({int? intervalHours, bool? skipCompleted, bool? skipNotStarted, bool? autoDownload}) => UpdateSettings(
        autoDownload: autoDownload ?? this.autoDownload,
        intervalHours: intervalHours ?? this.intervalHours,
        skipCompleted: skipCompleted ?? this.skipCompleted,
        skipNotStarted: skipNotStarted ?? this.skipNotStarted,
      );

  Map<String, Object?> toJson() =>
      {'intervalHours': intervalHours, 'skipCompleted': skipCompleted, 'skipNotStarted': skipNotStarted, 'autoDownload': autoDownload};

  static UpdateSettings fromJson(Object? json) {
    if (json is! Map) return const UpdateSettings();
    const d = UpdateSettings();
    return UpdateSettings(
      intervalHours: json['intervalHours'] is int && (json['intervalHours'] as int) >= 0 ? json['intervalHours'] as int : d.intervalHours,
      skipCompleted: json['skipCompleted'] is bool ? json['skipCompleted'] as bool : d.skipCompleted,
      skipNotStarted: json['skipNotStarted'] is bool ? json['skipNotStarted'] as bool : d.skipNotStarted,
      autoDownload: json['autoDownload'] is bool ? json['autoDownload'] as bool : d.autoDownload,
    );
  }
}

/// Settings key for [UpdateSettings].
const updateSettingsKey = 'libraryUpdate';

final updateSettingsProvider = StreamProvider<UpdateSettings>(
    (ref) => ref.watch(servicesProvider).db.settingsDao.watchSetting(updateSettingsKey).map(UpdateSettings.fromJson));

Future<void> saveUpdateSettings(WidgetRef ref, UpdateSettings s) =>
    ref.read(servicesProvider).db.settingsDao.setSetting(updateSettingsKey, s.toJson());

/// What the library is ordered by.
enum LibrarySortKey {
  title('Title'),
  lastRead('Last read'),
  newestChapter('Newest chapter found'),
  unread('Unread chapters'),
  dateAdded('Date added'),
  chapters('Total chapters');

  const LibrarySortKey(this.label);
  final String label;
}

class LibrarySort {
  const LibrarySort({this.key = LibrarySortKey.title, this.ascending = true});
  final LibrarySortKey key;
  final bool ascending;

  Map<String, Object?> toJson() => {'key': key.name, 'ascending': ascending};

  static LibrarySort fromJson(Object? json) {
    if (json is! Map) return const LibrarySort();
    return LibrarySort(
      key: LibrarySortKey.values.where((k) => k.name == json['key']).firstOrNull ?? LibrarySortKey.title,
      ascending: json['ascending'] is bool ? json['ascending'] as bool : true,
    );
  }
}

const librarySortKey = 'librarySort';

final librarySortProvider = StreamProvider<LibrarySort>(
    (ref) => ref.watch(servicesProvider).db.settingsDao.watchSetting(librarySortKey).map(LibrarySort.fromJson));

Future<void> saveLibrarySort(WidgetRef ref, LibrarySort s) =>
    ref.read(servicesProvider).db.settingsDao.setSetting(librarySortKey, s.toJson());

/// The Cloudflare solver's settings (a Byparr server).
final solverSettingsProvider = StreamProvider<SolverSettings>(
    (ref) => ref.watch(servicesProvider).db.settingsDao.watchSetting(solverSettingKey).map(SolverSettings.fromJson));

Future<void> saveSolverSettings(WidgetRef ref, SolverSettings s) =>
    ref.read(servicesProvider).db.settingsDao.setSetting(solverSettingKey, s.toJson());
