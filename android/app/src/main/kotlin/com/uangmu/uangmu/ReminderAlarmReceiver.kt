package com.uangmu.uangmu

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.net.Uri
import android.os.Build

class ReminderAlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val id = intent.getIntExtra("id", 1001)
        val title = intent.getStringExtra("title") ?: "Pengingat Tagihan"
        val body = intent.getStringExtra("body") ?: "Waktunya cek pengingat keuanganmu."
        val soundId = intent.getStringExtra("soundId") ?: "notif_0"

        showNotification(context, id, title, body, soundId)
    }

    companion object {
        fun showNotification(
            context: Context,
            id: Int,
            title: String,
            body: String,
            soundId: String,
        ) {
            val safeSound = if (soundId.matches(Regex("^notif_[0-4]$"))) soundId else "notif_0"
            val channelId = "uangmu_reminder_$safeSound"
            val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val resId = context.resources.getIdentifier(safeSound, "raw", context.packageName)
                val channel = NotificationChannel(
                    channelId,
                    "Pengingat Tagihan ($safeSound)",
                    NotificationManager.IMPORTANCE_HIGH,
                ).apply {
                    description = "Notifikasi jadwal pengingat harian, mingguan, dan bulanan +UangMu"
                    enableVibration(true)
                    if (resId != 0) {
                        val soundUri = Uri.parse("android.resource://${context.packageName}/$resId")
                        val attrs = AudioAttributes.Builder()
                            .setUsage(AudioAttributes.USAGE_NOTIFICATION)
                            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                            .build()
                        setSound(soundUri, attrs)
                    }
                }
                manager.createNotificationChannel(channel)
            }

            val launchIntent = context.packageManager.getLaunchIntentForPackage(context.packageName)?.apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val pendingIntent = if (launchIntent != null) {
                PendingIntent.getActivity(
                    context,
                    id,
                    launchIntent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
                )
            } else {
                null
            }

            val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                Notification.Builder(context, channelId)
            } else {
                @Suppress("DEPRECATION")
                Notification.Builder(context)
            }

            builder
                .setContentTitle(title)
                .setContentText(body)
                .setSmallIcon(R.mipmap.ic_launcher)
                .setAutoCancel(true)
            if (pendingIntent != null) {
                builder.setContentIntent(pendingIntent)
            }

            manager.notify(id, builder.build())
        }
    }
}
