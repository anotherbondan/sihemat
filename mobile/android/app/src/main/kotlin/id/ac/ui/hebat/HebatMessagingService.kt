package id.ac.ui.hebat

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import com.google.firebase.messaging.FirebaseMessagingService
import com.google.firebase.messaging.RemoteMessage

/** Generic data-only messages; detail is fetched later under the current login. */
class HebatMessagingService : FirebaseMessagingService() {
    override fun onNewToken(token: String) {
        // Never log/store tokens in ordinary preferences. Dart re-reads the SDK token.
        Handler(Looper.getMainLooper()).post {
            MainActivity.pushChannel?.invokeMethod("tokenChanged", null)
        }
    }

    override fun onMessageReceived(message: RemoteMessage) {
        if (!BuildConfig.PUSH_ENABLED ||
            !getSharedPreferences("hebat-push", MODE_PRIVATE).getBoolean("active", false)) return
        val event = message.data["event_id"] ?: return
        if (!event.matches(Regex("[0-9a-fA-F-]{36}"))) return
        val manager = getSystemService(NOTIFICATION_SERVICE) as NotificationManager
        if (!manager.areNotificationsEnabled() || (Build.VERSION.SDK_INT >= 33 &&
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED)) return
        val channelId = "hebat-warnings"
        if (Build.VERSION.SDK_INT >= 26) {
            manager.createNotificationChannel(NotificationChannel(channelId, "Peringatan arus kas", NotificationManager.IMPORTANCE_DEFAULT))
        }
        val intent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP
            putExtra("hebat_warning", event)
        }
        val pending = PendingIntent.getActivity(this, event.hashCode(), intent, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(this, channelId) else Notification.Builder(this)
        val notification = builder.setSmallIcon(android.R.drawable.ic_dialog_info)
            .setContentTitle(getString(R.string.app_name))
            .setContentText("Ada peringatan arus kas. Buka aplikasi untuk meninjau.")
            .setContentIntent(pending).setAutoCancel(true).setVisibility(Notification.VISIBILITY_PRIVATE).build()
        // Stable event tag replaces duplicate delivery rather than adding another item.
        manager.notify(event, 0, notification)
    }
}
