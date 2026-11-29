import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:plugin_host/plugin_host.dart';

import 'package:plugin_services/plugin_services.dart' show offlineMessage;
import '../sources/plugin_manager.dart' show PluginDownloadError, SourceNotInstalled;
import 'services.dart';

/// Cover image from the on-disk cover cache (instant after the first load),
/// fetched with the plugin's image headers; a neutral placeholder otherwise.
class Cover extends ConsumerStatefulWidget {
  const Cover({super.key, required this.url, this.headers = const {}, this.pluginId});
  final String? url;
  final Map<String, String> headers;
  final String? pluginId;

  @override
  ConsumerState<Cover> createState() => _CoverState();
}

class _CoverState extends ConsumerState<Cover> {
  File? _file;
  String? _for;

  void _resolve() {
    final url = widget.url;
    if (url == _for) return;
    _for = url;
    _file = null;
    // A web address, or a picture inside a book folder's book (read by the cover cache).
    if (url == null || !(url.startsWith('http') || url.startsWith('epub-image:'))) return;
    final covers = ref.read(servicesProvider).covers;
    _file = covers.cachedSync(url);
    if (_file != null) return;
    covers.get(url, headers: widget.headers, pluginId: widget.pluginId).then((f) {
      if (mounted && _for == url && f != null) setState(() => _file = f);
    });
  }

  @override
  Widget build(BuildContext context) {
    _resolve();
    final placeholder = ColoredBox(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: const Center(child: Icon(Icons.menu_book_outlined)),
    );
    final f = _file;
    if (f == null) return placeholder;
    return LayoutBuilder(builder: (context, c) {
      final px = c.maxWidth.isFinite ? (c.maxWidth * MediaQuery.devicePixelRatioOf(context)).round() : null;
      return Image.file(f, fit: BoxFit.cover, cacheWidth: px, gaplessPlayback: true, errorBuilder: (_, _, _) => placeholder);
    });
  }
}

/// The useful part of a `Failed to fetch <url>: <cause>` message.
String _detail(String message) => message.replaceFirst(RegExp(r'^Failed to fetch \S+: '), '');

/// A user-facing message for plugin and network failures.
String describeError(Object e) => switch (e) {
      PluginNetworkError(:final message) when message.startsWith(offlineMessage) => "You're offline.",
      PluginNetworkError(:final message) => 'Network error. Check your connection, or open the site in the browser.\n\n${_detail(message)}',
      PluginTimeout() => 'The source took too long to respond.',
      PluginScriptError(:final message) when message.contains("token: '<'") || message.contains('Unexpected token <') =>
        'The site returned a web page instead of data (a block page, Cloudflare check or site error). Open it in the browser to see which.',
      PluginScriptError(:final message) => 'The source failed: $message',
      PluginOutputError(:final message) => 'The source returned something unexpected: $message',
      PluginCrashed() => 'The source stopped unexpectedly. Try again.',
      PluginLoadError(:final message) => 'The plugin could not be loaded: $message',
      PluginNotLoaded() => 'The plugin is not installed.',
      PluginDownloadError(:final host, :final detail) =>
        "Couldn't download this source's plugin from its repository ($host). The source's own site wasn't contacted.\n\n$detail",
      SourceNotInstalled(:final pluginId) => "This novel's source ($pluginId) isn't installed.",
      _ => '$e',
    };

class ErrorRetry extends StatelessWidget {
  const ErrorRetry({super.key, required this.error, required this.onRetry, this.extra, this.hint});
  final Object error;

  /// Why it happened, when the error alone doesn't say (e.g. blocked while the solver is unreachable).
  final String? hint;
  final VoidCallback onRetry;
  final Widget? extra;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(describeError(error), textAlign: TextAlign.center),
            if (hint != null) ...[const SizedBox(height: 8), Text(hint!, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall)],
            const SizedBox(height: 12),
            Wrap(spacing: 8, children: [FilledButton(onPressed: onRetry, child: const Text('Retry')), ?extra]),
          ]),
        ),
      );
}

/// Room at the end of a scrolling screen for the system navigation bar, which
/// the app draws under (edge to edge). Zero where a bottom bar already
/// accounts for it. A list with its own padding, or a CustomScrollView, doesn't
/// add this by itself, so the last items would sit under the bar.
class BottomInset extends StatelessWidget {
  const BottomInset({super.key});

  @override
  Widget build(BuildContext context) => SizedBox(height: MediaQuery.paddingOf(context).bottom);
}

/// [BottomInset] for a CustomScrollView.
class SliverBottomInset extends StatelessWidget {
  const SliverBottomInset({super.key});

  @override
  Widget build(BuildContext context) => const SliverToBoxAdapter(child: BottomInset());
}

/// Grid column count for a width (adapts on fold/unfold and window resizes).
int gridColumns(double width, {double target = 140}) => (width / target).floor().clamp(2, 12);
