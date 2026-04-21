package com.wakescan.pro

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import android.util.Log

class AlarmReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent) {
        val alarmId = intent.getIntExtra(MainActivity.EXTRA_ALARM_ID, -1)
        if (alarmId <= 0) return
        val label = intent.getStringExtra(MainActivity.EXTRA_LABEL) ?: "Alarm"
        val vibrate = intent.getBooleanExtra(MainActivity.EXTRA_VIBRATE, true)
        val volume = intent.getFloatExtra(MainActivity.EXTRA_VOLUME, 1f)
        val soundUri = intent.getStringExtra(MainActivity.EXTRA_SOUND)

        Log.i("AlarmReceiver", "Triggered id=$alarmId label=$label")

        val svc = Intent(context, AlarmForegroundService::class.java).apply {
            action = MainActivity.ACTION_ALARM_FIRE
            putExtra(MainActivity.EXTRA_ALARM_ID, alarmId)
            putExtra(MainActivity.EXTRA_LABEL, label)
            putExtra(MainActivity.EXTRA_VIBRATE, vibrate)
            putExtra(MainActivity.EXTRA_VOLUME, volume)
            if (soundUri != null) putExtra(MainActivity.EXTRA_SOUND, soundUri)
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            context.startForegroundService(svc)
        } else {
            context.startService(svc)
        }
    }
}
