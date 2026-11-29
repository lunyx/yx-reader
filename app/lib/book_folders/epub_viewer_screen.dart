import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:webview_all/webview_all.dart';

import '../core/services.dart';
import 'epub.dart';
import 'epub_server.dart';

/// "View original": one document of an EPUB as the publisher made it, in the
/// in-app web view, loaded from a small server on this device that serves the
/// book's files straight from the zip. Previous and next move through the
/// book's reading order, and its own links work. Starts at the document holding
/// [chapterKey] (a chapter's place in the file), or at the start of the book.
/// Scripts don't run, and nothing outside the book loads.
class EpubViewerScreen extends ConsumerStatefulWidget {
  const EpubViewerScreen({super.key, required this.sourceId, required this.novel, required this.file, this.chapterKey});

  /// The book folder the novel is in.
  final String sourceId;
  final String novel, file;
  final String? chapterKey;

  @override
  ConsumerState<EpubViewerScreen> createState() => _EpubViewerScreenState();
}

class _EpubViewerScreenState extends ConsumerState<EpubViewerScreen> {
  final _controller = WebViewController();
  EpubBook? _book;
  EpubServer? _server;
  var _index = 0;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _open();
  }

  @override
  void dispose() {
    _server?.close();
    super.dispose();
  }

  Future<void> _open() async {
    try {
      final book = await ref.read(servicesProvider).bookFolders.originalBook(widget.sourceId, widget.novel, widget.file);
      final server = await EpubServer.start(book);
      if (!mounted) {
        await server.close();
        return;
      }
      _server = server;
      _book = book;
      final key = widget.chapterKey;
      _index = key == null ? 0 : (book.documentIndexOf(key) ?? 0);
      await _controller.setJavaScriptMode(JavaScriptMode.disabled);
      // Only the book's own files: its stylesheets, pictures and links.
      await _controller.setNavigationDelegate(NavigationDelegate(
        onNavigationRequest: (r) => r.url.startsWith('about:') || server.zipPathOf(r.url) != null ? NavigationDecision.navigate : NavigationDecision.prevent,
        onPageStarted: (url) {
          // A link inside the book moved to another document: keep the counter right.
          final path = server.zipPathOf(url);
          final i = path == null ? null : book.documentIndexOfPath(path);
          if (i != null && i != _index && mounted) setState(() => _index = i);
        },
      ));
      await _controller.loadRequest(server.urlOf(book.documentPath(_index)));
      if (mounted) setState(() {});
    } on Object catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  void _go(int step) {
    final book = _book, server = _server;
    if (book == null || server == null) return;
    final next = _index + step;
    if (next < 0 || next >= book.documentCount) return;
    setState(() => _index = next);
    _controller.loadRequest(server.urlOf(book.documentPath(next)));
  }

  @override
  Widget build(BuildContext context) {
    final book = _book;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.file, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16)),
        actions: [
          if (book != null) ...[
            IconButton(
              key: const ValueKey('original-previous'),
              icon: const Icon(Icons.navigate_before),
              tooltip: 'Previous',
              onPressed: _index > 0 ? () => _go(-1) : null,
            ),
            Center(child: Text('${_index + 1} / ${book.documentCount}')),
            IconButton(
              key: const ValueKey('original-next'),
              icon: const Icon(Icons.navigate_next),
              tooltip: 'Next',
              onPressed: _index < book.documentCount - 1 ? () => _go(1) : null,
            ),
          ],
        ],
      ),
      body: _error != null
          ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text('$_error', textAlign: TextAlign.center)))
          : book == null
              ? const Center(child: CircularProgressIndicator())
              : WebViewWidget(controller: _controller),
    );
  }
}
