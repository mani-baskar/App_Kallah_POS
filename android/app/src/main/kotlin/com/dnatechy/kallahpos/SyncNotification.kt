package com.dnatechy.kallahpos

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import androidx.core.app.NotificationCompat

/** Only fixed sync operations are accepted, never remote data or credentials. */
class SyncNotification : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val mode = intent.action ?: return
        if (mode == Intent.ACTION_BOOT_COMPLETED || mode == Intent.ACTION_MY_PACKAGE_REPLACED) {
            // Credential storage is accessible after first unlock. No UI or new login.
            runCatching { PendingBillJobs.schedule(context.applicationContext) }
            return
        }
        if (mode !in listOf("pull", "push", "refresh")) return
        val queued = runCatching { PendingBillJobs.request(context, mode) }.getOrDefault(false)
        show(context, if (queued) "Queued · $mode" else "Open app to retry")
    }

    companion object {
        private const val CHANNEL = "kallah_sync_status"
        private const val ID = 93547
        fun clear(context: Context) {
            (context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager).cancel(ID)
        }
        fun show(context: Context, status: String) {
            runCatching {
                val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                if (Build.VERSION.SDK_INT >= 26) {
                    manager.createNotificationChannel(NotificationChannel(CHANNEL,
                        "Sync status", NotificationManager.IMPORTANCE_LOW))
                }
                if (!androidx.core.app.NotificationManagerCompat.from(context).areNotificationsEnabled()) return
                val flags = PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
                val notice = NotificationCompat.Builder(context, CHANNEL)
                    .setSmallIcon(R.drawable.ic_notification)
                    .setContentTitle("KALLAH · Sync")
                    .setContentText(status)
                    .setVisibility(NotificationCompat.VISIBILITY_PRIVATE)
                    .setOnlyAlertOnce(true).setOngoing(true).setSilent(true)
                    .setContentIntent(PendingIntent.getActivity(context, ID,
                        Intent(context, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP), flags))
                for (title in listOf("Pull", "Push", "Refresh")) {
                    val intent = Intent(context, SyncNotification::class.java).setAction(title.lowercase())
                    notice.addAction(0, title, PendingIntent.getBroadcast(context, ID, intent, flags))
                }
                manager.notify(ID, notice.build())
            }
        }
    }
}
