package com.uangmu.uangmu

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.graphics.BitmapFactory
import android.media.AudioAttributes
import android.net.Uri
import android.os.Build

class ReminderAlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val id = intent.getIntExtra("id", 1001)
        val title = intent.getStringExtra("title") ?: "Pengingat Keuangan"
        val body = intent.getStringExtra("body") ?: "Waktunya cek pengingat keuanganmu."
        val soundId = intent.getStringExtra("soundId") ?: "notif_0"

        showNotification(context, id, title, body, soundId)
    }

    companion object {
        private val validSounds = listOf("notif_0", "notif_1", "notif_2", "notif_3", "notif_4")

        private fun sanitizeSound(soundId: String?): String {
            return if (soundId != null && validSounds.contains(soundId)) soundId else "notif_0"
        }

        private fun channelIdFor(soundId: String): String = "uangmu_reminder_v2_$soundId"

        fun ensureAllChannels(context: Context) {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
            val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            for (sound in validSounds) {
                ensureChannel(context, manager, sound)
            }
        }

        private fun ensureChannel(
            context: Context,
            manager: NotificationManager,
            safeSound: String,
        ): String {
            val channelId = channelIdFor(safeSound)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val resId = context.resources.getIdentifier(safeSound, "raw", context.packageName)
                val channel = NotificationChannel(
                    channelId,
                    "Pengingat Keuangan ($safeSound)",
                    NotificationManager.IMPORTANCE_HIGH,
                ).apply {
                    description = "Notifikasi pengingat jadwal, batas belanja, boros & target tabungan Temansly"
                    enableVibration(true)
                    setShowBadge(true)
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
            return channelId
        }

        fun showNotification(
            context: Context,
            id: Int,
            title: String,
            body: String,
            soundId: String,
        ) {
            val safeSound = sanitizeSound(soundId)
            val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            val channelId = ensureChannel(context, manager, safeSound)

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

            val largeLogo = BitmapFactory.decodeResource(context.resources, R.mipmap.ic_launcher)

            val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                Notification.Builder(context, channelId)
            } else {
                @Suppress("DEPRECATION")
                Notification.Builder(context)
            }

            builder
                .setContentTitle(title)
                .setContentText(body)
                .setSmallIcon(R.drawable.ic_stat_uangmu)
                .setColor(0xFF0991FC.toInt())
                .setAutoCancel(true)

            if (largeLogo != null) {
                builder.setLargeIcon(largeLogo)
            }
            if (pendingIntent != null) {
                builder.setContentIntent(pendingIntent)
            }

            manager.notify(id, builder.build())
        }
    }
}
