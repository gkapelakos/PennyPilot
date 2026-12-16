package com.example.pennypilot

import android.Manifest
import android.app.*
import android.content.*
import android.content.pm.PackageManager
import android.os.Build

class Renewals : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val prefs = context.getSharedPreferences(CHANNEL, Context.MODE_PRIVATE)
        val dates = prefs.getStringSet("dates", emptySet()).orEmpty()
        val now = System.currentTimeMillis()
        val due = dates.filter { it.toLong() <= now }
        if (due.any { now - it.toLong() < 36_000_000 } && allowed(context)) {
            val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            val builder = if (Build.VERSION.SDK_INT >= 26) {
                manager.createNotificationChannel(NotificationChannel(CHANNEL, "Renewals", NotificationManager.IMPORTANCE_DEFAULT))
                Notification.Builder(context, CHANNEL)
            } else Notification.Builder(context)
            val open = PendingIntent.getActivity(context, 1, Intent(context, MainActivity::class.java), PendingIntent.FLAG_IMMUTABLE)
            manager.notify(71, builder.setSmallIcon(R.drawable.ic_reminder)
                .setContentTitle("PennyPilot").setContentText("A subscription renews tomorrow.")
                .setContentIntent(open).setVisibility(Notification.VISIBILITY_PRIVATE).setAutoCancel(true).build())
        }
        schedule(context, dates - due.toSet())
    }

    companion object {
        const val CHANNEL = "renewals"
        fun allowed(context: Context) = Build.VERSION.SDK_INT < 33 ||
            context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED

        fun schedule(context: Context, dates: Set<String>) {
            val alarm = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val pending = PendingIntent.getBroadcast(context, 71, Intent(context, Renewals::class.java), PendingIntent.FLAG_IMMUTABLE)
            context.getSharedPreferences(CHANNEL, Context.MODE_PRIVATE).edit().putStringSet("dates", dates).apply()
            alarm.cancel(pending)
            val next = dates.minOfOrNull { it.toLong() } ?: return
            alarm.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, next, pending)
        }
    }
}
