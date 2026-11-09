import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';

/// Keeps the app running in the background while long work (downloads) is in
/// progress, with a progress notification. On Android this is a foreground
/// service (`DownloadService.kt`); desktop platforms don't kill background
/// apps, so there it does nothing.
abstract class BackgroundKeepAlive {
  factory BackgroundKeepAlive.forPlatform() => Platform.isAndroid ? AndroidKeepAlive() : NoKeepAlive();

  /// Starts keeping the app alive, or updates the notification. Tapping it
  /// opens [route] in the app.
  Future<void> show({required String title, required String text, required int done, required int total, String? route});

  /// A separate notification that some work finished; tapping it opens [route].
  Future<void> notifyFinished({required int id, required String title, required String text, String? route});

  /// Routes from tapped notifications while the app runs.
  Stream<String> get openRequests;

  /// The route of a notification that launched the app, once.
  Future<String?> takePendingRoute();

  Future<void> stop();

  /// The notification's Cancel action.
  Stream<void> get cancelRequests;
}

class AndroidKeepAlive implements BackgroundKeepAlive {
  AndroidKeepAlive() {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'cancel') _cancel.add(null);
      if (call.method == 'open' && call.arguments is String) _open.add(call.arguments as String);
    });
  }

  static const _channel = MethodChannel('yx_reader/keep_alive');
  final _cancel = StreamController<void>.broadcast();
  final _open = StreamController<String>.broadcast();

  @override
  Stream<String> get openRequests => _open.stream;

  @override
  Future<String?> takePendingRoute() => _channel.invokeMethod<String>('takePendingRoute');

  @override
  Future<void> notifyFinished({required int id, required String title, required String text, String? route}) =>
      _channel.invokeMethod('finished', {'id': id, 'title': title, 'text': text, 'route': route});

  @override
  Stream<void> get cancelRequests => _cancel.stream;

  @override
  Future<void> show({required String title, required String text, required int done, required int total, String? route}) =>
      _channel.invokeMethod('show', {'title': title, 'text': text, 'done': done, 'total': total, 'route': route});

  @override
  Future<void> stop() => _channel.invokeMethod('stop');
}

class NoKeepAlive implements BackgroundKeepAlive {
  @override
  Stream<void> get cancelRequests => const Stream.empty();
  @override
  Stream<String> get openRequests => const Stream.empty();
  @override
  Future<String?> takePendingRoute() async => null;
  @override
  Future<void> notifyFinished({required int id, required String title, required String text, String? route}) async {}
  @override
  Future<void> show({required String title, required String text, required int done, required int total, String? route}) async {}
  @override
  Future<void> stop() async {}
}
