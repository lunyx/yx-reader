import 'js_engine.dart';
import 'jsf_engine.dart';

/// The engine the app uses. Changing engines means adding an adapter and
/// editing this line; nothing else names a concrete engine.
const JsEngineFactory defaultJsEngineFactory = JsfEngine.new;
