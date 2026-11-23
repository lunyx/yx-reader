import 'dart:ui';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/app_log.dart';
import 'core/licenses.dart';
import 'core/services.dart';
import 'tts/tts_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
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
  final container = ProviderContainer(overrides: [servicesProvider.overrideWithValue(services)]);
  // TTS and its media controls from the start, not when a screen first asks: Android Auto can
  // start the app without a screen (no widgets are built) and browse its library or resume it.
  container.read(ttsControllerProvider);
  runApp(UncontrolledProviderScope(container: container, child: const YxReaderApp()));
}
