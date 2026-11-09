import 'package:flutter/material.dart';
import 'package:plugin_host/plugin_host.dart';

/// Cover image with the plugin's image headers; a neutral placeholder otherwise.
class Cover extends StatelessWidget {
  const Cover({super.key, required this.url, this.headers = const {}, this.userAgent});
  final String? url;
  final Map<String, String> headers;
  final String? userAgent;

  @override
  Widget build(BuildContext context) {
    final placeholder = ColoredBox(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: const Center(child: Icon(Icons.menu_book_outlined)),
    );
    final u = url;
    if (u == null || !u.startsWith('http')) return placeholder;
    return Image.network(
      u,
      headers: {'User-Agent': ?userAgent, ...headers},
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => placeholder,
      loadingBuilder: (_, child, progress) => progress == null ? child : placeholder,
    );
  }
}

/// The useful part of a `Failed to fetch <url>: <cause>` message.
String _detail(String message) => message.replaceFirst(RegExp(r'^Failed to fetch \S+: '), '');

/// A user-facing message for plugin and network failures.
String describeError(Object e) => switch (e) {
      PluginNetworkError(:final message) => 'Network error. Check your connection, or open the site in the browser.\n\n${_detail(message)}',
      PluginTimeout() => 'The source took too long to respond.',
      PluginScriptError(:final message) => 'The source failed: $message',
      PluginOutputError(:final message) => 'The source returned something unexpected: $message',
      PluginCrashed() => 'The source stopped unexpectedly. Try again.',
      PluginLoadError(:final message) => 'The plugin could not be loaded: $message',
      PluginNotLoaded() => 'The plugin is not installed.',
      _ => '$e',
    };

class ErrorRetry extends StatelessWidget {
  const ErrorRetry({super.key, required this.error, required this.onRetry, this.extra});
  final Object error;
  final VoidCallback onRetry;
  final Widget? extra;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(describeError(error), textAlign: TextAlign.center),
            const SizedBox(height: 12),
            Wrap(spacing: 8, children: [FilledButton(onPressed: onRetry, child: const Text('Retry')), ?extra]),
          ]),
        ),
      );
}

/// Grid column count for a width (adapts on fold/unfold and window resizes).
int gridColumns(double width, {double target = 140}) => (width / target).floor().clamp(2, 12);
