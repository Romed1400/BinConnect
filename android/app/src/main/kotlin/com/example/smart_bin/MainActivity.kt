package com.example.smart_bin

import android.app.NotificationChannel
import android.app.NotificationManager
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
  override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
    super.configureFlutterEngine(flutterEngine)
    MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "binconnect/notifications")
      .setMethodCallHandler { call, result ->
        if (call.method == "show") {
          showNotification(
            call.argument<String>("title") ?: "BinConnect",
            call.argument<String>("body") ?: ""
          )
          result.success(null)
        } else {
          result.notImplemented()
        }
      }
  }

  private fun showNotification(title: String, body: String) {
    val channelId = "binconnect_alerts"
    val manager = getSystemService(NotificationManager::class.java)
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
      manager.createNotificationChannel(
        NotificationChannel(channelId, "Alertes BinConnect", NotificationManager.IMPORTANCE_HIGH)
      )
    }
    val notification = NotificationCompat.Builder(this, channelId)
      .setSmallIcon(android.R.mipmap.sym_def_app_icon)
      .setContentTitle(title)
      .setContentText(body)
      .setPriority(NotificationCompat.PRIORITY_HIGH)
      .setAutoCancel(true)
      .build()
    NotificationManagerCompat.from(this).notify(System.currentTimeMillis().toInt(), notification)
  }
}
