import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'package:flutter/services.dart';
import 'package:flutter_media_session/flutter_media_session.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// What the system's media controls ask TTS to do.
enum MediaCommand { play, pause, next, previous, stop }

/// A media control press, or an interruption ([interruption]: another app speaking briefly, a
/// call; the pause and the play that follow it).
typedef MediaControlEvent = ({MediaCommand command, bool interruption});

/// The system's media controls for TTS: the notification, lock screen, Bluetooth and Android Auto
/// on Android, the media overlay on Windows. Our own narrow interface over flutter_media_session,
/// like the speech engine's, so the TTS controller doesn't depend on the plugin.
abstract class MediaControls {
  /// Shows the controls for chapter [title] of [novel] (or updates them), with [artworkUri]
  /// when there's a cover the system can load.
  Future<void> show({required String title, required String novel, String? artworkUri});

  Future<void> setPlaying(bool playing);

  /// Removes the controls (TTS stopped).
  Future<void> hide();

  Stream<MediaControlEvent> get events;
}

/// Media controls through flutter_media_session. The plugin owns audio focus (the voice's player
/// asks for none), so it pauses for calls and pauses spoken content for navigation prompts
/// instead of ducking it. Where the plugin isn't available (tests, unsupported platforms) it does
/// nothing.
class SessionMediaControls implements MediaControls {
  final _session = FlutterMediaSession();
  final _events = StreamController<MediaControlEvent>.broadcast();
  StreamSubscription<MediaAction>? _actions;
  var _active = false;

  @override
  Stream<MediaControlEvent> get events => _events.stream;

  static const _commands = {
    'play': MediaCommand.play,
    'pause': MediaCommand.pause,
    'skipToNext': MediaCommand.next,
    'skipToPrevious': MediaCommand.previous,
    'stop': MediaCommand.stop,
  };

  void _onAction(MediaAction action) {
    final command = _commands[action.name];
    if (command != null) _events.add((command: command, interruption: action.isInterruption));
  }

  /// Runs [call], ignoring a missing plugin (nothing to control there).
  Future<void> _guard(Future<void> Function() call) async {
    try {
      await call();
    } on MissingPluginException {
      // No media session on this platform or in tests.
    } on UnimplementedError {
      // The plugin doesn't implement this on this platform.
    }
  }

  @override
  Future<void> show({required String title, required String novel, String? artworkUri}) => _guard(() async {
        final platform = FlutterMediaSessionPlatform.instance;
        if (!_active) {
          _active = true;
          _actions ??= platform.onMediaAction.listen(_onAction, onError: (Object _) {});
          await _session.setAutoHandleInterruptions(true);
          await _session.setPauseWhenDucked(true);
          await _session.activate();
          await platform.updateAvailableActions({MediaAction.play, MediaAction.pause, MediaAction.skipToNext, MediaAction.skipToPrevious, MediaAction.stop});
        }
        await platform.updateMetadata(MediaMetadata(title: title, artist: novel, album: novel, artworkUri: artworkUri));
      });

  @override
  Future<void> setPlaying(bool playing) => _guard(() async {
        if (!_active) return;
        await FlutterMediaSessionPlatform.instance.updatePlaybackState(PlaybackState(status: playing ? PlaybackStatus.playing : PlaybackStatus.paused));
      });

  @override
  Future<void> hide() => _guard(() async {
        if (!_active) return;
        _active = false;
        await _session.deactivate();
      });
}

/// Gives the app its ID on Windows, the same as the Android application ID (`.dev` for debug and
/// profile builds, like the Android test build), so the media overlay can tell it apart. Only the
/// ID: with a display name the plugin would also create a Start Menu shortcut, so the overlay
/// shows no name until an installer registers one.
Future<void> setWindowsAppId() async {
  if (!Platform.isWindows) return;
  try {
    await FlutterMediaSession().setAppId(kReleaseMode ? 'net.lunyx.yxreader' : 'net.lunyx.yxreader.dev');
  } on Object {
    // Without an ID the overlay still works, as an unknown application.
  }
}

/// The app's media controls. Tests can override it with a fake.
final mediaControlsProvider = Provider<MediaControls>((ref) => SessionMediaControls());

/// A cover to give the system, which loads it itself: a web address or a local file. (A source
/// whose covers need its own headers won't show one there.)
String? systemArtwork(String? cover) {
  if (cover == null) return null;
  final uri = Uri.tryParse(cover);
  if (uri == null) return null;
  if (uri.scheme == 'http' || uri.scheme == 'https' || uri.scheme == 'file') return cover;
  return cover.startsWith('/') || RegExp(r'^[A-Za-z]:[\\/]').hasMatch(cover) ? cover : null;
}
