package com.uangmu.uangmu

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.media.RingtoneManager
import android.os.Build
import androidx.core.app.NotificationCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.android.FlutterActivityLaunchConfigs
import io.flutter.embedding.android.TransparencyMode
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class WidgetVoiceOverlayActivity : FlutterActivity() {
    override fun getInitialRoute(): String = "/widget-voice"

    override fun getTransparencyMode(): TransparencyMode = TransparencyMode.transparent

    override fun getBackgroundMode(): FlutterActivityLaunchConfigs.BackgroundMode =
        FlutterActivityLaunchConfigs.BackgroundMode.transparent

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.uangmu.uangmu/widget"
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "getInitialWidgetAction" -> {
                    result.success("voice")
                }
                "updateWidgetPreview" -> {
                    val preview = call.argument<String>("preview") ?: ""
                    UangMuQuickWidgetProvider.savePreviewAndUpdateAll(this, preview)
                    result.success(null)
                }
                "updateWidgetBalance" -> {
                    val balance = call.argument<String>("balance") ?: "Rp. 0"
                    UangMuQuickWidgetProvider.saveBalanceAndUpdateAll(this, balance)
                    result.success(null)
                }
                "moveToBack" -> {
                    moveTaskToBack(true)
                    result.success(null)
                }
                "showProcessingNotification" -> {
                    showVoiceProcessingNotification()
                    result.success(null)
                }
                "showResultNotification" -> {
                    val title = call.argument<String>("title") ?: "Temansly Voice AI"
                    val body = call.argument<String>("body") ?: "Perintah suara selesai diproses."
                    showVoiceResultNotification(title, body)
                    result.success(null)
                }
                "closeOverlay" -> {
                    finish()
                    @Suppress("DEPRECATION")
                    overridePendingTransition(0, 0)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun showVoiceProcessingNotification() {
        val channelId = "uangmu_voice_processing"
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                channelId,
                "Pemrosesan Suara",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Status pemrosesan perintah suara di latar belakang"
            }
            manager.createNotificationChannel(channel)
        }

        val reopenIntent = Intent(this, WidgetVoiceOverlayActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
        }
        val pendingIntent = PendingIntent.getActivity(
            this,
            9001,
            reopenIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val notification = NotificationCompat.Builder(this, channelId)
            .setSmallIcon(R.drawable.ic_stat_uangmu)
            .setContentTitle("Temansly Voice AI")
            .setContentText("Sedang memproses perintah suara...")
            .setProgress(0, 0, true)
            .setOngoing(true)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setContentIntent(pendingIntent)
            .build()

        manager.notify(9001, notification)
    }

    private fun showVoiceResultNotification(title: String, body: String) {
        val channelId = "uangmu_voice_result"
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                channelId,
                "Hasil Asisten Suara",
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = "Notifikasi hasil pemrosesan suara dari widget"
                enableVibration(true)
                setSound(
                    RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION),
                    null
                )
            }
            manager.createNotificationChannel(channel)
        }

        val reopenIntent = Intent(this, WidgetVoiceOverlayActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
        }
        val pendingIntent = PendingIntent.getActivity(
            this,
            9001,
            reopenIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val notification = NotificationCompat.Builder(this, channelId)
            .setSmallIcon(R.drawable.ic_stat_uangmu)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(NotificationCompat.BigTextStyle().bigText(body))
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setDefaults(NotificationCompat.DEFAULT_ALL)
            .setAutoCancel(true)
            .setContentIntent(pendingIntent)
            .build()

        manager.notify(9001, notification)
    }
}
