package com.example.pennypilot

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.SharedPreferences
import androidx.security.crypto.EncryptedSharedPreferences
import androidx.security.crypto.MasterKey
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
        val prefs = storage(context)
        val day = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())
        val valid = prefs?.getString("date", "") == day
        fun field(suffix: String) = if (valid) prefs?.getString(key + suffix, null) else null
        val views = RemoteViews(context.packageName, R.layout.pilot_widget)
        views.setTextViewText(R.id.caption, field("Label") ?: "PennyPilot")
        views.setTextViewText(R.id.amount, field("Value") ?: context.getString(R.string.widget_open))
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

    override fun onDisabled(context: Context) {
        storage(context)?.edit()?.apply {
            for (suffix in listOf("Label", "Value", "Progress", "Detail")) remove(key + suffix)
        }?.apply()
    }

    companion object {
        private var cached: SharedPreferences? = null

        private fun storage(context: Context): SharedPreferences? {
            if (cached == null) cached = runCatching {
                val app = context.applicationContext
                val key = MasterKey.Builder(app, "pilot_widgets")
                    .setKeyScheme(MasterKey.KeyScheme.AES256_GCM).build()
                EncryptedSharedPreferences.create(app, "widget_summary", key,
                    EncryptedSharedPreferences.PrefKeyEncryptionScheme.AES256_SIV,
                    EncryptedSharedPreferences.PrefValueEncryptionScheme.AES256_GCM)
            }.getOrNull()
            return cached
        }

        fun publish(context: Context, snapshot: Map<String, String>) {
            val manager = AppWidgetManager.getInstance(context)
            val widgets = listOf(TodayWidget(), BudgetWidget(), MonthWidget()).associateWith {
                manager.getAppWidgetIds(ComponentName(context, it.javaClass))
            }
            if (widgets.values.all { it.isEmpty() }) return
            storage(context)?.edit()?.clear()?.apply {
                snapshot.forEach { (k, v) -> putString(k, v) }
            }?.apply()
            widgets.forEach { (widget, ids) -> if (ids.isNotEmpty()) widget.onUpdate(context, manager, ids) }
        }
    }
}
