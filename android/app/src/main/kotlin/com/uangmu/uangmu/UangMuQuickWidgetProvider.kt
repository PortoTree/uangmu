package com.uangmu.uangmu

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews

class UangMuQuickWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        for (appWidgetId in appWidgetIds) {
            updateAppWidget(context, appWidgetManager, appWidgetId)
        }
    }

    companion object {
        private const val PREFS_NAME = "uangmu_widget_prefs"
        private const val KEY_PREVIEW = "last_chat_preview"

        fun savePreviewAndUpdateAll(context: Context, preview: String) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            prefs.edit().putString(KEY_PREVIEW, preview).apply()

            val manager = AppWidgetManager.getInstance(context)
            val component = ComponentName(context, UangMuQuickWidgetProvider::class.java)
            val ids = manager.getAppWidgetIds(component)
            for (id in ids) {
                updateAppWidget(context, manager, id)
            }
        }

        private fun updateAppWidget(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetId: Int,
        ) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val preview = prefs.getString(KEY_PREVIEW, null)
                ?.takeIf { it.isNotBlank() }
                ?: "Ketuk untuk langsung catat dengan suara"

            val views = RemoteViews(context.packageName, R.layout.widget_quick_chat)
            views.setTextViewText(R.id.widget_last_message, preview)

            val launchIntent = Intent(context, WidgetVoiceOverlayActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
                putExtra("widget_action", "voice")
            }
            val pendingIntent = PendingIntent.getActivity(
                context,
                7701,
                launchIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )

            views.setOnClickPendingIntent(R.id.widget_root, pendingIntent)
            views.setOnClickPendingIntent(R.id.widget_voice_button, pendingIntent)

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
