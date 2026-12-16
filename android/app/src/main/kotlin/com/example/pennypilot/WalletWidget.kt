package com.example.pennypilot

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.view.View
import android.widget.RemoteViews
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

class TodayWidget : WalletWidget("today")
class BudgetWidget : WalletWidget("budget")
class MonthWidget : WalletWidget("month")

abstract class WalletWidget(private val key: String) : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        val prefs = context.getSharedPreferences("widget_summary", Context.MODE_PRIVATE)
        val day = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())
        val valid = prefs.getString("date", "") == day
        fun field(suffix: String) = if (valid) prefs.getString(key + suffix, null) else null
        val views = RemoteViews(context.packageName, R.layout.pilot_widget)
        views.setTextViewText(R.id.caption, field("Label") ?: "PennyPilot")
        views.setTextViewText(R.id.amount, field("Value") ?: "••••")
        val detail = field("Detail")
        views.setTextViewText(R.id.detail, detail)
        views.setViewVisibility(R.id.detail, if (detail == null) View.GONE else View.VISIBLE)
        val percent = field("Progress")?.toIntOrNull()
        views.setViewVisibility(R.id.meter, if (percent == null) View.GONE else View.VISIBLE)
        views.setProgressBar(R.id.meter, 100, percent ?: 0, false)
        val open = Intent(context, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP)
        views.setOnClickPendingIntent(R.id.card, PendingIntent.getActivity(context, 0, open, PendingIntent.FLAG_IMMUTABLE))
        manager.updateAppWidget(ids, views)
    }

    companion object {
        fun publish(context: Context, snapshot: Map<String, String>) {
            val manager = AppWidgetManager.getInstance(context)
            val widgets = listOf(TodayWidget(), BudgetWidget(), MonthWidget()).associateWith {
                manager.getAppWidgetIds(ComponentName(context, it.javaClass))
            }
            val editor = context.getSharedPreferences("widget_summary", Context.MODE_PRIVATE).edit().clear()
            if (widgets.values.any { it.isNotEmpty() }) snapshot.forEach { (k, v) -> editor.putString(k, v) }
            editor.apply()
            widgets.forEach { (widget, ids) -> if (ids.isNotEmpty()) widget.onUpdate(context, manager, ids) }
        }
    }
}
