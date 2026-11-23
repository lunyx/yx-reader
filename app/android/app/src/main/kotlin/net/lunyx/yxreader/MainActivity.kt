package net.lunyx.yxreader

import android.Manifest
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.view.KeyEvent
import dev.wyrin.flutter_media_session.FlutterMediaSessionActivity
import dev.wyrin.flutter_media_session.FlutterMediaSessionEngine
import dev.wyrin.flutter_media_session.FlutterMediaSessionService
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * The app's screen. Its Flutter engine is shared with the media service (see the
 * background_engine meta-data in the manifest): Android Auto can start the app without a screen,
 * the screen attaches to that engine when the app is opened, and the engine keeps running when
 * the screen closes. So the channels here are set up each time a screen attaches, and removed
 * when it goes.
 */
class MainActivity : FlutterMediaSessionActivity() {
    private var askedForNotifications = false

    /** The engine was already running when this screen attached (Dart has started up). */
    private var engineWasRunning = false
    private var channel: MethodChannel? = null

    /** The volume buttons turn pages while the reader asks for them (see VolumeKeys in Dart). */
    private var volumeChannel: MethodChannel? = null
    private var takeVolumeKeys = false

    /** Route from a tapped notification that Dart hasn't taken yet (cold start). */
    private var pendingRoute: String? = null

    override fun provideFlutterEngine(context: Context): FlutterEngine {
        engineWasRunning = FlutterMediaSessionEngine.isRunning()
        return super.provideFlutterEngine(context)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Back from the main screen: to the background, as Android 12+ does for
        // launcher apps, instead of finishing (which ends the Flutter session).
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "yx_reader/system").setMethodCallHandler { call, result ->
            if (call.method == "moveToBack") result.success(moveTaskToBack(true)) else result.notImplemented()
        }
        val volume = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "yx_reader/volume_keys")
        volumeChannel = volume
        volume.setMethodCallHandler { call, result ->
            if (call.method == "setActive") {
                takeVolumeKeys = call.arguments as? Boolean ?: false
                result.success(null)
            } else {
                result.notImplemented()
            }
        }
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "yx_reader/keep_alive")
        this.channel = channel
        val route = intent?.let(::routeOf)
        // Dart asks for a launch route when it starts; an engine already running asked long ago.
        if (engineWasRunning && route != null) channel.invokeMethod("open", route) else pendingRoute = route
        DownloadService.onCancel = { runOnUiThread { channel.invokeMethod("cancel", null) } }
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "show" -> {
                    askForNotifications()
                    DownloadService.show(
                        applicationContext,
                        call.argument<String>("title") ?: "",
                        call.argument<String>("text") ?: "",
                        call.argument<Int>("done") ?: 0,
                        call.argument<Int>("total") ?: 0,
                        call.argument<String>("route"),
                    )
                    result.success(null)
                }
                "finished" -> {
                    DownloadService.notifyFinished(
                        applicationContext,
                        call.argument<Int>("id") ?: 0,
                        call.argument<String>("title") ?: "",
                        call.argument<String>("text") ?: "",
                        call.argument<String>("route"),
                    )
                    result.success(null)
                }
                "takePendingRoute" -> {
                    result.success(pendingRoute)
                    pendingRoute = null
                }
                "stop" -> {
                    DownloadService.stop(applicationContext)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    // While the reader wants them, the volume buttons are page turns: a press is
    // sent to Dart and swallowed (so the volume panel stays away); holding repeats nothing.
    override fun dispatchKeyEvent(event: KeyEvent): Boolean {
        if (takeVolumeKeys && (event.keyCode == KeyEvent.KEYCODE_VOLUME_UP || event.keyCode == KeyEvent.KEYCODE_VOLUME_DOWN)) {
            if (event.action == KeyEvent.ACTION_DOWN && event.repeatCount == 0) {
                volumeChannel?.invokeMethod("key", if (event.keyCode == KeyEvent.KEYCODE_VOLUME_UP) "up" else "down")
            }
            return true
        }
        return super.dispatchKeyEvent(event)
    }

    // Tapped a notification while the app was running.
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        val route = routeOf(intent) ?: return
        channel?.invokeMethod("open", route) ?: run { pendingRoute = route }
    }

    /**
     * Where [intent] asks the app to open: a download notification's route, or what TTS is reading
     * for the media notification ("/tts", see ttsLocation in Dart).
     */
    private fun routeOf(intent: Intent): String? =
        intent.getStringExtra(DownloadService.EXTRA_ROUTE)
            ?: if (intent.getBooleanExtra(FlutterMediaSessionService.EXTRA_OPENED_FROM_SESSION, false)) "/tts" else null

    // Android 13+: without this the service still runs, but its notification is hidden.
    private fun askForNotifications() {
        if (askedForNotifications || Build.VERSION.SDK_INT < 33) return
        askedForNotifications = true
        if (checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
            requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 1)
        }
    }

    // The screen goes, the engine stays: what needs the screen goes with it.
    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        for (name in listOf("yx_reader/system", "yx_reader/volume_keys", "yx_reader/keep_alive")) {
            MethodChannel(messenger, name).setMethodCallHandler(null)
        }
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onDestroy() {
        // Leaving the app (swiped away) ends the downloads, as it did when the engine ended with
        // the screen: they run in Dart, which now carries on, so they are cancelled.
        if (isFinishing) {
            channel?.invokeMethod("cancel", null)
            DownloadService.stop(applicationContext)
        }
        DownloadService.onCancel = null
        channel = null
        volumeChannel = null
        takeVolumeKeys = false
        super.onDestroy()
    }
}
