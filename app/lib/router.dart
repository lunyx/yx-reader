import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'history/history_screen.dart';
import 'library/categories.dart';
import 'library/global_search.dart';
import 'library/library_screen.dart';
import 'library/updates_screen.dart';
import 'novel/novel_edit_screen.dart';
import 'novel/novel_screen.dart';
import 'reader/reader_screen.dart';
import 'settings/settings_screen.dart';
import 'shell.dart';
import 'settings/log_screen.dart';
import 'settings/storage_screen.dart';
import 'sources/browse_source_screen.dart';
import 'sources/source_preview_screen.dart';
import 'sources/sources_screen.dart';
import 'local/epub_viewer_screen.dart';
import 'local/local_files_screen.dart';
import 'webview/webview_screen.dart';

final rootNavigatorKey = GlobalKey<NavigatorState>();
final scaffoldMessengerKey = GlobalKey<ScaffoldMessengerState>();

final routerProvider = Provider<GoRouter>((ref) => GoRouter(
      navigatorKey: rootNavigatorKey,
      initialLocation: '/library',
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (context, state, shell) => AppShell(shell: shell),
          branches: [
            StatefulShellBranch(routes: [GoRoute(path: '/library', builder: (_, _) => const LibraryScreen())]),
            StatefulShellBranch(routes: [GoRoute(path: updatesLocation, builder: (_, _) => const UpdatesScreen())]),
            StatefulShellBranch(routes: [GoRoute(path: '/history', builder: (_, _) => const HistoryScreen())]),
            StatefulShellBranch(routes: [GoRoute(path: '/browse', builder: (_, _) => const SourcesScreen())]),
            StatefulShellBranch(routes: [
              GoRoute(
                path: '/settings',
                builder: (_, _) => const SettingsScreen(),
                // Inside the tab, so Back returns to Settings.
                routes: [
                  GoRoute(path: 'log', builder: (_, _) => const LogScreen()),
                  GoRoute(path: 'storage', builder: (_, _) => const StorageScreen()),
                ],
              ),
            ]),
          ],
        ),
        GoRoute(
          path: '/source/:pluginId',
          builder: (_, s) => BrowseSourceScreen(pluginId: s.pathParameters['pluginId']!),
        ),
        GoRoute(path: librarySearchLocation, builder: (_, _) => const LibrarySearchScreen()),
        GoRoute(path: categoriesLocation, builder: (_, _) => const CategoriesScreen()),
        GoRoute(path: '/edit-novel', builder: (_, s) => NovelEditScreen(novelId: s.uri.queryParameters['id']!)),
        GoRoute(path: '/search', builder: (_, s) => GlobalSearchScreen(query: s.uri.queryParameters['q'] ?? '')),
        GoRoute(
          path: '/novel',
          builder: (_, s) => NovelScreen(
            pluginId: s.uri.queryParameters['plugin']!,
            path: s.uri.queryParameters['path']!,
          ),
        ),
        GoRoute(
          path: '/reader/:novelId',
          builder: (_, s) => ReaderScreen(
            // Chapter jumps replace the reader with another reader; the key
            // guarantees a fresh screen for each chapter, whatever page the
            // replacement lands on.
            key: ValueKey(s.uri.toString()),
            novelId: s.pathParameters['novelId']!,
            chapterPath: s.uri.queryParameters['chapter']!,
            fromStart: s.uri.queryParameters['from'] == 'start',
            atTts: s.uri.queryParameters['at'] == 'tts',
          ),
        ),
        GoRoute(
          // A novel from a source that isn't installed (opened with SourcePreviewArgs as extra).
          path: '/preview',
          builder: (_, s) => s.extra is SourcePreviewArgs
              ? SourcePreviewScreen(args: s.extra! as SourcePreviewArgs)
              : const Scaffold(body: Center(child: Text('Nothing to show.'))),
        ),
        GoRoute(path: '/local/files', builder: (_, s) => LocalFilesScreen(sourceId: s.uri.queryParameters['folder'] ?? 'local')),
        GoRoute(
          path: '/original',
          builder: (_, s) => EpubViewerScreen(
            sourceId: s.uri.queryParameters['folder'] ?? 'local',
            novel: s.uri.queryParameters['novel']!,
            file: s.uri.queryParameters['file']!,
            chapterKey: s.uri.queryParameters['key'],
          ),
        ),
        GoRoute(
          path: '/webview',
          builder: (_, s) => WebViewScreen(
            url: s.uri.queryParameters['url']!,
            pluginId: s.uri.queryParameters['plugin'],
          ),
        ),
      ],
    ));

/// A novel from a source that isn't installed: push with `extra: SourcePreviewArgs`.
const previewLocation = '/preview';

/// Manage categories.
const categoriesLocation = '/categories';

/// Edit a novel's title, cover and categories.
String editNovelLocation(String novelId) => Uri(path: '/edit-novel', queryParameters: {'id': novelId}).toString();

/// Searching the library.
const librarySearchLocation = '/library-search';

/// Searching all installed sources.
String searchLocation(String query) => Uri(path: '/search', queryParameters: {'q': query}).toString();

/// Locations with their query parameters encoded.
String novelLocation(String pluginId, String path) =>
    Uri(path: '/novel', queryParameters: {'plugin': pluginId, 'path': path}).toString();
/// [fromStart] opens the chapter at its top instead of the saved position
/// (e.g. revisiting an old chapter).
/// The Updates tab.
const updatesLocation = '/updates';

/// Not a screen: "what TTS is reading" (the media notification tapped), opened as the reader at
/// its sentence while TTS is on (see AppEventsListener).
const ttsLocation = '/tts';

/// The reader at [chapterPath]. [atTts]: going back to where you are (Continue, History,
/// History): while TTS reads the novel, the reader opens at its sentence and leaves it alone.
String readerLocation(String novelId, String chapterPath, {bool fromStart = false, bool atTts = false}) => Uri(
    path: '/reader/$novelId',
    queryParameters: {'chapter': chapterPath, if (fromStart) 'from': 'start', if (atTts) 'at': 'tts'}).toString();
/// A book folder's file navigator.
String localFilesLocation(String sourceId) => Uri(path: '/local/files', queryParameters: {'folder': sourceId}).toString();

/// A book folder novel's EPUB as the publisher made it, at [key] (a chapter's place in the file) or the start.
String viewOriginalLocation(String sourceId, String novelFolder, String fileName, {String? key}) =>
    Uri(path: '/original', queryParameters: {'folder': sourceId, 'novel': novelFolder, 'file': fileName, 'key': ?key}).toString();

String webViewLocation(String url, {String? pluginId}) =>
    Uri(path: '/webview', queryParameters: {'url': url, 'plugin': ?pluginId}).toString();
