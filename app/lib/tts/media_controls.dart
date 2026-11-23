import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_media_session/flutter_media_session.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// What the system's media controls ask TTS to do. [playItem]: an entry of the library was picked
/// (Android Auto), or the system resumes the saved one (see [MediaControls.setResumption]).
enum MediaCommand { play, pause, next, previous, stop, playItem }

/// A media control press, or an interruption ([interruption]: another app speaking briefly, a
/// call; the pause and the play that follow it). For [MediaCommand.playItem]: the entry's id
/// ([item]), and whether it is the system resuming it ([resumed]: Android Auto connecting, a
/// Bluetooth play) rather than a pick.
typedef MediaControlEvent = ({MediaCommand command, bool interruption, String? item, bool resumed});

/// An entry of the library media browsers show (Android Auto): a folder ([browsable]) or something
/// to play ([playable]), or both.
class LibraryEntry {
  const LibraryEntry({required this.id, required this.title, this.subtitle, this.artworkUri, this.browsable = false, this.playable = true});
  final String id;
  final String title;
  final String? subtitle;
  final String? artworkUri;
  final bool browsable;
  final bool playable;

  /// The library's top level is asked for as the children of this id.
  static const rootId = MediaLibraryItem.rootId;
}

/// The entries in library folder [parentId] ([LibraryEntry.rootId] for the top level).
typedef LibraryChildren = Future<List<LibraryEntry>> Function(String parentId);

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

  /// Offers a library to media browsers (Android Auto); a pick arrives as
  /// [MediaCommand.playItem]. Set once at startup, before anything plays.
  Future<void> setLibrary(LibraryChildren children);

  /// What the system resumes when it asks to play while nothing is (Android Auto connecting),
  /// kept while the app is closed; it arrives as [MediaCommand.playItem] with `resumed`.
  Future<void> setResumption(LibraryEntry? entry);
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
    if (action.name == 'playFromMediaId' && action.mediaId != null) {
      _events.add((command: MediaCommand.playItem, interruption: false, item: action.mediaId, resumed: action.isResumption));
      return;
    }
    final command = _commands[action.name];
    if (command != null) _events.add((command: command, interruption: action.isInterruption, item: null, resumed: false));
  }

  void _listen() => _actions ??= FlutterMediaSessionPlatform.instance.onMediaAction.listen(_onAction, onError: (Object _) {});

  static MediaLibraryItem _item(LibraryEntry e) =>
      MediaLibraryItem(id: e.id, title: e.title, subtitle: e.subtitle, artworkUri: e.artworkUri, isBrowsable: e.browsable, isPlayable: e.playable);

  /// Media browsers (Android Auto) and resuming exist on Android only.
  static bool get _browsers => Platform.isAndroid;

  @override
  Future<void> setLibrary(LibraryChildren children) => _guard(() async {
        if (!_browsers) return;
        _listen();
        await _session.setMediaLibrary(getChildren: (parent) async => [for (final e in await children(parent)) _item(e)]);
      });

  @override
  Future<void> setResumption(LibraryEntry? entry) => _guard(() async {
        if (_browsers) await _session.setResumptionItem(entry == null ? null : _item(entry));
      });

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
          _listen();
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
