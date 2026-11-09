package net.lunyx.yxreader

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.graphics.drawable.Icon
import android.os.Build
import android.os.IBinder

/**
 * Foreground service that keeps the app process alive while chapter downloads
 * run, with a progress notification and a Cancel action. The downloads
 * themselves run in Dart; this only keeps Android from killing the process.
 * Started from the app (in the foreground); updated by re-posting the
 * notification, so updates also work while the app is in the background.
 */
class DownloadService : Service() {
    companion object {
        private const val CHANNEL_ID = "downloads"
        private const val NOTIFICATION_ID = 1001
        private const val ACTION_CANCEL = "net.lunyx.yxreader.CANCEL_DOWNLOADS"

        /** Called when the notification's Cancel action is tapped. */
        var onCancel: (() -> Unit)? = null

        private var running = false
        private var title = ""
        private var text = ""
        private var done = 0
        private var total = 0

        fun show(context: Context, title: String, text: String, done: Int, total: Int) {
            this.title = title
            this.text = text
            this.done = done
            this.total = total
            if (running) {
                manager(context).notify(NOTIFICATION_ID, build(context))
                return
            }
            val intent = Intent(context, DownloadService::class.java)
            try {
                if (Build.VERSION.SDK_INT >= 26) context.startForegroundService(intent) else context.startService(intent)
            } catch (e: Exception) {
                // Not allowed from the background (Android 12+): downloads continue without it.
            }
        }

        fun stop(context: Context) {
            if (!running) return
            context.stopService(Intent(context, DownloadService::class.java))
        }

        private fun manager(context: Context) =
            context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

        private fun build(context: Context): Notification {
            if (Build.VERSION.SDK_INT >= 26) {
                manager(context).createNotificationChannel(
                    NotificationChannel(CHANNEL_ID, "Downloads", NotificationManager.IMPORTANCE_LOW)
                )
            }
            val immutable = if (Build.VERSION.SDK_INT >= 23) PendingIntent.FLAG_IMMUTABLE else 0
            val open = PendingIntent.getActivity(
                context, 0,
                Intent(context, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP),
                immutable or PendingIntent.FLAG_UPDATE_CURRENT,
            )
            val cancel = PendingIntent.getService(
                context, 1,
                Intent(context, DownloadService::class.java).setAction(ACTION_CANCEL),
                immutable or PendingIntent.FLAG_UPDATE_CURRENT,
            )
            @Suppress("DEPRECATION")
            val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(context, CHANNEL_ID) else Notification.Builder(context)
            return builder
                .setSmallIcon(android.R.drawable.stat_sys_download)
                .setContentTitle(title)
                .setContentText(text)
                .setProgress(total, done, total == 0)
                .setOngoing(true)
                .setOnlyAlertOnce(true)
                .setContentIntent(open)
                .addAction(Notification.Action.Builder(null as Icon?, "Cancel", cancel).build())
                .build()
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_CANCEL) {
            onCancel?.invoke()
            return START_NOT_STICKY
        }
        val notification = build(this)
        if (Build.VERSION.SDK_INT >= 29) {
            startForeground(NOTIFICATION_ID, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC)
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }
        running = true
        // The process dies with the app's task (stopWithTask), so a restart would have nothing to do.
        return START_NOT_STICKY
    }

    // Android 15+: data-sync services get about 6 hours a day.
    override fun onTimeout(startId: Int, fgsType: Int) {
        stopSelf()
    }

    override fun onDestroy() {
        running = false
        @Suppress("DEPRECATION")
        if (Build.VERSION.SDK_INT >= 24) stopForeground(STOP_FOREGROUND_REMOVE) else stopForeground(true)
        super.onDestroy()
    }
}
