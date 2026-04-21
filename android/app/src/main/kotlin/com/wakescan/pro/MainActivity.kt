package com.wakescan.pro

import android.app.AlarmManager
import android.app.KeyguardManager
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.PowerManager
import android.provider.OpenableColumns
import android.provider.Settings
import android.util.Log
import android.view.WindowManager
import androidx.annotation.NonNull
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {

    /// Pending MethodChannel result for an in-flight picker. Only one picker
    /// runs at a time; a second invocation while one is pending is rejected.
    private var pendingPickerResult: MethodChannel.Result? = null

    companion object {
        const val METHOD_CHANNEL = "com.wakescan.pro/alarm"
        const val EVENT_CHANNEL = "com.wakescan.pro/alarm_events"
        const val ACTION_ALARM_FIRE = "com.wakescan.pro.ACTION_ALARM_FIRE"
        const val ACTION_ALARM_STOP = "com.wakescan.pro.ACTION_ALARM_STOP"
        const val EXTRA_ALARM_ID = "alarmId"
        const val EXTRA_LABEL = "label"
        const val EXTRA_VIBRATE = "vibrate"
        const val EXTRA_VOLUME = "volume"
        const val EXTRA_SOUND = "soundUri"

        private const val REQ_PICK_RINGTONE = 7001
        private const val REQ_PICK_AUDIO_FILE = 7002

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
                        val soundUri = call.argument<String>("soundUri")
                        AlarmScheduler.schedule(this, id, triggerAt, label, vibrate, volume, soundUri)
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
                    "pickSystemRingtone" -> launchRingtonePicker(result)
                    "pickAudioFile" -> launchAudioFilePicker(result)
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

    private fun launchRingtonePicker(result: MethodChannel.Result) {
        if (pendingPickerResult != null) {
            result.error("BUSY", "Another picker is already open", null)
            return
        }
        pendingPickerResult = result
        val intent = Intent(RingtoneManager.ACTION_RINGTONE_PICKER).apply {
            putExtra(RingtoneManager.EXTRA_RINGTONE_TYPE,
                RingtoneManager.TYPE_ALARM or RingtoneManager.TYPE_RINGTONE or RingtoneManager.TYPE_NOTIFICATION)
            putExtra(RingtoneManager.EXTRA_RINGTONE_TITLE, "Select alarm sound")
            putExtra(RingtoneManager.EXTRA_RINGTONE_SHOW_DEFAULT, true)
            putExtra(RingtoneManager.EXTRA_RINGTONE_SHOW_SILENT, false)
        }
        try {
            startActivityForResult(intent, REQ_PICK_RINGTONE)
        } catch (t: Throwable) {
            pendingPickerResult = null
            result.error("PICKER_UNAVAILABLE", "No ringtone picker available", t.message)
        }
    }

    private fun launchAudioFilePicker(result: MethodChannel.Result) {
        if (pendingPickerResult != null) {
            result.error("BUSY", "Another picker is already open", null)
            return
        }
        pendingPickerResult = result
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "audio/*"
            // FLAG_GRANT_PERSISTABLE_URI_PERMISSION is what lets us call
            // takePersistableUriPermission() after the user picks.
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or
                Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION)
        }
        try {
            startActivityForResult(intent, REQ_PICK_AUDIO_FILE)
        } catch (t: Throwable) {
            pendingPickerResult = null
            result.error("PICKER_UNAVAILABLE", "No document picker available", t.message)
        }
    }

    @Deprecated("using onActivityResult for ringtone + document pickers")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != REQ_PICK_RINGTONE && requestCode != REQ_PICK_AUDIO_FILE) return

        val pending = pendingPickerResult
        pendingPickerResult = null
        if (pending == null) return

        if (resultCode != RESULT_OK || data == null) {
            pending.success(null)
            return
        }

        if (requestCode == REQ_PICK_RINGTONE) {
            val uri: Uri? = data.getParcelableExtra(RingtoneManager.EXTRA_RINGTONE_PICKED_URI)
            if (uri == null) {
                pending.success(null)
                return
            }
            val title = try {
                RingtoneManager.getRingtone(this, uri)?.getTitle(this)
            } catch (t: Throwable) {
                Log.w("MainActivity", "getRingtone title failed", t); null
            } ?: "Ringtone"
            pending.success(mapOf("uri" to uri.toString(), "title" to title))
            return
        }

        // Audio file
        val uri: Uri = data.data ?: run { pending.success(null); return }
        // Persist URI permission so MediaPlayer can read after reboot.
        try {
            contentResolver.takePersistableUriPermission(uri, Intent.FLAG_GRANT_READ_URI_PERMISSION)
        } catch (t: Throwable) {
            Log.w("MainActivity", "takePersistableUriPermission failed", t)
        }
        val title = queryDisplayName(uri) ?: uri.lastPathSegment ?: "Audio file"
        pending.success(mapOf("uri" to uri.toString(), "title" to title))
    }

    private fun queryDisplayName(uri: Uri): String? {
        return try {
            contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { c ->
                if (c.moveToFirst()) c.getString(0) else null
            }
        } catch (t: Throwable) {
            Log.w("MainActivity", "display-name query failed", t); null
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
