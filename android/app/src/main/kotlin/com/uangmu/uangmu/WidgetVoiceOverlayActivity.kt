package com.uangmu.uangmu

import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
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
}
