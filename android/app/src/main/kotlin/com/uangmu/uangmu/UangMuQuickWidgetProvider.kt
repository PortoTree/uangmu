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

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action == ACTION_TOGGLE_BALANCE) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val currentHidden = prefs.getBoolean(KEY_BALANCE_HIDDEN, false)
            prefs.edit().putBoolean(KEY_BALANCE_HIDDEN, !currentHidden).apply()

            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(
                ComponentName(context, UangMuQuickWidgetProvider::class.java)
            )
            for (id in ids) {
                updateAppWidget(context, manager, id)
            }
        }
    }

    companion object {
        private const val PREFS_NAME = "uangmu_widget_prefs"
        private const val KEY_PREVIEW = "last_chat_preview"
        private const val KEY_BALANCE = "primary_wallet_balance"
        private const val KEY_BALANCE_HIDDEN = "balance_hidden"
        private const val ACTION_TOGGLE_BALANCE = "com.uangmu.uangmu.ACTION_TOGGLE_WIDGET_BALANCE"

        fun savePreviewAndUpdateAll(context: Context, preview: String) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            prefs.edit().putString(KEY_PREVIEW, preview).apply()
            updateAll(context)
        }

        fun saveBalanceAndUpdateAll(context: Context, balanceText: String) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            prefs.edit().putString(KEY_BALANCE, balanceText).apply()
            updateAll(context)
        }

        fun isBalanceHidden(context: Context): Boolean {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            return prefs.getBoolean(KEY_BALANCE_HIDDEN, false)
        }

        fun setBalanceHiddenAndUpdateAll(context: Context, hidden: Boolean) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            prefs.edit().putBoolean(KEY_BALANCE_HIDDEN, hidden).apply()
            updateAll(context)
        }

        private fun updateAll(context: Context) {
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
            val balanceText = prefs.getString(KEY_BALANCE, null)
                ?.takeIf { it.isNotBlank() }
                ?: "Rp. 0"
            val isHidden = prefs.getBoolean(KEY_BALANCE_HIDDEN, false)

            val views = RemoteViews(context.packageName, R.layout.widget_quick_chat)
            views.setTextViewText(
                R.id.widget_balance_text,
                if (isHidden) "Rp. ••••••••" else balanceText
            )
            views.setImageViewResource(
                R.id.widget_eye_button,
                if (isHidden) R.drawable.ic_widget_eye_off else R.drawable.ic_widget_eye_on
            )

            val toggleIntent = Intent(context, UangMuQuickWidgetProvider::class.java).apply {
                action = ACTION_TOGGLE_BALANCE
            }
            val togglePendingIntent = PendingIntent.getBroadcast(
                context,
                appWidgetId + 1000,
                toggleIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.widget_eye_button, togglePendingIntent)

            val launchIntent = Intent(context, WidgetVoiceOverlayActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
                putExtra("widget_action", "voice")
            }
            val pendingIntent = PendingIntent.getActivity(
                context,
                appWidgetId,
                launchIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.widget_voice_button, pendingIntent)

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
