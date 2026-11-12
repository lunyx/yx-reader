import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:webview_all/webview_all.dart';

import '../core/services.dart';
import 'epub.dart';

/// "View original": one document of an EPUB as the publisher made it, in the
/// in-app web view, with previous and next buttons through the book's reading
/// order. Starts at the document holding [key] (a chapter's place in the file),
/// or at the start of the book. Scripts don't run and links don't navigate.
class EpubViewerScreen extends ConsumerStatefulWidget {
  const EpubViewerScreen({super.key, required this.novel, required this.file, this.chapterKey});
  final String novel, file;
  final String? chapterKey;

  @override
  ConsumerState<EpubViewerScreen> createState() => _EpubViewerScreenState();
}

class _EpubViewerScreenState extends ConsumerState<EpubViewerScreen> {
  final _controller = WebViewController();
  EpubBook? _book;
  var _index = 0;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _open();
  }

  Future<void> _open() async {
    try {
      await _controller.setJavaScriptMode(JavaScriptMode.disabled);
      // The page comes from a string: nothing else may load into it.
      await _controller.setNavigationDelegate(NavigationDelegate(
        onNavigationRequest: (r) => r.url.startsWith('about:') || r.url.startsWith('data:') ? NavigationDecision.navigate : NavigationDecision.prevent,
      ));
      final book = await ref.read(servicesProvider).localSource.originalBook(widget.novel, widget.file);
      final key = widget.chapterKey;
      _book = book;
      _index = key == null ? 0 : (book.documentIndexOf(key) ?? 0);
      await _show();
    } on Object catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _show() async {
    final book = _book!;
    final page = await book.originalHtml(_index);
    await _controller.loadHtmlString(page);
    if (mounted) setState(() {});
  }

  void _go(int step) {
    final book = _book;
    if (book == null) return;
    final next = _index + step;
    if (next < 0 || next >= book.documentCount) return;
    _index = next;
    _show();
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
