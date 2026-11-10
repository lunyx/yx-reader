/// Remembers which sources just hit a Cloudflare check that the solver
/// couldn't answer because it was unreachable (and the web view prompt was
/// skipped), so the error shown for that source can say why. The plugin's own
/// error (e.g. "Captcha error" or "unexpected token '<'") says nothing about the solver.
class BlockedNotes {
  BlockedNotes({DateTime Function()? now, this.memory = const Duration(minutes: 5)}) : _now = now ?? DateTime.now;

  final DateTime Function() _now;
  final Duration memory;
  final _at = <String, DateTime>{};

  static const hint = "Blocked by a Cloudflare check, and the solver isn't reachable.";

  void add(String? pluginId) {
    if (pluginId != null) _at[pluginId] = _now();
  }

  /// The explanation to show with [pluginId]'s error, if it was blocked recently.
  String? hintFor(String? pluginId) {
    final at = pluginId == null ? null : _at[pluginId];
    return at != null && _now().difference(at) < memory ? hint : null;
  }
}
