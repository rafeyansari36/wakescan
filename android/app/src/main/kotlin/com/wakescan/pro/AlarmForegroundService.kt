package com.wakescan.pro

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.util.Log
import androidx.core.app.NotificationCompat

/// Plays alarm sound + vibration, holds a partial wake-lock, and posts the
/// full-screen-intent notification so [FullScreenAlarmActivity] launches even
/// from the lock screen / killed-app state.
class AlarmForegroundService : Service() {

    private var player: MediaPlayer? = null
    private var vibrator: Vibrator? = null
    private var wakeLock: PowerManager.WakeLock? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        ensureChannels()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            MainActivity.ACTION_ALARM_FIRE -> startAlarm(intent)
            MainActivity.ACTION_ALARM_STOP -> {
                stopAlarm(intent.getIntExtra(MainActivity.EXTRA_ALARM_ID, -1))
                return START_NOT_STICKY
            }
            else -> stopSelf()
        }
        return START_STICKY
    }

    private fun startAlarm(intent: Intent) {
        val alarmId = intent.getIntExtra(MainActivity.EXTRA_ALARM_ID, -1)
        val label = intent.getStringExtra(MainActivity.EXTRA_LABEL) ?: "Alarm"
        val vibrate = intent.getBooleanExtra(MainActivity.EXTRA_VIBRATE, true)
        val volume = intent.getFloatExtra(MainActivity.EXTRA_VOLUME, 1f)
        val soundUri = intent.getStringExtra(MainActivity.EXTRA_SOUND)

        Log.i("AlarmService", "startAlarm id=$alarmId label=$label")

        acquireWake()

        val fullScreenIntent = Intent(this, FullScreenAlarmActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                Intent.FLAG_ACTIVITY_CLEAR_TASK or
                Intent.FLAG_ACTIVITY_NO_USER_ACTION or
                Intent.FLAG_ACTIVITY_NO_HISTORY
            putExtra(MainActivity.EXTRA_ALARM_ID, alarmId)
            putExtra(MainActivity.EXTRA_LABEL, label)
        }
        val piFlags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        val fullScreenPI =
            PendingIntent.getActivity(this, alarmId, fullScreenIntent, piFlags)

        val notif: Notification = NotificationCompat.Builder(this, NOTIF_CHANNEL)
            .setSmallIcon(android.R.drawable.ic_lock_idle_alarm)
            .setContentTitle("Alarm — $label")
            .setContentText("Scan your code to dismiss.")
            .setPriority(NotificationCompat.PRIORITY_MAX)
            .setCategory(NotificationCompat.CATEGORY_ALARM)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setOngoing(true)
            .setAutoCancel(false)
            .setFullScreenIntent(fullScreenPI, true)
            .setContentIntent(fullScreenPI)
            .build()

        // Start foreground FIRST — that way any subsequent startActivity call is
        // made from a visible foreground component, which bypasses Android 10+
        // background-activity-start restrictions.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            startForeground(NOTIF_ID, notif, ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE)
        } else {
            startForeground(NOTIF_ID, notif)
        }

        startSound(volume, soundUri)
        if (vibrate) startVibration()

        // Direct activity launch for the common case where the phone is
        // unlocked and the user is in another app. Succeeds when the notification
        // full-screen-intent permission (USE_FULL_SCREEN_INTENT + CATEGORY_ALARM)
        // is honoured by the OS. On OEM skins that block it, users can enable
        // the optional "Background pop-ups" OEM permission from the app.
        try {
            startActivity(fullScreenIntent)
            Log.i("AlarmService", "launched FullScreenAlarmActivity directly")
        } catch (t: Throwable) {
            Log.w("AlarmService", "direct startActivity blocked — relying on notification fullScreenIntent", t)
        }

        MainActivity.emitEvent("TRIGGERED", alarmId)
    }

    private fun stopAlarm(alarmId: Int) {
        Log.i("AlarmService", "stopAlarm id=$alarmId")
        try { player?.stop() } catch (_: Throwable) {}
        player?.release()
        player = null
        vibrator?.cancel()
        releaseWake()
        if (alarmId > 0) MainActivity.emitEvent("STOPPED", alarmId)
        stopForeground(STOP_FOREGROUND_REMOVE)
        stopSelf()
    }

    private fun startSound(volume: Float, soundUri: String?) {
        val customUri: Uri? = soundUri?.takeIf { it.isNotEmpty() }?.let {
            try { Uri.parse(it) } catch (t: Throwable) {
                Log.w("AlarmService", "bad sound uri, falling back to default", t); null
            }
        }
        val defaultUri: Uri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
            ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_RINGTONE)

        // Try the user-picked URI first; on any failure (deleted file, revoked
        // permission, unsupported format) fall back to the system default so
        // the alarm is NEVER silent.
        if (customUri != null && tryBuildPlayer(customUri, volume)) {
            // success
        } else {
            if (customUri != null) Log.w("AlarmService", "custom sound failed — using default")
            if (!tryBuildPlayer(defaultUri, volume)) {
                Log.e("AlarmService", "even default sound failed to start")
            }
        }

        // Force alarm stream to safe-audible volume.
        try {
            val am = getSystemService(Context.AUDIO_SERVICE) as AudioManager
            val max = am.getStreamMaxVolume(AudioManager.STREAM_ALARM)
            am.setStreamVolume(AudioManager.STREAM_ALARM,
                (max * volume).toInt().coerceAtLeast(1), 0)
        } catch (t: Throwable) {
            Log.w("AlarmService", "setStreamVolume failed", t)
        }
    }

    private fun tryBuildPlayer(uri: Uri, volume: Float): Boolean {
        return try {
            player?.release()
            player = MediaPlayer().apply {
                setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_ALARM)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                        .build()
                )
                setDataSource(this@AlarmForegroundService, uri)
                isLooping = true
                setVolume(volume, volume)
                setOnPreparedListener { it.start() }
                prepareAsync()
            }
            true
        } catch (t: Throwable) {
            Log.w("AlarmService", "MediaPlayer failed for $uri", t)
            try { player?.release() } catch (_: Throwable) {}
            player = null
            false
        }
    }

    private fun startVibration() {
        val v: Vibrator? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            (getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as VibratorManager).defaultVibrator
        } else {
            @Suppress("DEPRECATION")
            getSystemService(Context.VIBRATOR_SERVICE) as Vibrator?
        }
        vibrator = v
        val pattern = longArrayOf(0, 800, 400, 800, 400, 800)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            v?.vibrate(VibrationEffect.createWaveform(pattern, 0))
        } else {
            @Suppress("DEPRECATION")
            v?.vibrate(pattern, 0)
        }
    }

    private fun acquireWake() {
        val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
        wakeLock = pm.newWakeLock(
            PowerManager.PARTIAL_WAKE_LOCK or
                PowerManager.ACQUIRE_CAUSES_WAKEUP or
                PowerManager.ON_AFTER_RELEASE,
            "wakescan:alarm"
        ).apply { setReferenceCounted(false); acquire(10 * 60 * 1000L) }
    }

    private fun releaseWake() {
        try { if (wakeLock?.isHeld == true) wakeLock?.release() } catch (_: Throwable) {}
        wakeLock = null
    }

    private fun ensureChannels() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (nm.getNotificationChannel(NOTIF_CHANNEL) == null) {
            nm.createNotificationChannel(
                NotificationChannel(
                    NOTIF_CHANNEL,
                    "Alarm",
                    NotificationManager.IMPORTANCE_HIGH
                ).apply {
                    description = "Wake-up alarms"
                    setBypassDnd(true)
                    enableVibration(true)
                    lockscreenVisibility = Notification.VISIBILITY_PUBLIC
                }
            )
        }
    }

    override fun onDestroy() {
        try { player?.release() } catch (_: Throwable) {}
        vibrator?.cancel()
        releaseWake()
        super.onDestroy()
    }

    companion object {
        const val NOTIF_CHANNEL = "wakescan_alarm_channel"
        const val NOTIF_ID = 9100
    }
}
