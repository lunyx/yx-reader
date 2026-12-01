import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:plugin_host/plugin_host.dart';
import 'package:plugin_services/plugin_services.dart';
import 'package:storage/storage.dart';

import '../library/library_updater.dart';
import '../webview/session_renewer.dart';
import 'chrome_version.dart';
import 'login.dart';
import '../novel/download_queue.dart';
import '../novel/novel_service.dart';
import 'activity_notification.dart';
import 'app_log.dart';
import 'blocked_notes.dart';
import 'cloudflare_solver.dart';
import 'cover_cache.dart';
import 'keep_alive.dart';
import 'network_status.dart';
import 'storage_manager.dart';
import '../settings/app_settings.dart';
import '../book_folders/book_folders.dart';
import '../book_folders/folder_access.dart';
import '../novel/image_store.dart';
import '../book_folders/book_folder_source.dart';
import '../sources/plugin_manager.dart';
import 'user_agent.dart';
import 'webview_cookie_store.dart';

export 'package:plugin_services/plugin_services.dart' show CookieStore, MemoryCookieStore;

/// Everything long-lived, created once at startup.
class AppServices {
  AppServices._(this.db, this.host, this.sources, this.bookFolders, this.images, this.hostServices, this.sessions, this.plugins, this.novels, this.challenges, this.log, this.http, this.covers, this.downloads, this.updater, this._activity, this.keepAlive, this.storage, this.blockedNotes, this.network, this.renewer);

  final AppDatabase db;
  final PluginHost host;

  /// Calls to a source by id: plugins through [host], or a book folder.
  final SourceRouter sources;

  /// The book folders: their records, and their sources (the router sends calls to them).
  final BookFolders bookFolders;
  final AppHostServices hostServices;
  final SessionStore sessions;

  /// Renews a saved login that has run out (see [SessionRenewer]).
  final SessionRenewer renewer;
  final PluginManager plugins;
  final NovelService novels;

  /// Cloudflare challenges hit by plugin requests (the UI offers the WebView).
  final Stream<CloudflareChallenge> challenges;

  /// App log (debug logging toggle, viewer, export).
  final AppLog log;

  /// Plugin HTTP (shared by plugins, repositories and covers).
  final PluginHttpClient http;
  final CoverCache covers;

  /// Manual chapter downloads (in-memory queue).
  final DownloadQueue downloads;
  /// Library updates (the Updates tab).
  final LibraryUpdater updater;
  final ActivityNotification _activity;

  /// Background keep-alive and notifications (taps open routes in the app).
  final BackgroundKeepAlive keepAlive;

  /// Disk usage and cleanup (Settings > Storage).
  final StorageManager storage;

  /// Chapter images: shown, and kept with saved chapters.
  final ImageStore images;

  /// Sources whose last request hit a Cloudflare check with the solver unreachable (explains their error).
  final BlockedNotes blockedNotes;

  /// Whether the device has a network (airplane mode skips and pauses work).
  final NetworkStatus network;

  String get userAgent => defaultUserAgent();

  static Future<AppServices> start() async {
    final dataDir = await getApplicationSupportDirectory();
    final dbFile = File('${dataDir.path}/yx_reader.db');
    return create(
      db: AppDatabase.open(dbFile),
      databaseFile: dbFile,
      dataDir: dataDir,
      cookies: WebViewCookieStore(),
    );
  }

  /// Wires the services together; [start] uses device paths, tests pass their own.
  static Future<AppServices> create({
    required AppDatabase db,
    required Directory dataDir,
    required CookieStore cookies,
    File? databaseFile,
    bool scheduleCleanup = true,
    AppLog? log,
    BackgroundKeepAlive? keepAlive,
    NetworkStatus? network,
    FolderAccess? folderAccess,
    SecretStore? secrets,
    WebDavFactory? webDav,
    HiddenBrowser? hiddenBrowser,
  }) async {
    final appLog = log ?? AppLog();
    await ChromeVersion.load(db); // the user agent's Chrome version, as the WebView last said
    final challenges = StreamController<CloudflareChallenge>.broadcast();
    final blockedNotes = BlockedNotes();
    final networkStatus = network ?? PlatformNetworkStatus();
    Future<SolverSettings> solverSettings() async => SolverSettings.fromJson(await db.settingsDao.getSetting(solverSettingKey));
    final solver = CloudflareSolver(baseUrl: () async => (await solverSettings()).url);
    final http = PluginHttpClient(
      solver: solver.solve,
      isOnline: () => networkStatus.online,
      // Set but unreachable (away from home): skip the web view prompt if the user asked to.
      suppressPrompt: () async => (await solver.setButUnreachable) && (await solverSettings()).quietWhenUnreachable,
      cookies: cookies,
      userAgent: defaultUserAgent,
      plainUserAgent: plainUserAgent,
      onChallenge: (c) {
        appLog.warn(LogSource.network, 'Cloudflare challenge at ${c.url}${c.pluginId == null ? '' : ' (${c.pluginId})'}');
        challenges.add(c);
      },
      onLog: (e) {
        final who = e.pluginId == null ? '' : '[${e.pluginId}] ';
        final ms = e.duration.inMilliseconds;
        if (e.error != null) {
          appLog.warn(LogSource.network, '$who${e.method} ${e.url} failed after $ms ms', details: e.error);
        } else if (e.status == null) {
          // Not a response: a note only (the web view prompt was skipped because the solver is unreachable).
          if (e.note != null && e.note!.contains('prompt skipped')) blockedNotes.add(e.pluginId);
          appLog.warn(LogSource.network, '$who${e.method} ${e.url}: ${e.note}');
        } else {
          final level = (e.status ?? 0) >= 400 || e.note != null ? LogLevel.warn : LogLevel.debug;
          final cookies = e.cookieNames.isEmpty ? '' : ', cookies sent: ${e.cookieNames.join(', ')}';
          final note = e.note == null ? '' : ' (${e.note})';
          appLog.add(level, LogSource.network, '$who${e.method} ${e.url} → ${e.status} in $ms ms, ${e.bytes} bytes$cookies$note');
          if (e.details != null) appLog.debug(LogSource.network, '$who${e.method} ${e.url} → ${e.status}: details', details: e.details);
        }
      },
    );
    final sessions = SessionStore(db.pluginDataDao);
    PluginHost? hostRef;
    final hostServices = AppHostServices(
      db: db,
      http: http,
      sessions: sessions,
      siteOf: (id) => hostRef?.metadata(id)?.site,
    );
    final host = hostRef = await PluginHost.start(services: hostServices);
    host.logs.listen((r) => appLog.add(
          switch (r.level) { 'error' => LogLevel.error, 'warn' => LogLevel.warn, 'host' => LogLevel.info, _ => LogLevel.debug },
          LogSource.plugin,
          '[${r.pluginId}] ${r.message}',
        ));
    final plugins = PluginManager(db: db, host: host, http: http);
    final access = folderAccess ?? FolderAccess.forPlatform();
    final bookFolders = BookFolders(
        db: db,
        deviceAccess: access,
        secrets: secrets,
        webDav: webDav,
        onLog: (m) => appLog.info(LogSource.app, m),
        onDebug: (m) => appLog.debug(LogSource.app, m),
        onWarn: (m) => appLog.warn(LogSource.app, m));
    final sources = SourceRouter(plugins: host, bookFolders: bookFolders);
    final images = ImageStore(db: db, dir: Directory('${dataDir.path}/images'), http: http, log: appLog)..bookImageBytes = bookFolders.imageBytes;
    final novels = NovelService(db: db, plugins: plugins, sources: sources, bookFolders: bookFolders, images: images, downloadsDir: Directory('${dataDir.path}/downloads'));
    final downloads = DownloadQueue(
        download: novels.downloadChapter, log: appLog, isOnline: () => networkStatus.online, onlineChanges: networkStatus.changes);
    final alive = keepAlive ?? BackgroundKeepAlive.forPlatform();
    // A saved login that has run out is renewed before its source's novels are checked.
    final renewer = SessionRenewer(
      sessions: sessions,
      siteOf: (id) async => (await db.sourcesDao.watchInstalledPlugins().first).where((p) => p.pluginId == id).firstOrNull?.site,
      userAgent: defaultUserAgent,
      log: appLog,
      browser: hiddenBrowser,
    );
    final loginNotifier = LoginNotifier(db: db, sessions: sessions, keepAlive: alive);
    final updater = LibraryUpdater(
      db: db,
      refresh: novels.refreshAndCount,
      log: appLog,
      isOnline: () => networkStatus.online,
      // A server book folder away from home, offline or on mobile data is left out quietly.
      skipSource: (id) async => isBookFolder(id) ? bookFolders.updateSkipReason(id, online: networkStatus.online, metered: networkStatus.metered) : null,
      // The app's own check: a login that can't be renewed is a notification, once.
      prepareSource: (id) async {
        if (await renewer.renewIfNeeded(id) == Renewal.failed) await loginNotifier.expired(id);
      },
    );
    // Reading or refreshing a novel by hand: renew a login that ran out first (a bit less patiently), say nothing here.
    novels.prepareSource = (id) async => await renewer.renewIfNeeded(id, timeout: const Duration(seconds: 12)) == Renewal.renewed;
    // Automatic download follows "new chapters found", whoever found them: a
    // library update, a manual refresh or a refresh on open. Novels you've
    // started only.
    novels.onChaptersToDownload = (novel, paths) async {
      final settings = UpdateSettings.fromJson(await db.settingsDao.getSetting(updateSettingsKey));
      if (!settings.autoDownload || await db.libraryDao.continueChapter(novel.id) == null) return;
      final downloadable = await novels.downloadablePaths(novel.id, paths);
      if (downloadable.isNotEmpty) downloads.enqueue(novel, downloadable);
    };
    final activity = ActivityNotification(downloads, updater, alive, appLog);
    final covers = CoverCache(dir: Directory('${dataDir.path}/covers'), http: http)..bookImageBytes = bookFolders.imageBytes;
    await covers.warm();
    final storage = StorageManager(db: db, novels: novels, covers: covers, images: images, databaseFile: databaseFile, log: appLog);
    novels.onLog = (m) => appLog.info(LogSource.app, m);
    // No repository is added by default: users add the ones they want
    // (Browse > Repositories); the app ships no plugin source.
    if (scheduleCleanup) {
      // Background cleanup shortly after start (see docs/architecture/schema.md).
      Timer(const Duration(minutes: 1), () async {
        try {
          await storage.cleanStaleSaved(); // first: a novel left with nothing saved can then be cleaned up
          await db.maintenanceDao.cleanUp();
          await covers.trim();
          await storage.cleanOrphans();
        } catch (e, st) {
          appLog.error(LogSource.app, 'Background cleanup failed', error: e, stack: st);
        }
      });
    }
    appLog.info(LogSource.app, 'Started');
    unawaited(ChromeVersion.refresh(db, log: appLog)); // at most weekly; the next requests use it
    return AppServices._(db, host, sources, bookFolders, images, hostServices, sessions, plugins, novels, challenges.stream, appLog, http, covers, downloads, updater, activity, alive, storage, blockedNotes, networkStatus, renewer);
  }

  Future<void> dispose() async {
    _activity.dispose();
    updater.dispose();
    downloads.dispose();
    network.dispose();
    await host.dispose();
    await hostServices.dispose();
    await db.close();
  }
}

/// Overridden in main() with the started services.
final servicesProvider = Provider<AppServices>((ref) => throw UnimplementedError('servicesProvider not overridden'));
