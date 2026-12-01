/// Why a plugin call failed. Every error names the plugin and the method.
sealed class PluginException implements Exception {
  const PluginException(this.pluginId, this.method, this.message);

  final String pluginId;

  /// Plugin method (`popularNovels`, …), or `load`.
  final String method;
  final String message;

  @override
  String toString() => '$runtimeType($pluginId.$method): $message';
}

/// The plugin isn't loaded (never loaded, or unloaded).
final class PluginNotLoaded extends PluginException {
  const PluginNotLoaded(String pluginId, String method)
      : super(pluginId, method, 'Plugin is not loaded');
}

/// The plugin's code failed to load or doesn't look like a plugin.
final class PluginLoadError extends PluginException {
  const PluginLoadError(super.pluginId, super.method, super.message, {this.stack});
  final String? stack;
}

/// The plugin's code threw while running a method.
final class PluginScriptError extends PluginException {
  const PluginScriptError(super.pluginId, super.method, super.message,
      {required this.jsName, this.stack});

  /// JS error name (`TypeError`, `Error`, …).
  final String jsName;
  final String? stack;
}

/// A request the plugin made failed at the network level (offline, DNS, TLS…).
final class PluginNetworkError extends PluginException {
  const PluginNetworkError(super.pluginId, super.method, super.message);
}

/// The call exceeded its time limit, or the plugin ran JS for too long without yielding.
final class PluginTimeout extends PluginException {
  const PluginTimeout(super.pluginId, super.method, super.message);
}

/// The plugin exhausted its memory or the worker crashed. The runtime is
/// recycled automatically; retrying may succeed.
final class PluginCrashed extends PluginException {
  const PluginCrashed(super.pluginId, super.method, super.message);
}

/// The plugin returned something that isn't a valid result.
final class PluginOutputError extends PluginException {
  const PluginOutputError(super.pluginId, super.method, super.message);
}
