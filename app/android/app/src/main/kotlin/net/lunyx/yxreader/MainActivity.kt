package net.lunyx.yxreader

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.view.KeyEvent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var askedForNotifications = false
    private var channel: MethodChannel? = null

    /** The volume buttons turn pages while the reader asks for them (see VolumeKeys in Dart). */
    private var volumeChannel: MethodChannel? = null
    private var takeVolumeKeys = false

    /** Route from a tapped notification that Dart hasn't taken yet (cold start). */
    private var pendingRoute: String? = null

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
        pendingRoute = intent?.getStringExtra(DownloadService.EXTRA_ROUTE)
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
        val route = intent.getStringExtra(DownloadService.EXTRA_ROUTE) ?: return
        channel?.invokeMethod("open", route) ?: run { pendingRoute = route }
    }

    // Android 13+: without this the service still runs, but its notification is hidden.
    private fun askForNotifications() {
        if (askedForNotifications || Build.VERSION.SDK_INT < 33) return
        askedForNotifications = true
        if (checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
            requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 1)
        }
    }

    override fun onDestroy() {
        DownloadService.onCancel = null
        channel = null
        volumeChannel = null
        takeVolumeKeys = false
        // Leaving the app ends the Flutter engine and with it the downloads (they run
        // in Dart), so don't leave a frozen notification behind.
        if (isFinishing) DownloadService.stop(applicationContext)
        super.onDestroy()
    }
}
