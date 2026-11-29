import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart' show GoRouterHelper;
import 'package:storage/storage.dart';

import '../core/app_log.dart';
import '../core/login.dart';
import '../core/services.dart';
import '../core/volume_keys.dart';
import '../core/widgets.dart';
import '../settings/app_settings.dart';
import '../novel/novel_screen.dart' show findChapter;
import '../novel/novel_service.dart' show isLockedChapter;
import '../book_folders/book_folder_source.dart' show isBookFolder;
import '../novel/sections.dart';
import '../router.dart';
import '../tts/pronunciations.dart';
import '../tts/tts_controller.dart';
import '../tts/tts_settings.dart';
import 'content.dart';
import 'reader_image.dart';
import 'reader_settings_panel.dart';
import 'reading_position.dart';
import 'reading_session.dart';

/// One continuous column across chapters (see docs/architecture/reader.md):
/// previous and next chapters preloaded, tap zones page by a screenful snapped
/// to a line, a chapter is marked read once the next chapter's text is visible,
/// and the position is saved as a text anchor.
class ReaderScreen extends ConsumerStatefulWidget {
  const ReaderScreen({super.key, required this.novelId, required this.chapterPath, this.fromStart = false, this.atTts = false});
  final String novelId;
  final String chapterPath;

  /// Open at the top of the chapter, not its saved position.
  final bool fromStart;

  /// Going back to where you are (Continue, History): while TTS reads this novel, open
  /// at its sentence and leave it alone. Otherwise (a chapter picked, a jump in the reader) TTS
  /// moves to the page that opens.
  final bool atTts;

  @override
  ConsumerState<ReaderScreen> createState() => _ReaderScreenState();
}

/// A search match: chapter index, block index and [start, end) in the block's text.
typedef _Hit = ({int chapter, int block, int start, int end});

typedef _BlockId = (int chapter, int block);

class _ReaderScreenState extends ConsumerState<ReaderScreen> with WidgetsBindingObserver {
  final _scroll = ScrollController();
  var _centerKey = GlobalKey(debugLabel: 'reader-center');
  final _viewportKey = GlobalKey(debugLabel: 'reader-viewport');
  final _blocks = <_BlockId, _BlockViewState>{};
  /// The novel's chapters and their loading, shared with TTS when it reads this novel.
  ReadingSession? _session;
  StreamSubscription<int>? _sessionChanges;
  Map<int, LoadedChapter> get _loaded => _session?.loaded ?? const {};

  NovelRow? _novel;

  /// The novel's chapters are grouped by section: the column is one section,
  /// ending with a card instead of running into the next one.
  var _grouped = false;
  final _endKey = GlobalKey(debugLabel: 'reader-end');
  List<ChapterWithState> _chapters = const [];
  late int _start; // chapter the column is centred on
  var _startBlock = 0; // first block of the centre sliver
  var _startInBlock = 0; // character offset to restore inside it
  var _current = -1;
  var _chrome = false;

  /// The header and footer came in because a mouse or stylus hovered where they are: moving off
  /// them hides them again (shown by a tap, they stay).
  var _chromeByHover = false;

  /// Last known reading position at the top of the viewport; the reader
  /// returns here after a reflow (fold/unfold, rotation, font changes).
  ({int chapter, int block, int inBlock})? _lastTop;

  /// The app's TTS (see docs/architecture/tts.md); it outlives this screen.
  late final TtsController _tts = ref.read(ttsControllerProvider);
  Object? _layoutSignature;
  var _reanchoring = false;
  var _progress = 0.0;
  Object? _error;
  Timer? _saveTimer;
  DateTime _lastUpdate = DateTime(0);
  final _readMarked = <int>{};
  final _spent = Stopwatch();

  // Page turns from the keyboard, mouse and volume buttons (see _navActive).
  final _focus = FocusNode(debugLabel: 'reader');
  StreamSubscription<VolumeKey>? _volumeSub;
  StreamSubscription<String>? _loginSub;

  /// The source's saved login has run out: a locked chapter is only a preview, and says why.
  var _loginExpired = false;
  var _volumeTaken = false;

  // Kept, not read through ref each time: preloads and saves can finish
  // after the screen is closed (e.g. "next chapter" replaces it), when ref
  // can no longer be used. The services live as long as the app.
  late final AppServices _services = ref.read(servicesProvider);
  ReaderSettings get _settings => ref.read(readerSettingsProvider).value ?? const ReaderSettings();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _applySystemUi();
    _volumeSub = VolumeKeys.instance.presses.listen((k) {
      if (_navActive && _settings.shortcuts) _page(k == VolumeKey.up ? -1 : 1);
    });
    _loginSub = _services.sessions.changes.listen((_) => _refreshLogin());
    _tts.addListener(_onTts);
    _open();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _saveTimer?.cancel();
    _save();
    _navTimer?.cancel();
    unawaited(_sessionChanges?.cancel());
    _session?.release();
    _tts.removeListener(_onTts);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    _searchField.dispose();
    _scroll.dispose();
    _volumeSub?.cancel();
    _loginSub?.cancel();
    unawaited(VolumeKeys.instance.setActive(false));
    _focus.dispose();
    super.dispose();
  }

  /// Keys, mouse buttons and the volume buttons turn pages only when
  /// the reader is fully focused: no controls, no search, nothing on top of it.
  bool get _navActive => mounted && _novel != null && !_chrome && _query == null && (ModalRoute.of(context)?.isCurrent ?? true);

  /// Takes the volume buttons (or gives them back) and keeps the keyboard focus here. While TTS is
  /// on (paused too, and whichever novel it reads), they stay volume buttons: listening, volume
  /// matters more.
  void _syncNav(ReaderSettings settings) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final volume = _navActive && settings.shortcuts && !_tts.active;
      if (volume != _volumeTaken) {
        _volumeTaken = volume;
        unawaited(VolumeKeys.instance.setActive(volume));
      }
      if (_navActive && !_focus.hasFocus && FocusManager.instance.primaryFocus?.context?.widget is! EditableText) _focus.requestFocus();
    });
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent || !_navActive || !_settings.shortcuts) return KeyEventResult.ignored;
    final key = event.logicalKey;
    final shift = HardwareKeyboard.instance.isShiftPressed;
    final int direction;
    if (key == LogicalKeyboardKey.arrowRight || key == LogicalKeyboardKey.arrowDown || key == LogicalKeyboardKey.pageDown || (key == LogicalKeyboardKey.space && !shift)) {
      direction = 1;
    } else if (key == LogicalKeyboardKey.arrowLeft || key == LogicalKeyboardKey.arrowUp || key == LogicalKeyboardKey.pageUp || (key == LogicalKeyboardKey.space && shift)) {
      direction = -1;
    } else {
      return KeyEventResult.ignored;
    }
    if (!_paging) _page(direction);
    return KeyEventResult.handled;
  }

  /// The mouse's back and forward buttons.
  void _onPointerDown(PointerDownEvent e) {
    if (e.kind != PointerDeviceKind.mouse || !_navActive || !_settings.shortcuts || _paging) return;
    if ((e.buttons & kBackMouseButton) != 0) {
      _page(-1);
    } else if ((e.buttons & kForwardMouseButton) != 0) {
      _page(1);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      _save();
      _spent.stop();
    } else if (state == AppLifecycleState.resumed) {
      _spent.start();
    }
  }

  /// Fullscreen hides the system bars unless the reader controls are shown.
  void _applySystemUi() {
    final hide = _settings.fullscreen && !_chrome;
    SystemChrome.setEnabledSystemUIMode(hide ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge);
  }

  // --- loading ---

  Future<void> _open() async {
    try {
      final lib = _services.db.libraryDao;
      // TTS reading this novel has its session: share it, so nothing is loaded twice.
      final reading = _tts.session;
      final session = reading != null && reading.novel.id == widget.novelId ? reading : await ReadingSession.open(_services, widget.novelId);
      if (session == null) throw StateError('Novel ${widget.novelId} not found');
      _session = session..retain();
      _sessionChanges = session.changes.listen(_onChapterLoaded);
      _chapters = session.chapters;
      _grouped = session.grouped;
      _start = math.max(0, _chapters.indexWhere((c) => c.chapter.path == widget.chapterPath));
      final ttsSpot = widget.atTts && _tts.active && _tts.novelId == widget.novelId ? _tts.spot : null;
      if (ttsSpot != null) _start = ttsSpot.chapter;
      // Set last: build() reads _start as soon as _novel is non-null.
      _novel = session.novel;
      final state = await lib.stateOf(widget.novelId, widget.chapterPath);
      _tapPaging = await _services.db.settingsDao.getSetting(tapPagingKey) == true;
      // The chapter and both neighbours are requested together: each is its own
      // request, and the neighbours are what makes turning the page instant.
      unawaited(session.loadAround(_start));
      await session.whenLoaded(_start);
      final content = _loaded[_start]?.content;
      final anchor = state == null || widget.fromStart || ttsSpot != null ? null : TextAnchor.fromRow(state);
      if (ttsSpot != null) {
        _startBlock = ttsSpot.block;
        _startInBlock = ttsSpot.start;
      } else if (content != null && anchor != null) {
        final offset = resolveAnchor(content, anchor);
        final located = content.locate(offset);
        _startBlock = located.$1;
        _startInBlock = located.$2;
      }
      _current = _start;
      _lastTop = (chapter: _start, block: _startBlock, inBlock: _startInBlock);
      _spent.start();
      if (mounted) setState(() {});
      unawaited(_onBecameCurrent(_start));
      unawaited(_updateResume());
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _restoreWithinBlock();
        _updateAfterLayout(); // progress and current chapter right away
        _coverIfTapPaging();
        unawaited(_ttsFollowOpen());
      });
    } catch (e, st) {
      _services.log.error(LogSource.reader, 'Opening ${widget.chapterPath} failed', error: e, stack: st);
      if (mounted) setState(() => _error = e);
    }
  }

  /// The chapter [step] away from [index], or -1 when the column ends there:
  /// at the list's ends, and with sections at the section's ends.
  int _neighbour(int index, int step) => _session!.neighbour(index, step);

  /// Whether the source's login has run out. When it comes back (you logged in
  /// again) while a locked chapter is on screen, the preview becomes the chapter.
  Future<void> _refreshLogin() async {
    final novel = _novel;
    if (novel == null || isBookFolder(novel.pluginId)) return;
    final expired = (await _services.sessions.statusOf(novel.pluginId)).expired;
    if (!mounted || expired == _loginExpired) return;
    final recovered = _loginExpired && !expired;
    setState(() => _loginExpired = expired);
    if (recovered && _current < _chapters.length && isLockedChapter(_chapters[_current].chapter.name)) {
      try {
        await _services.novels.refreshAndCount(novel.pluginId, novel.path);
      } on Object catch (e) {
        _services.log.warn(LogSource.reader, 'Refreshing after logging in again failed', details: e);
      }
      if (mounted) setState(() => _retry(_current));
    }
  }

  Future<void> _logIn() async {
    final id = _novel?.pluginId;
    if (id == null) return;
    final source = await ref.read(sourceSiteProvider(id).future);
    if (source?.site != null && mounted) context.push(webViewLocation(source!.site!, pluginId: id));
  }

  Future<void> _ensure(int index) => _session?.ensure(index) ?? Future.value();

  /// A chapter finished loading (for this screen or for TTS): show it, check the login, and
  /// search it too while a search is open.
  void _onChapterLoaded(int index) {
    if (!mounted) return;
    setState(() {});
    unawaited(_refreshLogin());
    if (_query != null && _query!.trim().isNotEmpty && _loaded[index]?.content != null) _runSearch(_query!, keepCurrent: true);
  }

  void _retry(int index) => unawaited(_session?.retry(index));

  // --- position tracking ---

  Rect? _viewportRect() {
    final box = _viewportKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  /// The block at the top of the viewport and the text offset within it.
  ({int chapter, int block, int inBlock})? _topPosition({double? atY}) {
    final vp = _viewportRect();
    if (vp == null) return null;
    final y = atY ?? vp.top + 1;
    _BlockViewState? best;
    Rect? bestRect;
    for (final s in _blocks.values) {
      final r = s.globalRect();
      if (r == null || s.blockIndex < 0) continue;
      if (r.top <= y && r.bottom > y) {
        best = s;
        bestRect = r;
        break;
      }
      if (r.top > y && (bestRect == null || r.top < bestRect.top)) {
        best = s;
        bestRect = r;
      }
    }
    if (best == null) return null;
    return (chapter: best.chapterIndex, block: best.blockIndex, inBlock: best.textOffsetAt(y));
  }

  void _onScroll() {
    final now = DateTime.now();
    if (now.difference(_lastUpdate) < const Duration(milliseconds: 200)) return;
    _lastUpdate = now;
    _updateAfterLayout();
  }

  /// Scroll notifications arrive before the new layout; measure after it.
  void _updateAfterLayout() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _updateCurrent();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _updateCurrent() {
    if (_reanchoring) return;
    final top = _topPosition();
    if (top == null) return;
    _lastTop = top;
    final content = _loaded[top.chapter]?.content;
    if (content != null && content.length > 0) {
      // Hidden notes at the end don't count, so the last line reads 100%.
      final length = _settings.hideNotes ? content.readableLength : content.length;
      final p = length == 0 ? 1.0 : ((content.starts[top.block] + top.inBlock) / length).clamp(0.0, 1.0);
      if ((p - _progress).abs() > 0.002 || top.chapter != _current) setState(() => _progress = p);
    }
    final full = _viewportRect()!;
    // Text covered after a tap-turn doesn't count as visible.
    final vp = _pageEnd == null ? full : Rect.fromLTRB(full.left, full.top, full.right, full.top + _pageEnd!);
    // Read rule: the next chapter's text is visible.
    final nextVisible = _blocks.values.any((s) {
      if (s.chapterIndex != top.chapter + 1 || s.blockIndex < 0) return false;
      final r = s.globalRect();
      return r != null && r.top < vp.bottom && r.bottom > vp.top;
    });
    if (nextVisible) _markRead([top.chapter]);
    // The end card stands in for the next chapter's text at the end of a section or novel.
    final endBox = _endKey.currentContext?.findRenderObject() as RenderBox?;
    if (endBox != null && endBox.hasSize) {
      final r = endBox.localToGlobal(Offset.zero) & endBox.size;
      if (r.top < vp.bottom && r.bottom > vp.top) _markRead([_loaded.keys.reduce(math.max)]);
    }
    if (top.chapter != _current) {
      final previous = _current;
      if (top.chapter > previous && previous >= 0) _markRead([for (var i = previous; i < top.chapter; i++) i]);
      _save(); // closes out the previous chapter
      _services.log.debug(LogSource.reader, 'Current chapter: ${_chapters[top.chapter].chapter.path}');
      setState(() => _current = top.chapter);
      _onBecameCurrent(top.chapter);
    }
  }

  /// The chapter "Resume" returns to: the furthest one reached (see
  /// LibraryDao.continueChapter), if it's after the current chapter.
  int? _resumeIndex;

  /// Saved offset in the furthest chapter (null: from its start), for what
  /// counts as already read.
  int? _furthestOffset;

  Future<void> _updateResume() async {
    final lib = _services.db.libraryDao;
    final path = await lib.continueChapter(widget.novelId);
    final index = path == null ? -1 : _chapters.indexWhere((c) => c.chapter.path == path);
    _furthestOffset = path == null ? null : (await lib.stateOf(widget.novelId, path))?.posOffset;
    if (mounted && index != (_resumeIndex ?? -1)) setState(() => _resumeIndex = index < 0 ? null : index);
  }

  /// Whether a search result is in text already read: up to the furthest
  /// point reached (the saved spot in the furthest chapter, or where reading
  /// is now if that's further), or on screen right now. Results past it
  /// aren't shown or reachable (no spoilers, no read-state changes).
  bool Function(_Hit) _readFilter() {
    ({int chapter, int block, int inBlock})? limit = _lastTop;
    final furthest = _resumeIndex;
    if (furthest != null && (limit == null || furthest >= limit.chapter)) {
      final content = _loaded[furthest]?.content;
      final saved = _furthestOffset == null || content == null ? null : content.locate(_furthestOffset!);
      final candidate = (chapter: furthest, block: saved?.$1 ?? 0, inBlock: saved?.$2 ?? 0);
      if (limit == null || _compare(candidate, limit) > 0) limit = candidate;
    }
    final full = _viewportRect();
    final bottom = full == null ? null : (_pageEnd == null ? full.bottom : full.top + _pageEnd!);
    final onScreen = <_BlockId>{
      if (full != null && bottom != null)
        for (final b in _blocks.values)
          if (b.globalRect() case final r? when r.bottom > full.top && r.top < bottom) (b.chapterIndex, b.blockIndex),
    };
    return (h) =>
        onScreen.contains((h.chapter, h.block)) ||
        limit == null ||
        _compare((chapter: h.chapter, block: h.block, inBlock: h.start), limit) <= 0;
  }

  static int _compare(({int chapter, int block, int inBlock}) a, ({int chapter, int block, int inBlock}) b) =>
      a.chapter != b.chapter ? a.chapter - b.chapter : (a.block != b.block ? a.block - b.block : a.inBlock - b.inBlock);

  Future<void> _onBecameCurrent(int index) async {
    _save();
    unawaited(_updateResume());
    // Both neighbours at once (_ensure skips what's already loaded or loading).
    await _session!.loadAround(index);
  }

  void _markRead(List<int> indices) {
    final fresh = indices.where((i) => i >= 0 && i < _chapters.length && _readMarked.add(i)).toList();
    if (fresh.isEmpty) return;
    _services.log.debug(LogSource.reader, 'Marked read: ${fresh.map((i) => _chapters[i].chapter.path).join(', ')}');
    _services.db.libraryDao.setRead(widget.novelId, fresh.map((i) => _chapters[i].chapter.path), read: true);
  }

  void _scheduleSave() {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 800), _save);
  }

  void _save() {
    // When the reader is closing its layout is already gone: use the last
    // position seen, so leaving right after a page turn keeps that page.
    final top = _topPosition() ?? _lastTop;
    if (top == null) return;
    final content = _loaded[top.chapter]?.content;
    if (content == null || content.blocks.isEmpty) return;
    final offset = (content.starts[top.block] + top.inBlock).clamp(0, content.length);
    final lib = _services.db.libraryDao;
    final path = _chapters[top.chapter].chapter.path;
    // Forward only: scrolling back up and leaving keeps the furthest point read,
    // which is where Continue returns to.
    lib.savePosition(
      widget.novelId,
      path,
      forwardOnly: true,
      anchorAt(content, offset),
    );
    if (_spent.elapsedMilliseconds > 1000) {
      lib.addTimeSpent(widget.novelId, path, _spent.elapsed);
      _spent.reset();
    }
  }

  /// After the first layout, scroll inside the centre block to the saved character.
  /// The reader is centred on the start of a chapter (title included).
  bool get _atChapterStart => _startBlock == 0 && _startInBlock == 0;

  void _restoreWithinBlock() {
    if (_startInBlock <= 0 || !_scroll.hasClients) return;
    final s = _blocks[(_start, _startBlock)];
    final dy = s?.offsetOfText(_startInBlock);
    if (dy != null && dy > 0) _scroll.jumpTo(_scroll.offset + dy);
  }

  /// Re-centres the column on [pos] after the layout changed width or text
  /// settings, so the same line stays at the top.
  void _reanchor(({int chapter, int block, int inBlock}) pos) {
    if (!_loaded.containsKey(pos.chapter) || _loaded[pos.chapter]!.content == null) return;
    _services.log.debug(LogSource.reader, 'Layout changed; returning to chapter ${pos.chapter} block ${pos.block} offset ${pos.inBlock}');
    _reanchoring = true;
    setState(() {
      _start = pos.chapter;
      _startBlock = pos.block;
      _startInBlock = pos.inBlock;
      _centerKey = GlobalKey(debugLabel: 'reader-center');
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      _scroll.jumpTo(0);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _restoreWithinBlock();
        _reanchoring = false;
        _updateAfterLayout();
        _coverIfTapPaging();
      });
      WidgetsBinding.instance.ensureVisualUpdate();
    });
  }

  // --- paging ---

  double get _lineHeight => _settings.fontSize * _settings.lineHeight;

  /// Where the current tap-turned page ends, relative to the top of the
  /// viewport: text below it belongs to the next page and is covered until
  /// the user scrolls. Null when nothing is covered.
  double? _pageEnd;
  var _paging = false;

  /// Tap paging is on: the last way of moving was a page turn, not a hand
  /// scroll. App-wide and saved, so the page cover is back after leaving and
  /// reopening the reader, jumping to a chapter or search result, or a
  /// resize. A tap-turn sets it; a real hand scroll (drag, fling, wheel)
  /// clears it. The reader's own jumps don't count as scrolling.
  static const tapPagingKey = 'reader.tapPaging';
  var _tapPaging = false;

  void _setTapPaging(bool on) {
    if (on == _tapPaging) return;
    _tapPaging = on;
    unawaited(_services.db.settingsDao.setSetting(tapPagingKey, on));
  }

  /// With tap paging on, covers what's below the last full line, as a page
  /// turn ends: for screens no tap led to (opening, jumps, reflow). Measured
  /// after the layout settles.
  void _coverIfTapPaging() {
    if (!_tapPaging || _reading) return; // TTS scrolls smoothly; no page cover while it reads
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_tapPaging || _paging) return;
      final now = _viewportRect();
      if (now == null) return;
      final cut = _lineAt(now.bottom - 0.5);
      final end = cut != null && cut.$2 > now.bottom + 0.5 ? cut.$1 : now.bottom;
      setState(() => _pageEnd = end < now.bottom - 0.5 ? end - now.top : null);
      _updateAfterLayout();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  /// The line at global [y], if [y] is on one: a line of text, or an element
  /// that isn't text (scene break, image, chapter title) as one unit, so a
  /// page edge never falls inside it. Null in the space between them.
  /// Where the first line wholly on screen is: the line at the top edge if it isn't cut, else the
  /// one below it. TTS starts there (the saved position keeps using [_topPosition]).
  ({int chapter, int block, int inBlock})? _firstWholeLine() {
    final vp = _viewportRect();
    if (vp == null) return null;
    // Blocks from the top down: the first with a line whose letters are wholly on screen.
    final blocks = [
      for (final b in _blocks.values)
        if (b.blockIndex >= 0)
          if (b.globalRect() case final r? when r.bottom > vp.top) (b, r),
    ]..sort((a, b) => a.$2.top.compareTo(b.$2.top));
    for (final (b, _) in blocks) {
      final offset = b.firstWholeLineOffset(vp.top);
      if (offset != null) return (chapter: b.chapterIndex, block: b.blockIndex, inBlock: offset);
    }
    return null;
  }

  (double, double)? _lineAt(double y) {
    for (final b in _blocks.values) {
      final r = b.globalRect();
      if (r == null || y < r.top || y >= r.bottom) continue;
      return b.lineSpanAt(y) ?? b.unitSpanAt(y); // null in the spacing below a block
    }
    return _otherLineAt(y);
  }

  /// Text outside the chapter blocks (chapter titles, the end marker, loading text), by its lines.
  (double, double)? _otherLineAt(double y) {
    final root = _viewportKey.currentContext?.findRenderObject();
    if (root == null) return null;
    (double, double)? found;
    void visit(RenderObject o) {
      if (found != null) return;
      if (o is RenderParagraph) {
        if (!o.attached || !o.hasSize) return;
        final top = o.localToGlobal(Offset.zero).dy;
        if (y < top || y >= top + o.size.height) return;
        final local = y - top;
        for (final b in o.getBoxesForSelection(TextSelection(baseOffset: 0, extentOffset: o.text.toPlainText().length),
            boxHeightStyle: ui.BoxHeightStyle.includeLineSpacingMiddle)) {
          if (local >= b.top && local < b.bottom) {
            found = (top + b.top, top + b.bottom);
            return;
          }
        }
        return;
      }
      o.visitChildren(visit);
    }

    root.visitChildren(visit);
    return found;
  }

  /// Turns a page. Pages are whole lines: forward, the first line not fully
  /// shown becomes the top line; backward, the page before is shown with its
  /// top line whole and everything from where this page started covered.
  /// Afterwards anything that belongs to the next page is covered, so each
  /// tap shows one page and nothing is read twice.
  Future<void> _page(int direction) async {
    final vp = _viewportRect();
    if (vp == null || !_scroll.hasClients) return;
    _movedByHand();
    // Nothing above the very start, or below the very end with nothing covered: the turn does
    // nothing. (At the end with text covered, turning forward is what uncovers it.)
    final position = _scroll.position;
    if (direction < 0 ? position.pixels <= position.minScrollExtent + 0.5 : position.pixels >= position.maxScrollExtent - 0.5 && _pageEnd == null) return;
    double newTop;
    double? previousPageStart; // global, before scrolling (backward only)
    if (direction > 0) {
      final bottom = _pageEnd == null ? vp.bottom : vp.top + _pageEnd!;
      final cut = _lineAt(bottom - 0.5);
      newTop = cut != null && cut.$2 > bottom + 0.5 ? cut.$1 : bottom;
      if (newTop - vp.top < _lineHeight) newTop = vp.bottom; // always move on
    } else {
      // A line cut at the top belongs to the previous page.
      final first = _lineAt(vp.top + 0.5);
      previousPageStart = first != null && first.$1 < vp.top - 0.5 ? first.$2 : vp.top;
      // One screen up. Its top line is made whole once it's on screen: text a
      // screen above isn't always laid out yet (around chapter changes), so
      // measuring it there can be wrong.
      newTop = previousPageStart - vp.height;
    }
    final from = _scroll.offset;
    double clamp(double o) => o.clamp(_scroll.position.minScrollExtent, _scroll.position.maxScrollExtent);
    _setTapPaging(true);
    _paging = true;
    try {
      await _scroll.animateTo(clamp(from + newTop - vp.top), duration: const Duration(milliseconds: 180), curve: Curves.easeOut);
      // Measure the final layout, not the frame before it.
      await WidgetsBinding.instance.endOfFrame;
      if (direction < 0 && mounted) {
        // No half line at the top: move down to the start of the next line (less than a line).
        final top = _viewportRect();
        final atTop = top == null ? null : _lineAt(top.top + 0.5);
        if (top != null && atTop != null && atTop.$1 < top.top - 0.5) {
          _scroll.jumpTo(clamp(_scroll.offset + atTop.$2 - top.top));
          await WidgetsBinding.instance.endOfFrame;
        }
      }
    } finally {
      _paging = false;
    }
    if (!mounted) return;
    final now = _viewportRect();
    if (now != null) {
      final double end;
      if (previousPageStart == null) {
        // Below the last full line.
        final cut = _lineAt(now.bottom - 0.5);
        end = cut != null && cut.$2 > now.bottom + 0.5 ? cut.$1 : now.bottom;
      } else {
        // Everything from where the page we left starts.
        end = previousPageStart - (_scroll.offset - from);
      }
      setState(() => _pageEnd = end < now.bottom - 0.5 ? end - now.top : null);
    }
    _updateAfterLayout();
    _scheduleSave();
  }

  /// Smallest touch target for a note marker ("[1]" is ~20 px wide), so a
  /// near miss opens the note instead of turning the page.
  static const _noteTarget = 44.0;
  static const _noteSlop = 12.0;

  /// The note marker whose touch target contains [global], nearest first.
  (int chapter, String noteId)? _noteNear(Offset global) {
    (int, String)? best;
    var bestDistance = double.infinity;
    for (final b in _blocks.values) {
      for (final (rect, id) in b.noteMarkers()) {
        // The marker plus a fingertip's slop on every side, at least 44 x 44.
        final grown = rect.inflate(_noteSlop);
        final target = Rect.fromCenter(
          center: rect.center,
          width: math.max(grown.width, _noteTarget),
          height: math.max(grown.height, _noteTarget),
        );
        if (!target.contains(global)) continue;
        final distance = (rect.center - global).distance;
        if (distance < bestDistance) (best, bestDistance) = ((b.chapterIndex, id), distance);
      }
    }
    return best;
  }

  void _onTapUp(TapUpDetails d, double width) {
    final note = _noteNear(d.globalPosition);
    final content = note == null ? null : _loaded[note.$1]?.content;
    if (note != null && content != null) return _showNote(content, note.$2, _settings);
    final x = d.localPosition.dx / width;
    if (x < 1 / 3) {
      _page(-1);
    } else if (x > 2 / 3) {
      _page(1);
    } else {
      setState(() {
        _chrome = !_chrome;
        _chromeByHover = false;
      });
      _applySystemUi();
    }
  }

  /// A mouse or stylus moved onto ([inside]) or off the header or footer's area.
  void _onChromeHover(bool inside) {
    if (inside == _chrome || (!inside && !_chromeByHover)) return;
    setState(() {
      _chrome = inside;
      _chromeByHover = inside;
    });
    _applySystemUi();
  }

  void _jumpToChapter(int index, {bool fromStart = false}) {
    if (index < 0 || index >= _chapters.length) return;
    _save();
    // Through the router, so Back still returns to the novel.
    context.pushReplacement(readerLocation(widget.novelId, _chapters[index].chapter.path, fromStart: fromStart));
  }

  /// "Ch. 4444" for "Chapter 4444: Title", else the name.
  static String _shortName(String name) {
    final m = RegExp(r'^(chapter|ch\.?)\s*(\d+(\.\d+)?)', caseSensitive: false).firstMatch(name.trim());
    return m != null ? 'Ch. ${m[2]}' : name;
  }

  /// TTS is on for this novel.
  bool get _reading => _tts.active && _tts.novelId == widget.novelId;

  /// What TTS reads from [chapter], [block], [inBlock] (the first word on screen): this reader's
  /// session, which TTS keeps loading ahead as it plays.
  Future<NovelTtsScript> _ttsScript(TtsSettings tts, {required int chapter, required int block, required int inBlock}) async => NovelTtsScript(
        session: _session!,
        continueChapters: tts.continueChapters,
        hideNotes: _settings.hideNotes,
        pronunciations: await loadPronunciations(_services, widget.novelId),
        chapter: chapter,
        block: block,
        inBlock: inBlock,
      );

  /// Starts TTS at the first word on screen, or stops it.
  Future<void> _toggleTts() async {
    if (_reading) {
      await _tts.stop();
      return;
    }
    final top = _firstWholeLine() ?? _lastTop;
    if (top == null || _loaded[top.chapter]?.content == null || _novel == null) return;
    // Settings are read at each start, so a change applies the next time TTS starts.
    final tts = await loadTtsSettings(_services);
    final script = await _ttsScript(tts, chapter: top.chapter, block: top.block, inBlock: top.inBlock);
    if (!mounted) return;
    _services.log.info(LogSource.reader, 'TTS: from ${_chapters[top.chapter].chapter.path}, block ${top.block} at ${top.inBlock}');
    _shownSpot = null;
    await _tts.start(script, tts, from: 0);
  }

  /// The sentence being spoken, as shown (highlighted and followed).
  TtsSpot? _shownSpot;

  /// Set while the reader is moved by hand during TTS; following waits until reading moves there.
  var _userMoving = false;
  Timer? _navTimer;

  void _onTts() {
    if (!mounted) return;
    final spot = _reading ? _tts.spot : null;
    if (spot == _shownSpot) {
      setState(() {}); // on or off
      return;
    }
    final firstWords = spot != null && _shownSpot == null;
    if (spot != null && _shownSpot != null && spot.chapter != _shownSpot!.chapter) {
      _services.log.info(LogSource.reader, 'TTS: now reading ${_chapters[spot.chapter].chapter.path}');
    }
    setState(() {
      _shownSpot = spot;
      // Speech has started: out of the way, like reading.
      if (firstWords && _chrome) _chrome = false;
    });
    if (firstWords) _applySystemUi();
    if (spot != null && !_userMoving) _followSpot(spot);
  }

  /// Keeps the spoken sentence in view: when it starts low on the screen (the bottom fifth) or off
  /// it, it is smoothly scrolled to about a third of the way down. Otherwise the page stays put.
  /// A chapter not laid out yet is loaded or jumped to.
  void _followSpot(TtsSpot spot) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients || _userMoving || _shownSpot != spot) return;
      final vp = _viewportRect();
      if (vp == null) return;
      final block = _blocks[(spot.chapter, spot.block)];
      final rect = block?.globalRect();
      final dy = block?.offsetOfText(spot.start);
      if (block == null || rect == null || dy == null) {
        _services.log.debug(LogSource.reader, 'TTS follow: chapter ${spot.chapter} block ${spot.block} not laid out; ${_loaded[spot.chapter]?.content != null ? 'jumping there' : 'loading it'}');
        if (_loaded[spot.chapter]?.content != null) {
          _reanchor((chapter: spot.chapter, block: spot.block, inBlock: spot.start));
        } else {
          unawaited(_ensure(spot.chapter));
        }
        return;
      }
      final y = rect.top + dy;
      // Only when the sentence starts in the bottom fifth or off the screen: starting, or a sentence
      // that begins in view (even a long one running below), never moves the page.
      final endY = rect.top + (block.offsetOfText(spot.end) ?? dy) + _lineHeight;
      final offScreen = endY <= vp.top || y >= vp.bottom;
      if (!offScreen && y <= vp.top + vp.height * 0.8) return;
      _services.log.debug(LogSource.reader,
          'TTS follow: scrolling to block ${spot.block} [${spot.start}, ${spot.end}): sentence at y ${(y - vp.top).round()}..${(endY - vp.top).round()} of ${vp.height.round()} (${offScreen ? 'off screen' : 'low'})');
      final position = _scroll.position;
      final to = (_scroll.offset + y - (vp.top + vp.height / 3)).clamp(position.minScrollExtent, position.maxScrollExtent);
      if (_pageEnd != null) setState(() => _pageEnd = null);
      unawaited(_scroll.animateTo(to, duration: const Duration(milliseconds: 450), curve: Curves.easeInOut));
    });
  }

  /// The reader was moved by hand (scroll, drag, wheel, page turn) while TTS is on: a second after
  /// it stops moving (a fling's glide included: every movement restarts the wait), reading carries
  /// on from the first word on screen.
  void _movedByHand() {
    if (!_reading) return;
    _userMoving = true;
    _navTimer?.cancel();
    _navTimer = Timer(const Duration(seconds: 1), () async {
      if (!mounted || !_reading) {
        _userMoving = false;
        return;
      }
      final top = _firstWholeLine() ?? _lastTop;
      final spot = _shownSpot;
      // Already there: the first whole line on screen is in the sentence being spoken.
      if (top == null || (spot != null && spot.chapter == top.chapter && spot.block == top.block && top.inBlock >= spot.start && top.inBlock < spot.end)) {
        _services.log.debug(LogSource.reader, 'TTS: moved by hand, but ${top == null ? 'no position on screen' : 'the screen starts in the sentence being spoken'}; not moving');
        _userMoving = false;
        return;
      }
      _services.log.debug(LogSource.reader, 'TTS: moved by hand; reading from ${_chapters[top.chapter].chapter.path}, block ${top.block} at ${top.inBlock}');
      final tts = await loadTtsSettings(_services);
      final script = await _ttsScript(tts, chapter: top.chapter, block: top.block, inBlock: top.inBlock);
      if (!mounted) return;
      _userMoving = false;
      await _tts.jumpTo(script);
    });
  }

  /// A reader opened while TTS reads this novel (a chapter jump replaces the reader): reading
  /// moves to where it opened.
  Future<void> _ttsFollowOpen() async {
    if (!_reading || _novel == null) return;
    final spot = _tts.spot;
    // Back to where you are: show what TTS reads, wherever it has got to meanwhile.
    if (widget.atTts || (spot != null && spot.chapter == _start)) {
      _shownSpot = null;
      _onTts();
      return;
    }
    _services.log.debug(LogSource.reader,
        'TTS: reader opened at ${_chapters[_start].chapter.path}, block $_startBlock at $_startInBlock (TTS was in ${spot == null ? 'nothing yet' : _chapters[spot.chapter].chapter.path}); reading moves there');
    final tts = await loadTtsSettings(_services);
    final script = await _ttsScript(tts, chapter: _start, block: _startBlock, inBlock: _startInBlock);
    if (!mounted) return;
    await _tts.jumpTo(script);
  }

  /// The spoken sentence's range in this block, if it's here.
  (int, int)? _speakingIn(int chapter, int block) {
    final s = _shownSpot;
    return s != null && s.chapter == chapter && s.block == block ? (s.start, s.end) : null;
  }

  bool _isRead(int i) => _chapters[i].read || _readMarked.contains(i);

  /// The chapter list: jump anywhere (a read chapter opens at its start, for
  /// a refresher) and resume at the furthest point.
  Future<void> _showChapters() async {
    final picked = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.85,
        child: _ChapterSheet(
          chapters: _chapters,
          current: _current,
          resume: _resumeIndex != null && _resumeIndex! > _current ? _resumeIndex : null,
          isRead: _isRead,
        ),
      ),
    );
    if (picked == null || picked == _current || !mounted) return;
    final resuming = picked == _resumeIndex;
    _jumpToChapter(picked, fromStart: !resuming && _isRead(picked));
  }

  // --- search ---

  /// Open search, or null. Results come from the loaded chapters, numbered
  /// in reading order; only text already read (see [_readFilter]).
  String? _query;
  List<_Hit> _hits = const [];
  int _hitIndex = -1;

  /// Matches past the furthest point read: counted, not shown or reachable.
  int _unreadHits = 0;
  final _searchField = TextEditingController();

  void _openSearch() {
    setState(() {
      _query = '';
      _chrome = false;
    });
    _applySystemUi();
  }

  void _closeSearch() => setState(() {
        _query = null;
        _unreadHits = 0;
        _hits = const [];
        _hitIndex = -1;
        _searchField.clear();
      });

  /// Searches the loaded chapters (case-insensitive; notes hidden from the
  /// text are skipped). Keeps the current result when re-run after other
  /// chapters loaded, else starts at the first result after [_lastTop].
  void _runSearch(String query, {bool keepCurrent = false}) {
    final q = query.trim().toLowerCase();
    final current = keepCurrent && _hitIndex >= 0 && _hitIndex < _hits.length ? _hits[_hitIndex] : null;
    final all = <_Hit>[];
    if (q.isNotEmpty) {
      for (final i in _loaded.keys.toList()..sort()) {
        final content = _loaded[i]?.content;
        if (content == null) continue;
        for (var b = 0; b < content.blocks.length; b++) {
          if (_settings.hideNotes && content.hideable.contains(b)) continue;
          final text = content.blocks[b].text.toLowerCase();
          for (var at = text.indexOf(q); at >= 0; at = text.indexOf(q, at + q.length)) {
            all.add((chapter: i, block: b, start: at, end: at + q.length));
          }
        }
      }
    }
    // Numbered in reading order; a new search starts at the first result
    // at or after the current position (wrapping to the first).
    final isRead = _readFilter();
    final unread = all.where((h) => !isRead(h)).length;
    all.removeWhere((h) => !isRead(h));
    final from = _lastTop;
    bool atOrAfter(_Hit h) =>
        from == null ||
        h.chapter > from.chapter ||
        (h.chapter == from.chapter && (h.block > from.block || (h.block == from.block && h.start >= from.inBlock)));
    setState(() {
      _query = query;
      _hits = all;
      _unreadHits = unread;
      _hitIndex = current != null ? all.indexWhere((h) => h == current) : all.indexWhere(atOrAfter);
      if (_hitIndex < 0 && all.isNotEmpty) _hitIndex = 0;
    });
    if (!keepCurrent && _hitIndex >= 0) _goToHit(_hitIndex);
  }

  /// Moves to the previous/next result; no wrapping at the ends (it would
  /// jump across chapters unexpectedly).
  void _stepHit(int direction) {
    final next = _hitIndex + direction;
    if (next < 0 || next >= _hits.length) return;
    _goToHit(next);
  }

  /// Puts the result's line at the top of the screen. Moving into another
  /// chapter loads its neighbours; the search then re-runs over them.
  void _goToHit(int i) {
    final h = _hits[i];
    setState(() {
      _hitIndex = i;
      _pageEnd = null;
    });
    _reanchor((chapter: h.chapter, block: h.block, inBlock: h.start));
  }

  /// The search bar, below the text: right above the keyboard, with the
  /// result arrows under the thumb.
  Widget _searchBar() {
    final searched = _query != null && _query!.trim().isNotEmpty;
    final unread = _unreadHits > 0 ? ' · $_unreadHits unread' : '';
    final count = !searched
        ? ''
        : _hits.isEmpty
            ? (_unreadHits > 0 ? 'Only in unread text ($_unreadHits)' : 'No matches')
            : '${_hitIndex + 1} of ${_hits.length}$unread';
    return Material(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
        child: Row(children: [
          Expanded(
            child: TextField(
              controller: _searchField,
              autofocus: true,
              textInputAction: TextInputAction.search,
              decoration: const InputDecoration(hintText: 'Search loaded chapters', isDense: true, border: InputBorder.none),
              onSubmitted: (q) => _runSearch(q),
            ),
          ),
          if (count.isNotEmpty) Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: Text(count, style: Theme.of(context).textTheme.bodySmall)),
          IconButton(
            icon: const Icon(Icons.keyboard_arrow_up),
            tooltip: 'Previous result',
            onPressed: _hitIndex <= 0 ? null : () => _stepHit(-1),
          ),
          IconButton(
            icon: const Icon(Icons.keyboard_arrow_down),
            tooltip: 'Next result',
            onPressed: _searchField.text.trim() != (_query ?? '').trim()
                ? () => _runSearch(_searchField.text) // a new query: search
                : (_hitIndex < 0 || _hitIndex >= _hits.length - 1 ? null : () => _stepHit(1)),
          ),
          IconButton(icon: const Icon(Icons.close), tooltip: 'Close search', onPressed: _closeSearch),
        ]),
      ),
    );
  }

  /// Highlights for one block: (start, end, isCurrent).
  List<(int, int, bool)> _highlightsFor(int chapter, int block) => [
        for (var i = 0; i < _hits.length; i++)
          if (_hits[i].chapter == chapter && _hits[i].block == block) (_hits[i].start, _hits[i].end, i == _hitIndex),
      ];

  // --- notes ---

  /// Shows a chapter note in a popup (no jumping: avoids spoilers from other
  /// notes and doesn't touch reading position or read state).
  void _showNote(ChapterContent content, String id, ReaderSettings settings) {
    final note = content.notes[id];
    if (note == null) return;
    _services.log.debug(LogSource.reader, 'Opened note ${note.label}');
    final base = TextStyle(color: settings.text, fontSize: settings.fontSize * 0.9, height: settings.lineHeight);
    final scroll = ScrollController();
    showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: settings.background,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16), side: BorderSide(color: settings.text.withValues(alpha: 0.25))),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 520, maxHeight: MediaQuery.sizeOf(context).height * 0.6),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 12, 8),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Note',
                  style: base.copyWith(fontWeight: FontWeight.bold, fontSize: settings.fontSize * 0.8, color: settings.text.withValues(alpha: 0.7))),
              const SizedBox(height: 8),
              Flexible(
                // A long note scrolls; the bar is always shown (in the reader's colors) so it's
                // clear there is more below, and a note isn't closed before its end.
                child: ScrollbarTheme(
                  data: ScrollbarThemeData(thumbColor: WidgetStatePropertyAll(settings.text.withValues(alpha: 0.5)), thickness: const WidgetStatePropertyAll(4)),
                  child: Scrollbar(
                    controller: scroll,
                    thumbVisibility: true,
                    child: SingleChildScrollView(
                      controller: scroll,
                      padding: const EdgeInsets.only(right: 12),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        for (final b in note.body)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Text.rich(TextSpan(style: base, children: [for (final r in b.runs) TextSpan(text: r.text, style: _runStyle(r, base))])),
                          ),
                      ]),
                    ),
                  ),
                ),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  style: TextButton.styleFrom(foregroundColor: settings.text),
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Close'),
                ),
              ),
            ]),
          ),
        ),
      ),
    ).whenComplete(scroll.dispose);
  }

  // --- building ---

  Object? _loggedLayout;

  /// Debug log: what the system reports (bars, cutouts) and where the text
  /// area ends up, once per change, for diagnosing margins on a device.
  void _logLayout(ReaderSettings s) {
    final mq = MediaQuery.of(context);
    final key = (s.fullscreen, s.verticalPadding, mq.padding, mq.viewPadding, mq.size);
    if (key == _loggedLayout) return;
    _loggedLayout = key;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final vp = _viewportRect();
      String f(double v) => v.toStringAsFixed(1);
      _services.log.debug(
          LogSource.reader,
          'Layout: fullscreen ${s.fullscreen}, screen ${f(mq.size.width)}x${f(mq.size.height)}, '
          'system bars top ${f(mq.padding.top)} bottom ${f(mq.padding.bottom)} '
          '(view padding ${f(mq.viewPadding.top)}/${f(mq.viewPadding.bottom)}), margin ${f(s.verticalPadding)} '
          '-> text area ${vp == null ? '?' : '${f(vp.top)}-${f(vp.bottom)}'}');
    });
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(readerSettingsProvider).value ?? const ReaderSettings();
    _logLayout(settings);
    ref.listen(readerSettingsProvider, (prev, next) {
      if (prev?.value?.fullscreen != next.value?.fullscreen) _applySystemUi();
    });
    final theme = (background: settings.background, text: settings.text);
    if (_error != null) {
      return Scaffold(appBar: AppBar(), body: ErrorRetry(error: _error!, hint: _services.blockedNotes.hintFor(_novel?.pluginId), onRetry: () => setState(() => _error = null)));
    }
    if (_novel == null || !_loaded.containsKey(_start) || (_loaded[_start]!.content == null && _loaded[_start]!.error == null)) {
      return Scaffold(backgroundColor: theme.background, body: const Center(child: CircularProgressIndicator()));
    }
    final style = TextStyle(
      color: theme.text,
      fontSize: settings.fontSize,
      height: settings.lineHeight,
      fontFamily: settings.serif ? 'serif' : null,
    );
    final indices = _loaded.keys.toList()..sort();
    final before = indices.where((i) => i < _start).toList();
    final after = indices.where((i) => i > _start).toList();
    final here = _current >= 0 && _current < _chapters.length ? _chapters[_current].chapter : null;
    // A bare "Chapter 3" is ambiguous when chapter numbers repeat in every section.
    final title = here == null ? '' : (_grouped ? '${sectionName(here.section)} · ${here.name}' : here.name);

    _syncNav(settings);
    return Focus(
      focusNode: _focus,
      autofocus: true,
      onKeyEvent: _onKey,
      child: Listener(
        onPointerDown: _onPointerDown,
        child: Scaffold(
      backgroundColor: theme.background,
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: _systemBarStyle(settings.background),
        // The controls overlay the whole screen (footer included), so their own
        // safe-area padding lines up with the real system bars.
        child: Stack(children: [
          SafeArea(
            top: !settings.fullscreen,
            bottom: !settings.fullscreen,
            left: !settings.fullscreen,
            right: !settings.fullscreen,
            child: Column(children: [
              Expanded(child: _readerBody(settings, theme, style, before, after, title)),
              if (_query != null) _searchBar(),
              if (settings.showProgress)
                _ProgressFooter(title: title, progress: _progress, color: settings.text, background: settings.background),
            ]),
          ),
          _Chrome(
              visible: _chrome,
              onHover: _onChromeHover,
              title: title,
              onBack: () => Navigator.of(context).maybePop(),
              onChapters: _showChapters,
              onSearch: _openSearch,
              reading: _reading,
              onTts: _toggleTts,
              resumeLabel: _resumeIndex != null && _resumeIndex! > _current ? _shortName(_chapters[_resumeIndex!].chapter.name) : null,
              onResume: () => _jumpToChapter(_resumeIndex!),
              onSettings: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                builder: (_) => Consumer(builder: (context, ref, _) {
                  final s = ref.watch(readerSettingsProvider).value ?? const ReaderSettings();
                  return SafeArea(
                    child: SizedBox(
                      height: MediaQuery.sizeOf(context).height * 0.6,
                      child: ReaderSettingsTabs(settings: s, onChanged: (v) => saveReaderSettings(ref, v), novelId: widget.novelId, novelName: _novel?.customName ?? _novel?.name),
                    ),
                  );
                }),
              ),
            ),
        ]),
      ),
        ),
      ),
    );
  }

  static SystemUiOverlayStyle _systemBarStyle(Color background) {
    final dark = background.computeLuminance() < 0.5;
    return SystemUiOverlayStyle(
      statusBarColor: background,
      systemNavigationBarColor: background,
      statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
      statusBarBrightness: dark ? Brightness.dark : Brightness.light,
      systemNavigationBarIconBrightness: dark ? Brightness.light : Brightness.dark,
    );
  }

  Widget _readerBody(ReaderSettings settings, ({Color background, Color text}) theme, TextStyle style, List<int> before, List<int> after, String title) {
    final first = before.isEmpty ? _start : before.first;
    final previousSection = first > 0 && _neighbour(first, -1) < 0 ? first - 1 : -1;
    final last = after.isEmpty ? _start : after.last;
    final endsHere = _neighbour(last, 1) < 0 && (_loaded[last]?.content != null || _loaded[last]?.error != null);
    final nextSection = last + 1 < _chapters.length && endsHere ? last + 1 : -1;
    return LayoutBuilder(builder: (context, c) {
        // Reflow detection: width or text settings changed -> return to the same line.
        final signature = (c.maxWidth.round(), settings.layoutSignature);
        if (_layoutSignature != null && _layoutSignature != signature) _pageEnd = null; // page breaks moved
        if (_layoutSignature != null && _layoutSignature != signature && _lastTop != null && !_reanchoring) {
          final pos = _lastTop!;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _reanchor(pos);
          });
        }
        _layoutSignature = signature;
        final columnWidth = math.min(c.maxWidth, settings.maxLineChars * settings.fontSize * 0.55 + settings.horizontalPadding * 2);
        Widget column(Widget child) => Center(child: SizedBox(width: columnWidth, child: child));
        return Stack(children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (d) => _onTapUp(d, c.maxWidth),
            child: NotificationListener<ScrollNotification>(
              onNotification: (n) {
                // Scrolling by hand shows everything again, and ends tap paging.
                if (n is UserScrollNotification && n.direction != ScrollDirection.idle && !_paging) _setTapPaging(false);
                if (n is UserScrollNotification && n.direction != ScrollDirection.idle) _movedByHand();
                // Still gliding after a fling (or any movement while moved by hand): the wait for TTS to
                // move there counts from when the page stops. Following is off meanwhile, so this isn't it.
                if (n is ScrollUpdateNotification && _userMoving) _movedByHand();
                if (n is ScrollUpdateNotification && !_paging && _pageEnd != null) setState(() => _pageEnd = null);
                if (n is ScrollUpdateNotification) _onScroll();
                if (n is ScrollEndNotification) {
                  _updateAfterLayout();
                  _scheduleSave();
                }
                return false;
              },
              // Top/bottom margins shrink the window the text scrolls in; paging and
              // the position logic measure this box, so they follow.
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: settings.verticalPadding),
                child: SizedBox.expand(
                key: _viewportKey,
                child: ScrollConfiguration(
                  behavior: ScrollConfiguration.of(context).copyWith(
                    scrollbars: false,
                    dragDevices: {PointerDeviceKind.touch, PointerDeviceKind.mouse, PointerDeviceKind.stylus, PointerDeviceKind.trackpad},
                  ),
                  child: Stack(children: [
                  CustomScrollView(
                    controller: _scroll,
                    center: _centerKey,
                    scrollCacheExtent: ScrollCacheExtent.pixels(c.maxHeight * 1.5),
                    physics: settings.disableScrolling ? const NeverScrollableScrollPhysics() : null,
                    slivers: [
                      // Slivers before the centre grow upward, so they build their items
                      // bottom-up (reversed) to read top to bottom.
                      if (previousSection >= 0)
                        SliverToBoxAdapter(
                          child: _EdgeCard(
                            color: theme.text,
                            text: 'Start of ${sectionName(_chapters[first].chapter.section)}',
                            buttonLabel: 'Back to ${sectionName(_chapters[previousSection].chapter.section)}',
                            onPressed: () => _jumpToChapter(previousSection), // at its saved spot, usually near the end
                            padding: const EdgeInsets.fromLTRB(24, 48, 24, 0),
                          ),
                        ),
                      for (final i in before) _chapterSliver(i, 0, style, settings, column, withHeader: true, reversed: true),
                      // The start chapter is split so its saved block sits at the scroll origin.
                      // Opening at the very start shows the chapter title first.
                      _chapterSliver(_start, 0, style, settings, column, withHeader: !_atChapterStart, endBlock: _startBlock, reversed: true),
                      _chapterSliver(_start, _startBlock, style, settings, column, withHeader: _atChapterStart, key: _centerKey),
                      for (final i in after) _chapterSliver(i, 0, style, settings, column, withHeader: true),
                      if (endsHere)
                        SliverToBoxAdapter(
                          child: _EndCard(
                            key: _endKey,
                            color: theme.text,
                            // A book folder novel just ends; an online novel says where the source stands.
                            text: nextSection < 0 && !isBookFolder(_novel!.pluginId)
                                ? endOfNovelText(_novel!.status)
                                : 'End of ${sectionName(_chapters[last].chapter.section)}',
                            next: nextSection < 0 ? null : sectionName(_chapters[nextSection].chapter.section),
                            onNext: nextSection < 0 ? null : () => _jumpToChapter(nextSection, fromStart: true),
                          ),
                        ),
                    ],
                  ),
                  // After a tap-turn: hide text that belongs to the next page.
                  if (_pageEnd != null)
                    Positioned(
                      key: const ValueKey('page-end-cover'),
                      left: 0,
                      right: 0,
                      top: _pageEnd,
                      bottom: 0,
                      child: IgnorePointer(child: ColoredBox(color: theme.background)),
                    ),
                  ]),
                ),
              ),
              ),
            ),
          ),
        ]);
      });
  }

  Widget _chapterSliver(int index, int fromBlock, TextStyle style, ReaderSettings settings, Widget Function(Widget) column,
      {required bool withHeader, int? endBlock, Key? key, bool reversed = false}) {
    final slot = _loaded[index]!;
    final name = _chapters[index].chapter.name;
    final content = slot.content;
    if (content == null) {
      return SliverToBoxAdapter(
        key: key,
        child: column(SizedBox(
          height: 240,
          child: slot.error != null
              ? ErrorRetry(error: slot.error!, hint: _services.blockedNotes.hintFor(_novel?.pluginId), onRetry: () => setState(() => _retry(index)))
              : Stack(children: [
                  _LoadingPlaceholder(
                    key: ValueKey(slot),
                    color: style.color!,
                    onRetry: () {
                      _services.log.warn(LogSource.reader, 'Retrying ${_chapters[index].chapter.path} after a slow load');
                      setState(() => _retry(index));
                    },
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 24,
                    child: ListenableBuilder(
                      listenable: _services.renewer,
                      builder: (_, _) => _novel != null && _services.renewer.isRenewing(_novel!.pluginId)
                          ? Text('Renewing your login…', textAlign: TextAlign.center, style: TextStyle(color: style.color!.withValues(alpha: 0.7)))
                          : const SizedBox.shrink(),
                    ),
                  ),
                ]),
        )),
      );
    }
    final end = endBlock ?? content.blocks.length;
    final count = math.max(0, end - fromBlock) + (withHeader ? 1 : 0);
    return SliverList.builder(
      key: key,
      itemCount: count,
      itemBuilder: (_, itemIndex) {
        final i = reversed ? count - 1 - itemIndex : itemIndex;
        if (withHeader && i == 0) {
          final header = _ChapterHeader(title: name, color: style.color!, padding: settings.horizontalPadding);
          if (!_loginExpired || !isLockedChapter(name)) return column(header);
          return column(Column(children: [
            header,
            _LoginCard(color: style.color!, padding: settings.horizontalPadding, onLogIn: _logIn),
          ]));
        }
        final b = fromBlock + i - (withHeader ? 1 : 0);
        return column(_BlockView(
          key: ValueKey((index, b)),
          registry: _blocks,
          chapterIndex: index,
          blockIndex: b,
          block: content.blocks[b],
          style: style,
          settings: settings,
          hidden: settings.hideNotes && content.hideable.contains(b),
          loadImage: (src) => _services.images.load(src, pluginId: _novel?.pluginId),
          onNote: (id) => _showNote(content, id, settings),
          highlights: _query == null ? const [] : _highlightsFor(index, b),
          speaking: _speakingIn(index, b),
        ));
      },
    );
  }
}

/// Inline style of a run; note markers are small, bold and dotted-underlined
/// so they read as tappable.
TextStyle _runStyle(TextRun r, TextStyle base, {Color? accent}) => TextStyle(
      fontWeight: r.bold || r.noteId != null ? FontWeight.bold : null,
      fontStyle: r.italic ? FontStyle.italic : null,
      color: r.noteId != null ? accent : null,
      decoration: TextDecoration.combine([
        if (r.underline || r.noteId != null) TextDecoration.underline,
        if (r.strike) TextDecoration.lineThrough,
      ]),
      decorationStyle: r.noteId != null ? TextDecorationStyle.dotted : null,
      decorationColor: r.noteId != null ? accent : null,
      fontSize: r.sup || r.sub || r.noteId != null ? base.fontSize! * 0.8 : null,
      fontFeatures: [if (r.sup) const FontFeature.superscripts(), if (r.sub) const FontFeature.subscripts()],
    );

class _BlockView extends StatefulWidget {
  const _BlockView({
    super.key,
    required this.registry,
    required this.chapterIndex,
    required this.blockIndex,
    required this.block,
    required this.style,
    required this.settings,
    this.hidden = false,
    this.onNote,
    this.highlights = const [],
    this.speaking,
    required this.loadImage,
  });
  final Map<_BlockId, _BlockViewState> registry;
  final int chapterIndex, blockIndex;
  final Block block;
  final TextStyle style;
  final ReaderSettings settings;

  /// A note shown in popups instead (see [ReaderSettings.hideNotes]).
  final bool hidden;

  /// A note marker in this block was tapped.
  final void Function(String noteId)? onNote;

  /// Gets an image's bytes (saved, or fetched).
  final Future<Uint8List?> Function(String src) loadImage;

  /// Search matches in this block's text: (start, end, isCurrent).
  final List<(int, int, bool)> highlights;

  /// The sentence TTS is speaking, if it's in this block: (start, end) of its text.
  final (int, int)? speaking;

  @override
  State<_BlockView> createState() => _BlockViewState();
}

class _BlockViewState extends State<_BlockView> {
  final _textKey = GlobalKey();

  /// The visible part of a block that isn't text (scene break, image), without its spacing.
  final _unitKey = GlobalKey();

  int get chapterIndex => widget.chapterIndex;
  int get blockIndex => widget.blockIndex;

  @override
  void initState() {
    super.initState();
    widget.registry[(chapterIndex, blockIndex)] = this;
  }

  final _recognizers = <TapGestureRecognizer>[];

  void _disposeRecognizers() {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();
  }

  TapGestureRecognizer _tapNote(String id) {
    final r = TapGestureRecognizer()..onTap = () => widget.onNote?.call(id);
    _recognizers.add(r);
    return r;
  }

  @override
  void dispose() {
    _disposeRecognizers();
    if (identical(widget.registry[(chapterIndex, blockIndex)], this)) widget.registry.remove((chapterIndex, blockIndex));
    super.dispose();
  }

  Rect? globalRect() {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.attached || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  RenderParagraph? get _paragraph {
    final ro = _textKey.currentContext?.findRenderObject();
    return ro is RenderParagraph && ro.attached ? ro : null;
  }

  /// Character offset in this block at global y.
  /// Where the first line whose letters are wholly at or below [globalTop] starts: 0 when the text
  /// starts below it, null when no line does (it is all above). Letters, not line spacing: a line
  /// whose spacing pokes above the edge but whose letters don't is wholly on screen.
  int? firstWholeLineOffset(double globalTop) {
    final p = _paragraph;
    if (p == null || widget.hidden) return null;
    final local = p.globalToLocal(Offset(0, globalTop)).dy;
    if (local <= 0) return 0;
    final text = p.text.toPlainText();
    double? lineTop;
    for (final b in p.getBoxesForSelection(TextSelection(baseOffset: 0, extentOffset: text.length))) {
      if (b.top >= local - 0.5 && (lineTop == null || b.top < lineTop)) lineTop = b.top;
    }
    if (lineTop == null) return null;
    return p.getPositionForOffset(Offset(1, lineTop + 1)).offset.clamp(0, widget.block.text.length);
  }

  int textOffsetAt(double globalY) {
    final p = _paragraph;
    if (p == null) return 0;
    final local = p.globalToLocal(Offset(0, globalY));
    if (local.dy <= 0) return 0;
    return p.getPositionForOffset(Offset(1, local.dy)).offset.clamp(0, widget.block.text.length);
  }

  /// Top of the line containing global y, in global coordinates.
  double? lineTopAt(double globalY) {
    final p = _paragraph;
    if (p == null) return null;
    final local = p.globalToLocal(Offset(0, globalY));
    final pos = p.getPositionForOffset(Offset(1, local.dy));
    final caretTop = p.getOffsetForCaret(pos, Rect.zero).dy;
    return p.localToGlobal(Offset(0, caretTop)).dy;
  }

  /// Global top and bottom of the text line at [globalY], from the laid-out
  /// text; null if [globalY] isn't on a line of this block's text
  /// (e.g. in the spacing below a paragraph).
  (double, double)? lineSpanAt(double globalY) {
    final p = _paragraph;
    if (p == null || widget.hidden) return null;
    final y = p.globalToLocal(Offset(0, globalY)).dy;
    if (y < 0 || y >= p.size.height) return null;
    // One box per line, stretched over the line spacing so lines tile.
    final boxes = p.getBoxesForSelection(
      TextSelection(baseOffset: 0, extentOffset: p.text.toPlainText().length),
      boxHeightStyle: ui.BoxHeightStyle.includeLineSpacingMiddle,
    );
    for (final b in boxes) {
      if (y >= b.top && y < b.bottom) {
        final origin = p.localToGlobal(Offset.zero).dy;
        return (origin + b.top, origin + b.bottom);
      }
    }
    return null;
  }

  /// For a block that isn't text (scene break, image): its visible part as
  /// one unit, if global [y] is on it.
  (double, double)? unitSpanAt(double globalY) {
    if (widget.block is TextBlock || widget.hidden) return null;
    final box = _unitKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.attached || !box.hasSize) return null;
    final top = box.localToGlobal(Offset.zero).dy;
    final bottom = top + box.size.height;
    return globalY >= top && globalY < bottom ? (top, bottom) : null;
  }

  /// On-screen rectangles of this block's note markers, with their note ids
  /// (empty when hidden, not laid out, or without markers).
  List<(Rect, String)> noteMarkers() {
    final b = widget.block;
    final p = _paragraph;
    if (b is! TextBlock || widget.hidden || p == null || !b.runs.any((r) => r.noteId != null)) return const [];
    final out = <(Rect, String)>[];
    var offset = 0;
    for (final r in b.runs) {
      final end = offset + r.text.length;
      if (r.noteId != null) {
        final boxes = p.getBoxesForSelection(TextSelection(baseOffset: offset, extentOffset: end));
        if (boxes.isNotEmpty) {
          final local = boxes.map((x) => x.toRect()).reduce((a, c) => a.expandToInclude(c));
          out.add((MatrixUtils.transformRect(p.getTransformTo(null), local), r.noteId!));
        }
      }
      offset = end;
    }
    return out;
  }

  /// Distance from this block's top to the line holding [offset].
  double? offsetOfText(int offset) {
    final p = _paragraph;
    final box = context.findRenderObject() as RenderBox?;
    if (p == null || box == null) return null;
    final caret = p.getOffsetForCaret(TextPosition(offset: offset), Rect.zero).dy;
    return p.localToGlobal(Offset(0, caret)).dy - box.localToGlobal(Offset.zero).dy;
  }

  /// The block's runs as spans, split where search matches start and end so
  /// matches get a background (the current one stronger).
  List<TextSpan> _spans(TextBlock b) {
    final accent = widget.settings.accent;
    // Search matches (the current one stronger) over the sentence TTS is speaking.
    final marks = <(int, int, double)>[
      for (final (a, z, current) in widget.highlights) (a, z, current ? 0.55 : 0.22),
      if (widget.speaking case (final a, final z)) (a, z, 0.25),
    ];
    final out = <TextSpan>[];
    var offset = 0;
    for (final r in b.runs) {
      final style = _runStyle(r, widget.style, accent: accent);
      final recognizer = r.noteId != null && widget.onNote != null ? _tapNote(r.noteId!) : null;
      final end = offset + r.text.length;
      // Cut points inside this run.
      final cuts = <int>{offset, end};
      for (final (a, z, _) in marks) {
        if (a > offset && a < end) cuts.add(a);
        if (z > offset && z < end) cuts.add(z);
      }
      final points = cuts.toList()..sort();
      for (var i = 0; i + 1 < points.length; i++) {
        final (from, to) = (points[i], points[i + 1]);
        final mark = marks.where((m) => m.$1 <= from && to <= m.$2).firstOrNull;
        out.add(TextSpan(
          text: r.text.substring(from - offset, to - offset),
          style: mark == null ? style : style.copyWith(backgroundColor: accent.withValues(alpha: mark.$3)),
          recognizer: recognizer,
        ));
      }
      offset = end;
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.settings;
    _disposeRecognizers();
    if (widget.hidden) return const SizedBox.shrink();
    final pad = EdgeInsets.fromLTRB(s.horizontalPadding, 0, s.horizontalPadding, s.fontSize * s.paragraphSpacing);
    return switch (widget.block) {
      SceneBreak() => Padding(
          padding: pad.copyWith(top: s.fontSize * 0.5),
          child: Center(key: _unitKey, child: Text('* * *', style: widget.style.copyWith(color: widget.style.color!.withValues(alpha: 0.6)))),
        ),
      final ImageBlock b => Padding(
          padding: pad,
          child: KeyedSubtree(
            key: _unitKey,
            child: ReaderImage(block: b, mode: s.imageMode, load: widget.loadImage, color: widget.style.color!),
          ),
        ),
      final TextBlock b => Padding(
          padding: pad.copyWith(left: b.kind == TextKind.quote || b.kind == TextKind.listItem ? s.horizontalPadding + s.fontSize : null),
          child: RichText(
            key: _textKey,
            textAlign: s.justify && b.kind == TextKind.paragraph ? TextAlign.justify : TextAlign.start,
            text: TextSpan(
              style: b.kind == TextKind.heading
                  ? widget.style.copyWith(fontWeight: FontWeight.bold, fontSize: widget.style.fontSize! * (b.level <= 2 ? 1.3 : 1.15))
                  : b.kind == TextKind.quote
                      ? widget.style.copyWith(fontStyle: FontStyle.italic)
                      : widget.style,
              children: [
                if (b.kind == TextKind.listItem) const TextSpan(text: ''),
                ..._spans(b),
              ],
            ),
          ),
        ),
    };
  }
}

/// Under a locked chapter's title when the source's login has run out.
class _LoginCard extends StatelessWidget {
  const _LoginCard({required this.color, required this.padding, required this.onLogIn});
  final Color color;
  final double padding;
  final VoidCallback onLogIn;
  @override
  Widget build(BuildContext context) => Padding(
        key: const ValueKey('login-card'),
        padding: EdgeInsets.fromLTRB(padding, 0, padding, 24),
        child: Column(children: [
          Text('Preview only: your login has expired.', textAlign: TextAlign.center, style: TextStyle(color: color.withValues(alpha: 0.7))),
          TextButton(onPressed: onLogIn, child: const Text('Log in')),
        ]),
      );
}

class _ChapterHeader extends StatelessWidget {
  const _ChapterHeader({required this.title, required this.color, required this.padding});
  final String title;
  final Color color;
  final double padding;
  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(padding, 48, padding, 24),
        child: Column(children: [
          Divider(color: color.withValues(alpha: 0.25)),
          const SizedBox(height: 16),
          Text(title, textAlign: TextAlign.center, style: TextStyle(color: color.withValues(alpha: 0.75), fontSize: 15, fontWeight: FontWeight.w600)),
        ]),
      );
}

/// The end of the column: the end of a section (with a button to the next
/// one) or of the novel (by the source's status).
class _EndCard extends StatelessWidget {
  const _EndCard({super.key, required this.color, required this.text, this.next, this.onNext});
  final Color color;
  final String text;
  final String? next;
  final VoidCallback? onNext;
  @override
  Widget build(BuildContext context) => _EdgeCard(
        color: color,
        text: text,
        buttonLabel: next == null ? null : 'Continue to $next',
        onPressed: onNext,
        padding: const EdgeInsets.symmetric(vertical: 64, horizontal: 24),
      );
}

/// A line of text with an optional button: the start or end of a section.
class _EdgeCard extends StatelessWidget {
  const _EdgeCard({required this.color, required this.text, this.buttonLabel, this.onPressed, required this.padding});
  final Color color;
  final String text;
  final String? buttonLabel;
  final VoidCallback? onPressed;
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) => Padding(
        padding: padding,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(text, textAlign: TextAlign.center, style: TextStyle(color: color.withValues(alpha: 0.6))),
          if (buttonLabel != null) ...[
            const SizedBox(height: 16),
            FilledButton.tonal(onPressed: onPressed, child: Text(buttonLabel!, overflow: TextOverflow.ellipsis)),
          ],
        ]),
      );
}

class _Chrome extends StatelessWidget {
  const _Chrome({
    required this.visible,
    required this.onHover,
    required this.title,
    required this.onBack,
    required this.onSettings,
    required this.onChapters,
    required this.onSearch,
    required this.reading,
    required this.onTts,
    this.resumeLabel,
    this.onResume,
  });
  /// Shown. Hidden, the bars are still laid out (invisible, not tappable), so a mouse or stylus
  /// hovering over where they are can bring them in ([onHover]).
  final bool visible;

  /// A mouse or stylus moved onto (true) or off (false) one of the bars' areas.
  final ValueChanged<bool> onHover;

  final String title;
  final VoidCallback onBack;
  final VoidCallback onSettings;
  final VoidCallback onChapters;
  final VoidCallback onSearch;

  /// TTS is speaking right now (the button stops it).
  final bool reading;
  final VoidCallback onTts;

  /// Shown when reading before the furthest point, e.g. "Ch. 4444".
  final String? resumeLabel;
  final VoidCallback? onResume;

  /// [bar] in a hover area of its own size. The area only notices hover (mouse, stylus; touch
  /// has none): taps and clicks go through to the page while the bar is hidden.
  Widget _bar(Widget bar) => MouseRegion(
        hitTestBehavior: HitTestBehavior.translucent,
        onEnter: (_) => onHover(true),
        onExit: (_) => onHover(false),
        child: IgnorePointer(
          ignoring: !visible,
          child: ExcludeSemantics(excluding: !visible, child: Opacity(opacity: visible ? 1 : 0, child: bar)),
        ),
      );

  @override
  Widget build(BuildContext context) => Column(children: [
        _bar(Material(
          elevation: 2,
          child: SafeArea(
            bottom: false,
            child: ListTile(
              leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: onBack),
              title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
              trailing: resumeLabel == null
                  ? null
                  : TextButton.icon(
                      icon: const Icon(Icons.fast_forward),
                      label: Text('Resume $resumeLabel'),
                      onPressed: onResume,
                    ),
            ),
          ),
        )),
        const Spacer(),
        _bar(Material(
          elevation: 2,
          child: SafeArea(
            top: false,
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
              IconButton(icon: const Icon(Icons.format_list_bulleted), tooltip: 'Chapters', onPressed: onChapters),
              IconButton(icon: const Icon(Icons.search), tooltip: 'Search', onPressed: onSearch),
              IconButton(
                icon: Icon(reading ? Icons.stop_circle_outlined : Icons.record_voice_over_outlined),
                tooltip: reading ? 'Stop TTS' : 'Start TTS',
                onPressed: onTts,
              ),
              IconButton(icon: const Icon(Icons.settings_outlined), tooltip: 'Reader settings', onPressed: onSettings),
            ]),
          ),
        )),
      ]);
}

/// The reader's chapter list: starts at the current chapter, finds by number
/// or title, offers "Resume"; pops with the picked chapter index.
class _ChapterSheet extends StatefulWidget {
  const _ChapterSheet({required this.chapters, required this.current, required this.resume, required this.isRead});
  final List<ChapterWithState> chapters;
  final int current;
  final int? resume;
  final bool Function(int) isRead;

  @override
  State<_ChapterSheet> createState() => _ChapterSheetState();
}

class _ChapterSheetState extends State<_ChapterSheet> {
  static const _extent = 52.0;
  late final _scroll = ScrollController(initialScrollOffset: math.max(0, (widget.current - 3) * _extent));
  int? _found;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _find(String query) {
    final i = findChapter(widget.chapters, query);
    if (i < 0) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text('No chapter matches "$query"')));
      return;
    }
    setState(() => _found = i);
    _scroll.jumpTo(math.min(math.max(0, (i - 3) * _extent), _scroll.position.maxScrollExtent));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final resume = widget.resume;
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
        child: Row(children: [
          Expanded(child: Text('Chapters', style: theme.textTheme.titleMedium)),
          if (resume != null)
            FilledButton.tonalIcon(
              icon: const Icon(Icons.fast_forward),
              label: Text('Resume', overflow: TextOverflow.ellipsis),
              onPressed: () => Navigator.pop(context, resume),
            ),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: TextField(
          decoration: const InputDecoration(prefixIcon: Icon(Icons.manage_search), hintText: 'Chapter number or title', isDense: true),
          textInputAction: TextInputAction.search,
          onSubmitted: (q) => q.trim().isEmpty ? null : _find(q.trim()),
        ),
      ),
      const SizedBox(height: 4),
      Expanded(
        child: Scrollbar(
          controller: _scroll,
          interactive: true,
          child: ListView.builder(
            controller: _scroll,
            itemExtent: _extent,
            itemCount: widget.chapters.length,
            itemBuilder: (context, i) {
              final c = widget.chapters[i];
              final read = widget.isRead(i);
              return ListTile(
                dense: true,
                selected: i == widget.current || i == _found,
                selectedTileColor: theme.colorScheme.secondaryContainer,
                title: Text(c.chapter.name,
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: read && i != widget.current ? theme.disabledColor : null)),
                trailing: i == widget.current
                    ? const Text('Reading')
                    : i == resume
                        ? const Icon(Icons.fast_forward, size: 18)
                        : read
                            ? const Icon(Icons.check_circle_outline, size: 18)
                            : null,
                onTap: () => Navigator.pop(context, i),
              );
            },
          ),
        ),
      ),
    ]);
  }
}

class _ProgressFooter extends StatelessWidget {
  const _ProgressFooter({required this.title, required this.progress, required this.color, required this.background});
  final String title;
  final double progress;
  final Color color, background;

  @override
  Widget build(BuildContext context) {
    final muted = color.withValues(alpha: 0.6);
    return ColoredBox(
      color: background,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        LinearProgressIndicator(value: progress, minHeight: 2, color: muted, backgroundColor: color.withValues(alpha: 0.12)),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
          child: Row(children: [
            Expanded(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: muted, fontSize: 12))),
            const SizedBox(width: 12),
            Text('${(progress * 100).round()}%', style: TextStyle(color: muted, fontSize: 12, fontFeatures: const [FontFeature.tabularFigures()])),
          ]),
        ),
      ]),
    );
  }
}

/// Spinner that offers a retry if loading takes unusually long.
class _LoadingPlaceholder extends StatefulWidget {
  const _LoadingPlaceholder({super.key, required this.color, required this.onRetry});
  final Color color;
  final VoidCallback onRetry;
  @override
  State<_LoadingPlaceholder> createState() => _LoadingPlaceholderState();
}

class _LoadingPlaceholderState extends State<_LoadingPlaceholder> {
  Timer? _timer;
  var _slow = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(seconds: 10), () => mounted ? setState(() => _slow = true) : null);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          CircularProgressIndicator(color: widget.color.withValues(alpha: 0.6)),
          if (_slow) ...[
            const SizedBox(height: 16),
            Text('Still loading…', style: TextStyle(color: widget.color.withValues(alpha: 0.7))),
            TextButton(onPressed: widget.onRetry, child: const Text('Retry')),
          ],
        ]),
      );
}
