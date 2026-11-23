import 'dart:ui';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/app_log.dart';
import 'core/licenses.dart';
import 'core/services.dart';
import 'tts/media_controls.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await setWindowsAppId(); // before any window shows media controls
  registerBundledLicenses();
  final services = await AppServices.start();
  // Uncaught errors go to the app log (always kept, viewable and exportable).
  FlutterError.onError = (details) {
    services.log.error(LogSource.app, 'Flutter error: ${details.exceptionAsString()}', stack: details.stack);
    FlutterError.presentError(details);
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    services.log.error(LogSource.app, 'Uncaught error', error: error, stack: stack);
    return false;
  };
  runApp(ProviderScope(
    overrides: [servicesProvider.overrideWithValue(services)],
    child: const YxReaderApp(),
  ));
}
