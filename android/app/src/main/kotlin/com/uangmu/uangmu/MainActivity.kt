package com.uangmu.uangmu

import android.Manifest
import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.app.Activity
import android.app.KeyguardManager
import android.app.ActivityManager
import android.graphics.BitmapFactory
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val channelName = "com.uangmu.uangmu/notifications"
    private val widgetChannelName = "com.uangmu.uangmu/widget"
    private val securityChannelName = "com.uangmu.uangmu/security"
    private val requestDeviceAuth = 7001
    private var pendingAuthResult: MethodChannel.Result? = null
    private var widgetChannel: MethodChannel? = null
    private var pendingWidgetAction: String? = null

    override fun onCreate(savedInstanceState: android.os.Bundle?) {
        super.onCreate(savedInstanceState)
        pendingWidgetAction = intent?.getStringExtra("widget_action")
        updateTaskDescription()
    }

    override fun onResume() {
        super.onResume()
        updateTaskDescription()
    }

    private fun updateTaskDescription() {
        val launcherIcon = BitmapFactory.decodeResource(resources, R.mipmap.ic_launcher)
        setTaskDescription(
            ActivityManager.TaskDescription(
                "Temansly",
                launcherIcon,
                android.graphics.Color.rgb(56, 189, 248)
            )
        )
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val action = intent.getStringExtra("widget_action")
        if (action != null) {
            pendingWidgetAction = action
            widgetChannel?.invokeMethod("onWidgetAction", action)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        ReminderAlarmReceiver.ensureAllChannels(this)

        widgetChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, widgetChannelName).apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "getInitialWidgetAction" -> {
                        val action = pendingWidgetAction
                        pendingWidgetAction = null
                        result.success(action)
                    }
                    "updateWidgetPreview" -> {
                        val preview = call.argument<String>("preview") ?: ""
                        UangMuQuickWidgetProvider.savePreviewAndUpdateAll(this@MainActivity, preview)
                        result.success(true)
                    }
                    "updateWidgetBalance" -> {
                        val balance = call.argument<String>("balance") ?: "Rp. 0"
                        UangMuQuickWidgetProvider.saveBalanceAndUpdateAll(this@MainActivity, balance)
                        result.success(true)
                    }
                    "getWidgetBalanceHidden" -> {
                        result.success(UangMuQuickWidgetProvider.isBalanceHidden(this@MainActivity))
                    }
                    "setWidgetBalanceHidden" -> {
                        val hidden = call.argument<Boolean>("hidden") ?: false
                        UangMuQuickWidgetProvider.setBalanceHiddenAndUpdateAll(this@MainActivity, hidden)
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "ensureChannels" -> {
                        ReminderAlarmReceiver.ensureAllChannels(this)
                        result.success(true)
                    }

                    "requestPermission" -> {
                        ReminderAlarmReceiver.ensureAllChannels(this)
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                            val granted = checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
                                PackageManager.PERMISSION_GRANTED
                            if (!granted) {
                                requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 1001)
                            }
                            result.success(granted)
                        } else {
                            result.success(true)
                        }
                    }

                    "scheduleReminder" -> {
                        val id = call.argument<Int>("id") ?: 1001
                        val title = call.argument<String>("title") ?: "Pengingat Tagihan"
                        val body = call.argument<String>("body") ?: ""
                        val soundId = call.argument<String>("soundId") ?: "notif_0"
                        val triggerAtMillis = (call.argument<Number>("triggerAtMillis"))?.toLong()
                            ?: System.currentTimeMillis()

                        scheduleAlarm(id, title, body, soundId, triggerAtMillis)
                        result.success(true)
                    }

                    "cancelReminder" -> {
                        val id = call.argument<Int>("id") ?: 1001
                        cancelAlarm(id)
                        result.success(true)
                    }

                    "showImmediateNotification" -> {
                        val id = call.argument<Int>("id") ?: 1001
                        val title = call.argument<String>("title") ?: "Pengingat Tagihan"
                        val body = call.argument<String>("body") ?: ""
                        val soundId = call.argument<String>("soundId") ?: "notif_0"
                        ReminderAlarmReceiver.showNotification(this, id, title, body, soundId)
                        result.success(true)
                    }

                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, securityChannelName)
            .setMethodCallHandler { call, result ->
                if (call.method == "authenticateDevice") {
                    val keyguard = getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager
                    @Suppress("DEPRECATION")
                    val intent = keyguard.createConfirmDeviceCredentialIntent(
                        "Verifikasi Temansly",
                        "Gunakan sidik jari atau kunci layar HP untuk mereset PIN"
                    )
                    if (intent != null) {
                        pendingAuthResult = result
                        @Suppress("DEPRECATION")
                        startActivityForResult(intent, requestDeviceAuth)
                    } else {
                        result.success(false)
                    }
                } else {
                    result.notImplemented()
                }
            }
    }

    @Suppress("DEPRECATION")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == requestDeviceAuth) {
            pendingAuthResult?.success(resultCode == Activity.RESULT_OK)
            pendingAuthResult = null
        }
    }

    private fun scheduleAlarm(
        id: Int,
        title: String,
        body: String,
        soundId: String,
        triggerAtMillis: Long,
    ) {
        val alarmManager = getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val intent = Intent(this, ReminderAlarmReceiver::class.java).apply {
            putExtra("id", id)
            putExtra("title", title)
            putExtra("body", body)
            putExtra("soundId", soundId)
        }
        val pendingIntent = PendingIntent.getBroadcast(
            this,
            id,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val safeTrigger = maxOf(triggerAtMillis, System.currentTimeMillis() + 1000L)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            if (alarmManager.canScheduleExactAlarms()) {
                alarmManager.setExactAndAllowWhileIdle(
                    AlarmManager.RTC_WAKEUP,
                    safeTrigger,
                    pendingIntent,
                )
            } else {
                alarmManager.setAndAllowWhileIdle(
                    AlarmManager.RTC_WAKEUP,
                    safeTrigger,
                    pendingIntent,
                )
            }
        } else {
            alarmManager.setExactAndAllowWhileIdle(
                AlarmManager.RTC_WAKEUP,
                safeTrigger,
                pendingIntent,
            )
        }
    }

    private fun cancelAlarm(id: Int) {
        val alarmManager = getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val intent = Intent(this, ReminderAlarmReceiver::class.java)
        val pendingIntent = PendingIntent.getBroadcast(
            this,
            id,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        alarmManager.cancel(pendingIntent)
    }
}
