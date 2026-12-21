package com.kom.kom

import android.Manifest
import android.content.pm.PackageManager
import android.os.Build
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL = "com.kom.kom/notifications"
        private const val REQ_POST_NOTIF = 4201
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        KomNotificationReceiver.ensureChannel(this)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "requestPermission" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                            val granted = ContextCompat.checkSelfPermission(
                                this,
                                Manifest.permission.POST_NOTIFICATIONS
                            ) == PackageManager.PERMISSION_GRANTED
                            if (!granted) {
                                ActivityCompat.requestPermissions(
                                    this,
                                    arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                                    REQ_POST_NOTIF
                                )
                            }
                        }
                        result.success(true)
                    }
                    "schedule" -> {
                        val id = call.argument<Int>("id") ?: 1001
                        val title = call.argument<String>("title") ?: "ملوك المال"
                        val body = call.argument<String>("body") ?: ""
                        val delaySeconds = (call.argument<Number>("delaySeconds")?.toLong() ?: 5L).coerceAtLeast(1L)
                        scheduleLocalNotification(id, title, body, delaySeconds)
                        result.success(true)
                    }
                    "showNow" -> {
                        val id = call.argument<Int>("id") ?: 1002
                        val title = call.argument<String>("title") ?: "ملوك المال"
                        val body = call.argument<String>("body") ?: ""
                        KomNotificationReceiver.showNotification(this, id, title, body)
                        result.success(true)
                    }
                    "cancel" -> {
                        val id = call.argument<Int>("id") ?: 1001
                        cancelLocalNotification(id)
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun scheduleLocalNotification(id: Int, title: String, body: String, delaySeconds: Long) {
        val triggerAt = System.currentTimeMillis() + (delaySeconds * 1000L)
        KomNotificationReceiver.scheduleExactOrFallback(
            context = this,
            id = id,
            title = title,
            body = body,
            triggerAtMillis = triggerAt,
            persist = true
        )
    }

    private fun cancelLocalNotification(id: Int) {
        KomNotificationReceiver.cancelAlarm(this, id)
    }
}
