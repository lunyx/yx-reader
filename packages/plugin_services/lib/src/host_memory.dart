/// Hosts something was found true of, each remembered for a limited time.
///
/// Used by the HTTP client to skip a step that is known to fail (or known to
/// work) for a host, without remembering it forever: a site's protection changes.
class HostMemory {
  HostMemory(this.lifetime, this._now);

  /// How long a host stays remembered.
  final Duration lifetime;
  final DateTime Function() _now;
  final _since = <String, DateTime>{};

  /// Whether [host] was added less than [lifetime] ago.
  bool has(String host) {
    final since = _since[host];
    if (since == null) return false;
    if (_now().difference(since) < lifetime) return true;
    _since.remove(host);
    return false;
  }

  /// Remembers [host] from now (again, if it already was).
  void add(String host) => _since[host] = _now();

  void remove(String host) => _since.remove(host);
}
