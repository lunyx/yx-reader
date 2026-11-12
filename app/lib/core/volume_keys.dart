import 'dart:async';

import 'package:flutter/services.dart';

/// The phone's volume buttons as page turns. Android only: while [setActive]
/// is true the activity swallows the buttons (the volume doesn't change, no
/// volume panel) and reports each press here; otherwise they work as usual.
class VolumeKeys {
  VolumeKeys._() {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'key') _presses.add(call.arguments == 'up' ? VolumeKey.up : VolumeKey.down);
    });
  }

  static final instance = VolumeKeys._();
  static const _channel = MethodChannel('yx_reader/volume_keys');

  final _presses = StreamController<VolumeKey>.broadcast();

  /// Presses of the buttons while active.
  Stream<VolumeKey> get presses => _presses.stream;

  var _active = false;

  /// Whether the buttons are taken over. Cheap to call again with the same value.
  Future<void> setActive(bool active) async {
    if (active == _active) return;
    _active = active;
    try {
      await _channel.invokeMethod<void>('setActive', active);
    } on MissingPluginException {
      // Not Android: the buttons don't exist or aren't ours to take.
    }
  }
}

enum VolumeKey { up, down }
