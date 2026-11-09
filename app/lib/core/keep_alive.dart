import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';

/// Keeps the app running in the background while long work (downloads) is in
/// progress, with a progress notification. On Android this is a foreground
/// service (`DownloadService.kt`); desktop platforms don't kill background
/// apps, so there it does nothing.
abstract class BackgroundKeepAlive {
  factory BackgroundKeepAlive.forPlatform() => Platform.isAndroid ? AndroidKeepAlive() : NoKeepAlive();

  /// Starts keeping the app alive, or updates the notification.
  Future<void> show({required String title, required String text, required int done, required int total});

  Future<void> stop();

  /// The notification's Cancel action.
  Stream<void> get cancelRequests;
}

class AndroidKeepAlive implements BackgroundKeepAlive {
  AndroidKeepAlive() {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'cancel') _cancel.add(null);
    });
  }

  static const _channel = MethodChannel('yx_reader/keep_alive');
  final _cancel = StreamController<void>.broadcast();

  @override
  Stream<void> get cancelRequests => _cancel.stream;

  @override
  Future<void> show({required String title, required String text, required int done, required int total}) =>
      _channel.invokeMethod('show', {'title': title, 'text': text, 'done': done, 'total': total});

  @override
  Future<void> stop() => _channel.invokeMethod('stop');
}

class NoKeepAlive implements BackgroundKeepAlive {
  @override
  Stream<void> get cancelRequests => const Stream.empty();
  @override
  Future<void> show({required String title, required String text, required int done, required int total}) async {}
  @override
  Future<void> stop() async {}
}
