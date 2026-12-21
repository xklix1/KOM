package com.kom.kom

import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.media.RingtoneManager
import android.os.Build
import androidx.core.app.NotificationCompat
import org.json.JSONObject

class KomNotificationReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val id = intent.getIntExtra("id", 1001)
        val title = intent.getStringExtra("title") ?: "ملوك المال"
        val body = intent.getStringExtra("body") ?: ""
        removePersistedAlarm(context, id)
        showNotification(context, id, title, body)
    }

    companion object {
        const val CHANNEL_ID = "kom_game_alerts"
        private const val PREFS_NAME = "kom_scheduled_notifications"

        fun ensureChannel(context: Context) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                if (manager.getNotificationChannel(CHANNEL_ID) == null) {
                    val channel = NotificationChannel(
                        CHANNEL_ID,
                        "تنبيهات ملوك المال",
                        NotificationManager.IMPORTANCE_HIGH
                    ).apply {
                        description = "إشعارات انتهاء الجمع والبناء والأبحاث والهجمات"
                        enableVibration(true)
                    }
                    manager.createNotificationChannel(channel)
                }
            }
        }

        fun showNotification(context: Context, id: Int, title: String, body: String) {
            ensureChannel(context)
            val launchIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val contentIntent = PendingIntent.getActivity(
                context,
                id,
                launchIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            val soundUri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
            val notification = NotificationCompat.Builder(context, CHANNEL_ID)
                .setSmallIcon(R.mipmap.ic_launcher)
                .setContentTitle(title)
                .setContentText(body)
                .setStyle(NotificationCompat.BigTextStyle().bigText(body))
                .setPriority(NotificationCompat.PRIORITY_HIGH)
                .setAutoCancel(true)
                .setSound(soundUri)
                .setContentIntent(contentIntent)
                .build()

            val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            manager.notify(id, notification)
        }

        fun scheduleExactOrFallback(
            context: Context,
            id: Int,
            title: String,
            body: String,
            triggerAtMillis: Long,
            persist: Boolean = true
        ) {
            ensureChannel(context)
            val intent = Intent(context, KomNotificationReceiver::class.java).apply {
                putExtra("id", id)
                putExtra("title", title)
                putExtra("body", body)
            }
            val pendingIntent = PendingIntent.getBroadcast(
                context,
                id,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val canExact = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                alarmManager.canScheduleExactAlarms()
            } else {
                true
            }
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && canExact) {
                    alarmManager.setExactAndAllowWhileIdle(
                        AlarmManager.RTC_WAKEUP,
                        triggerAtMillis,
                        pendingIntent
                    )
                } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    alarmManager.setAndAllowWhileIdle(
                        AlarmManager.RTC_WAKEUP,
                        triggerAtMillis,
                        pendingIntent
                    )
                } else {
                    alarmManager.setExact(
                        AlarmManager.RTC_WAKEUP,
                        triggerAtMillis,
                        pendingIntent
                    )
                }
            } catch (_: SecurityException) {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    alarmManager.setAndAllowWhileIdle(
                        AlarmManager.RTC_WAKEUP,
                        triggerAtMillis,
                        pendingIntent
                    )
                } else {
                    alarmManager.set(AlarmManager.RTC_WAKEUP, triggerAtMillis, pendingIntent)
                }
            }

            if (persist) {
                val payload = JSONObject().apply {
                    put("triggerAt", triggerAtMillis)
                    put("title", title)
                    put("body", body)
                }
                context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                    .edit()
                    .putString(id.toString(), payload.toString())
                    .apply()
            }
        }

        fun cancelAlarm(context: Context, id: Int) {
            val intent = Intent(context, KomNotificationReceiver::class.java)
            val pendingIntent = PendingIntent.getBroadcast(
                context,
                id,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            alarmManager.cancel(pendingIntent)
            removePersistedAlarm(context, id)
        }

        fun removePersistedAlarm(context: Context, id: Int) {
            context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .edit()
                .remove(id.toString())
                .apply()
        }

        fun reschedulePersistedAlarms(context: Context) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val now = System.currentTimeMillis()
            val editor = prefs.edit()
            for ((key, value) in prefs.all) {
                val id = key.toIntOrNull() ?: continue
                val raw = value as? String ?: continue
                try {
                    val obj = JSONObject(raw)
                    val triggerAt = obj.optLong("triggerAt", 0L)
                    val title = obj.optString("title", "ملوك المال")
                    val body = obj.optString("body", "")
                    if (triggerAt > now + 2000L) {
                        scheduleExactOrFallback(
                            context = context,
                            id = id,
                            title = title,
                            body = body,
                            triggerAtMillis = triggerAt,
                            persist = false
                        )
                    } else {
                        editor.remove(key)
                    }
                } catch (_: Exception) {
                    editor.remove(key)
                }
            }
            editor.apply()
        }
    }
}
