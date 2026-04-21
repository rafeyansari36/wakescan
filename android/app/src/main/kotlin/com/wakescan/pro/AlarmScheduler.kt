package com.wakescan.pro

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.os.Build
import android.util.Log

/// Schedules / cancels exact alarms via [AlarmManager], plus persists each
/// pending alarm so [BootReceiver] can restore them after a reboot.
object AlarmScheduler {

    private const val TAG = "AlarmScheduler"
    private const val PREFS = "wakescan_pending_alarms"

    fun schedule(
        context: Context,
        alarmId: Int,
        triggerAtMillis: Long,
        label: String,
        vibrate: Boolean,
        volume: Float,
        soundUri: String? = null,
    ) {
        val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val pi = pendingIntent(context, alarmId, label, vibrate, volume, soundUri, mutable = false)

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && !am.canScheduleExactAlarms()) {
            Log.w(TAG, "Cannot schedule exact alarms — falling back to inexact.")
            am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMillis, pi)
        } else {
            try {
                am.setAlarmClock(AlarmManager.AlarmClockInfo(triggerAtMillis, pi), pi)
            } catch (sec: SecurityException) {
                Log.w(TAG, "setAlarmClock denied; using setExactAndAllowWhileIdle.")
                am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMillis, pi)
            }
        }
        persist(context, alarmId, triggerAtMillis, label, vibrate, volume, soundUri)
        Log.i(TAG, "scheduled id=$alarmId at=$triggerAtMillis label=$label sound=${soundUri ?: "default"}")
    }

    fun cancel(context: Context, alarmId: Int) {
        val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val pi = pendingIntent(context, alarmId, "", true, 1f, null, mutable = false)
        am.cancel(pi)
        forget(context, alarmId)
        Log.i(TAG, "cancelled id=$alarmId")
    }

    private fun pendingIntent(
        context: Context,
        alarmId: Int,
        label: String,
        vibrate: Boolean,
        volume: Float,
        soundUri: String?,
        mutable: Boolean,
    ): PendingIntent {
        val intent = Intent(context, AlarmReceiver::class.java).apply {
            action = MainActivity.ACTION_ALARM_FIRE
            putExtra(MainActivity.EXTRA_ALARM_ID, alarmId)
            putExtra(MainActivity.EXTRA_LABEL, label)
            putExtra(MainActivity.EXTRA_VIBRATE, vibrate)
            putExtra(MainActivity.EXTRA_VOLUME, volume)
            if (soundUri != null) putExtra(MainActivity.EXTRA_SOUND, soundUri)
        }
        val flags = (PendingIntent.FLAG_UPDATE_CURRENT) or
            (if (mutable) PendingIntent.FLAG_MUTABLE else PendingIntent.FLAG_IMMUTABLE)
        return PendingIntent.getBroadcast(context, alarmId, intent, flags)
    }

    // ---- Persistence (for boot recovery) ----
    private fun prefs(context: Context): SharedPreferences =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    private fun persist(
        context: Context,
        alarmId: Int,
        triggerAtMillis: Long,
        label: String,
        vibrate: Boolean,
        volume: Float,
        soundUri: String?,
    ) {
        // Label may contain '|', so sound goes last and we cap split() to limit=5.
        // soundUri "" (empty) means "use default", to keep the format simple.
        val encoded = "$triggerAtMillis|$label|$vibrate|$volume|${soundUri ?: ""}"
        prefs(context).edit().putString("$alarmId", encoded).apply()
    }

    private fun forget(context: Context, alarmId: Int) {
        prefs(context).edit().remove("$alarmId").apply()
    }

    fun restoreAll(context: Context) {
        val sp = prefs(context)
        val now = System.currentTimeMillis()
        sp.all.forEach { (key, value) ->
            val id = key.toIntOrNull() ?: return@forEach
            val raw = (value as? String) ?: return@forEach
            // Split with limit=5 so any '|' in the label/soundUri doesn't misparse.
            val parts = raw.split("|", limit = 5)
            if (parts.size < 4) return@forEach
            val ts = parts[0].toLongOrNull() ?: return@forEach
            val label = parts[1]
            val vibrate = parts[2].toBooleanStrictOrNull() ?: true
            val volume = parts[3].toFloatOrNull() ?: 1f
            val soundUri = parts.getOrNull(4)?.takeIf { it.isNotEmpty() }
            // Skip past alarms; let Flutter's controller reschedule the next occurrence.
            if (ts > now) {
                schedule(context, id, ts, label, vibrate, volume, soundUri)
            }
            BootReplayBuffer.add(mapOf("type" to "BOOT_RESTORED", "alarmId" to id))
        }
    }
}
