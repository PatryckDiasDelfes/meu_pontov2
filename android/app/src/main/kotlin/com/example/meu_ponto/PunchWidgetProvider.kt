package com.patryckdias.meuponto

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.view.View
import android.widget.RemoteViews

class PunchWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, appWidgetIds: IntArray) {
        val prefs = context.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE)
        val current = prefs.getLong("validUntil", 0L) > System.currentTimeMillis()
        val label = (if (current) prefs.getString("label", null) else null)
            ?: context.getString(R.string.punch_widget_open)
        val lastPunch = if (current) prefs.getString("lastPunch", null) else null
        val lastPunchLabel = lastPunch?.let { context.getString(R.string.punch_widget_last, it) }
        val intent = Intent(context, MainActivity::class.java)
            .setAction(OPEN_PUNCH)
            .addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        val open = PendingIntent.getActivity(context, 0, intent, PendingIntent.FLAG_IMMUTABLE)
        val views = RemoteViews(context.packageName, R.layout.punch_widget).apply {
            setTextViewText(R.id.punch_widget_action, label)
            setViewVisibility(R.id.punch_widget_last, if (lastPunchLabel == null) View.GONE else View.VISIBLE)
            setTextViewText(R.id.punch_widget_last, lastPunchLabel.orEmpty())
            setContentDescription(
                R.id.punch_widget_root,
                listOfNotNull(context.getString(R.string.punch_widget_title), label, lastPunchLabel)
                    .joinToString(". "),
            )
            setOnClickPendingIntent(R.id.punch_widget_root, open)
        }
        manager.updateAppWidget(appWidgetIds, views)
    }

    companion object {
        const val OPEN_PUNCH = "com.patryckdias.meuponto.OPEN_WIDGET_PUNCH"
        const val PUNCH_ROUTE = "/widget-punch"
        private const val PREFERENCES = "punch_widget"

        fun publish(context: Context, label: String?, lastPunch: String?, validUntil: Long) {
            val prefs = context.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE)
            if (prefs.getString("label", null) == label &&
                prefs.getString("lastPunch", null) == lastPunch &&
                prefs.getLong("validUntil", 0L) == validUntil
            ) return

            prefs.edit()
                .putString("label", label)
                .putString("lastPunch", lastPunch)
                .putLong("validUntil", validUntil)
                .apply()

            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, PunchWidgetProvider::class.java))
            if (ids.isNotEmpty()) PunchWidgetProvider().onUpdate(context, manager, ids)
        }
    }
}
