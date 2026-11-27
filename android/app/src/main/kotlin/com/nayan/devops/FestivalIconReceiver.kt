package com.nayan.devops

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import org.json.JSONObject

class FestivalIconReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) = refresh(context)

    companion object {
        fun refresh(context: Context) {
            val saved = context.getSharedPreferences("festival_launcher", Context.MODE_PRIVATE)
                .getString("changes", null) ?: return
            val changes = JSONObject(saved)
            val dates = changes.keys().asSequence().sorted().toList()
            val format = SimpleDateFormat("yyyy-MM-dd", Locale.US)
            val today = format.format(Date())
            val icon = dates.lastOrNull { it <= today }?.let { changes.getString(it) } ?: "default"
            val target = ComponentName(context.packageName, "${context.packageName}.Icon_$icon")
            val manager = context.packageManager
            val launcher = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
                .setPackage(context.packageName)
            val active = manager.queryIntentActivities(launcher, 0).map {
                ComponentName(context.packageName, it.activityInfo.name)
            }.filter { it.className.startsWith("${context.packageName}.Icon_") }
            if (target !in active) {
                manager.setComponentEnabledSetting(target, PackageManager.COMPONENT_ENABLED_STATE_ENABLED,
                    PackageManager.DONT_KILL_APP)
            }
            for (other in active.filter { it != target }) {
                manager.setComponentEnabledSetting(other, PackageManager.COMPONENT_ENABLED_STATE_DISABLED,
                    PackageManager.DONT_KILL_APP)
            }
            val alarm = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val pending = PendingIntent.getBroadcast(context, 0, Intent(context, FestivalIconReceiver::class.java),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
            val next = dates.firstOrNull { it > today }
            if (next == null) alarm.cancel(pending)
            else alarm.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, format.parse(next)!!.time, pending)
        }
    }
}