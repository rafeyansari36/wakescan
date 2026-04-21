package com.wakescan.pro

import android.app.AlarmManager
import android.app.KeyguardManager
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.PowerManager
import android.provider.Settings
import android.view.WindowManager
import androidx.annotation.NonNull
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {

    companion object {
        const val METHOD_CHANNEL = "com.wakescan.pro/alarm"
        const val EVENT_CHANNEL = "com.wakescan.pro/alarm_events"
        const val ACTION_ALARM_FIRE = "com.wakescan.pro.ACTION_ALARM_FIRE"
        const val ACTION_ALARM_STOP = "com.wakescan.pro.ACTION_ALARM_STOP"
        const val EXTRA_ALARM_ID = "alarmId"
        const val EXTRA_LABEL = "label"
        const val EXTRA_VIBRATE = "vibrate"
        const val EXTRA_VOLUME = "volume"

        @Volatile
        var eventSink: EventChannel.EventSink? = null

        fun emitEvent(type: String, alarmId: Int) {
            val sink = eventSink ?: return
            sink.success(mapOf("type" to type, "alarmId" to alarmId))
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        applyLockscreenFlags()
        handleAlarmIntent(intent)
    }

    private fun applyLockscreenFlags() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(true)
            setTurnScreenOn(true)
        } else {
            @Suppress("DEPRECATION")
            window.addFlags(
                WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                    WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON or
                    WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
            )
        }
    }

    /// Called from both onCreate (cold start via full-screen-intent) and
    /// onNewIntent (warm). Buffers a TRIGGERED event for Dart and asks the
    /// keyguard to dismiss so the camera scanner works on the lock screen.
    private fun handleAlarmIntent(intent: Intent?) {
        if (intent?.action != ACTION_ALARM_FIRE) return
        val id = intent.getIntExtra(EXTRA_ALARM_ID, -1)
        if (id <= 0) return

        BootReplayBuffer.add(mapOf("type" to "TRIGGERED", "alarmId" to id))

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            val km = getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager
            km.requestDismissKeyguard(this, null)
        }
    }

    override fun configureFlutterEngine(@NonNull engine: FlutterEngine) {
        super.configureFlutterEngine(engine)

        MethodChannel(engine.dartExecutor.binaryMessenger, METHOD_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "scheduleAlarm" -> {
                        val id = (call.argument<Int>("alarmId")) ?: return@setMethodCallHandler result.error("BAD_ARG", "alarmId", null)
                        val triggerAt = (call.argument<Long>("triggerAtMillis")) ?: return@setMethodCallHandler result.error("BAD_ARG", "trigger", null)
                        val label = call.argument<String>("label") ?: "Alarm"
                        val vibrate = call.argument<Boolean>("vibrate") ?: true
                        val volume = (call.argument<Double>("volume") ?: 1.0).toFloat()
                        AlarmScheduler.schedule(this, id, triggerAt, label, vibrate, volume)
                        result.success(true)
                    }
                    "cancelAlarm" -> {
                        val id = (call.argument<Int>("alarmId")) ?: return@setMethodCallHandler result.error("BAD_ARG", "alarmId", null)
                        AlarmScheduler.cancel(this, id)
                        result.success(null)
                    }
                    "stopAlarm" -> {
                        val id = (call.argument<Int>("alarmId")) ?: return@setMethodCallHandler result.error("BAD_ARG", "alarmId", null)
                        val intent = Intent(this, AlarmForegroundService::class.java)
                            .setAction(ACTION_ALARM_STOP)
                            .putExtra(EXTRA_ALARM_ID, id)
                        startService(intent)
                        result.success(null)
                    }
                    "isIgnoringBatteryOptimizations" -> {
                        val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
                        result.success(pm.isIgnoringBatteryOptimizations(packageName))
                    }
                    "requestIgnoreBatteryOptimizations" -> {
                        val intent = Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS)
                            .setData(Uri.parse("package:$packageName"))
                            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        startActivity(intent)
                        result.success(null)
                    }
                    "canScheduleExactAlarms" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                            val am = getSystemService(Context.ALARM_SERVICE) as AlarmManager
                            result.success(am.canScheduleExactAlarms())
                        } else {
                            result.success(true)
                        }
                    }
                    "openExactAlarmSettings" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                            val intent = Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM)
                                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            startActivity(intent)
                        }
                        result.success(null)
                    }
                    "canUseFullScreenIntent" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                            result.success(nm.canUseFullScreenIntent())
                        } else {
                            result.success(true)
                        }
                    }
                    "openFullScreenIntentSettings" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                            val intent = Intent(Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT)
                                .setData(Uri.parse("package:$packageName"))
                                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            try { startActivity(intent) } catch (_: Throwable) {}
                        }
                        result.success(null)
                    }
                    "openBackgroundPopupsSettings" -> {
                        BackgroundPopupsHelper.open(this)
                        result.success(null)
                    }
                    "getManufacturer" -> result.success(Build.MANUFACTURER)
                    "openOemAutostartSettings" -> {
                        OemAutostartHelper.open(this)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }

        EventChannel(engine.dartExecutor.binaryMessenger, EVENT_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    eventSink = events
                    // Replay any boot-restored events queued before Dart was ready.
                    BootReplayBuffer.drainTo(events)
                }
                override fun onCancel(arguments: Any?) { eventSink = null }
            })
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleAlarmIntent(intent)
        // Also push directly so an already-attached sink gets it without
        // depending on BootReplayBuffer drain.
        if (intent.action == ACTION_ALARM_FIRE) {
            val id = intent.getIntExtra(EXTRA_ALARM_ID, -1)
            if (id > 0) emitEvent("TRIGGERED", id)
        }
    }
}

/// Buffers events that arrive before Flutter's EventChannel sink is attached.
object BootReplayBuffer {
    private val pending = mutableListOf<Map<String, Any>>()

    @Synchronized
    fun add(event: Map<String, Any>) {
        if (MainActivity.eventSink != null) {
            MainActivity.eventSink?.success(event)
        } else {
            pending.add(event)
        }
    }

    @Synchronized
    fun drainTo(sink: EventChannel.EventSink?) {
        if (sink == null) return
        pending.forEach { sink.success(it) }
        pending.clear()
    }
}
