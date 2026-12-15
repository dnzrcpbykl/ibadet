package com.riadmobile.ibadet

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
import org.json.JSONArray
import org.json.JSONObject

class PrayerWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, appWidgetIds: IntArray) {
        render(context)
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action == REFRESH) render(context)
    }

    override fun onDisabled(context: Context) {
        context.getSystemService(AlarmManager::class.java).cancel(refreshIntent(context))
    }

    companion object {
        private const val REFRESH = "com.riadmobile.ibadet.WIDGET_REFRESH"
        private fun preferences(context: Context) =
            context.getSharedPreferences("prayer_widget", Context.MODE_PRIVATE)

        fun update(context: Context, payload: Map<*, *>) {
            preferences(context).edit().putString("data", JSONObject(payload).toString()).apply()
            render(context)
        }

        private fun refreshIntent(context: Context) = PendingIntent.getBroadcast(
            context, 11, Intent(context, PrayerWidget::class.java).setAction(REFRESH),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )

        private fun render(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val component = ComponentName(context, PrayerWidget::class.java)
            if (manager.getAppWidgetIds(component).isEmpty()) return
            val payload = JSONObject(preferences(context).getString("data", "{}") ?: "{}")
            val times = payload.optJSONArray("times") ?: JSONArray()
            val now = System.currentTimeMillis()
            val upcoming = (0 until times.length()).asSequence()
                .map { times.getJSONObject(it) }
                .firstOrNull { it.optLong("at") * 1000 > now }
            val open = PendingIntent.getActivity(
                context, 10, Intent(context, MainActivity::class.java),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
            )
            val views = RemoteViews(context.packageName, R.layout.prayer_widget)
            views.setTextViewText(R.id.widget_place, payload.optString("place", "İbadet"))
            val label = upcoming?.let { "${it.getString("name")} · ${it.getString("time")}" }
            views.setTextViewText(R.id.widget_next, label ?: "Vakitleri yüklemek için aç")
            views.setOnClickPendingIntent(R.id.widget_root, open)
            manager.updateAppWidget(component, views)
            val alarm = context.getSystemService(AlarmManager::class.java)
            val refresh = refreshIntent(context)
            if (upcoming == null) {
                alarm.cancel(refresh)
            } else {
                alarm.setAndAllowWhileIdle(AlarmManager.RTC, upcoming.optLong("at") * 1000 + 1000, refresh)
            }
        }
    }
}
