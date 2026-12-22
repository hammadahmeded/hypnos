package com.hj.hypnos

import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import androidx.core.app.NotificationCompat

class AlarmService : Service() {

    private var mediaPlayer: MediaPlayer? = null
    private var vibrator: Vibrator? = null
    private var wakeLock: PowerManager.WakeLock? = null
    private val rampHandler = Handler(Looper.getMainLooper())
    private var currentVolume = 0.15f
    private var audioStarted = false

    private val delayedAudioRunnable = Runnable {
        if (!NightModeStorage.isAlarmRinging(this@AlarmService)) return@Runnable
        if (!audioStarted && NightModeStorage.isAlarmSoundEnabled(this@AlarmService)) {
            audioStarted = true
            startAudio()
            if (NightModeStorage.isAlarmAntiCheat(this@AlarmService)) {
                rampHandler.postDelayed(volumeGuardRunnable, 1500L)
            }
        }
    }

    private val rampRunnable = object : Runnable {
        override fun run() {
            val player = mediaPlayer ?: return
            currentVolume = (currentVolume + 0.05f).coerceAtMost(1.0f)
            try {
                player.setVolume(currentVolume, currentVolume)
            } catch (_: Exception) {
            }
            if (currentVolume < 1.0f) {
                rampHandler.postDelayed(this, 2500L)
            }
        }
    }

    private val volumeGuardRunnable = object : Runnable {
        override fun run() {
            if (!NightModeStorage.isAlarmRinging(this@AlarmService)) return
            try {
                val am = getSystemService(Context.AUDIO_SERVICE) as AudioManager
                val maxVol = am.getStreamMaxVolume(AudioManager.STREAM_ALARM)
                val minTarget = (maxVol * 0.7f).toInt().coerceAtLeast(1)
                if (am.getStreamVolume(AudioManager.STREAM_ALARM) < minTarget) {
                    am.setStreamVolume(AudioManager.STREAM_ALARM, minTarget, 0)
                }
            } catch (_: Exception) {
            }
            rampHandler.postDelayed(this, 1500L)
        }
    }

    companion object {
        const val ACTION_START = "com.hj.hypnos.ALARM_START"
        const val ACTION_STOP = "com.hj.hypnos.ALARM_STOP"
        const val ACTION_EXTEND_GRACE = "com.hj.hypnos.ALARM_EXTEND_GRACE"
        const val EXTRA_OPEN_PUZZLE = "open_puzzle"

        fun start(context: Context) {
            val intent = Intent(context, AlarmService::class.java).apply {
                action = ACTION_START
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(intent)
            } else {
                context.startService(intent)
            }
        }

        fun stop(context: Context) {
            val intent = Intent(context, AlarmService::class.java).apply {
                action = ACTION_STOP
            }
            context.startService(intent)
        }

        fun extendRoommateGrace(context: Context) {
            if (!NightModeStorage.isAlarmRinging(context)) return
            if (!NightModeStorage.isRoommateSafeAlarm(context)) return
            val intent = Intent(context, AlarmService::class.java).apply {
                action = ACTION_EXTEND_GRACE
            }
            try {
                context.startService(intent)
            } catch (_: Exception) {
            }
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_STOP -> {
                NightModeStorage.appendHistory(this, "completed")
                stopAlarmAndCleanup()
                return START_NOT_STICKY
            }
            ACTION_EXTEND_GRACE -> {
                if (!audioStarted && NightModeStorage.isRoommateSafeAlarm(this)) {
                    rampHandler.removeCallbacks(delayedAudioRunnable)
                    rampHandler.postDelayed(delayedAudioRunnable, 30_000L)
                }
            }
            ACTION_START, null -> {
                startAlarm()
            }
        }
        return START_STICKY
    }

    private fun startAlarm() {
        NightModeStorage.setAlarmRinging(this, true)
        NightModeNotifications.ensureChannels(this)

        val fullScreenIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                Intent.FLAG_ACTIVITY_CLEAR_TOP or
                Intent.FLAG_ACTIVITY_SINGLE_TOP
            putExtra(EXTRA_OPEN_PUZZLE, true)
        }
        val fullScreenPi = PendingIntent.getActivity(
            this,
            4001,
            fullScreenIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val notification = NotificationCompat.Builder(this, NightModeNotifications.CHANNEL_ALARM)
            .setSmallIcon(android.R.drawable.ic_lock_idle_alarm)
            .setContentTitle("Wake Up")
            .setContentText("Solve the puzzle to stop the alarm.")
            .setPriority(NotificationCompat.PRIORITY_MAX)
            .setCategory(NotificationCompat.CATEGORY_ALARM)
            .setOngoing(true)
            .setAutoCancel(false)
            .setFullScreenIntent(fullScreenPi, true)
            .setContentIntent(fullScreenPi)
            .build()

        startForeground(NightModeNotifications.NOTIF_ID_ALARM, notification)

        acquireWakeLock()
        audioStarted = false
        val roommateSafe = NightModeStorage.isRoommateSafeAlarm(this)

        if (roommateSafe) {
            // Start silent escalating vibration first; ramp in audio only if unsolved after grace window
            startVibration(roommateSafe = true)
            if (NightModeStorage.isAlarmSoundEnabled(this)) {
                val graceMs = NightModeStorage.getRoommateSafeGraceSeconds(this) * 1000L
                rampHandler.removeCallbacks(delayedAudioRunnable)
                rampHandler.postDelayed(delayedAudioRunnable, graceMs)
            }
        } else {
            if (NightModeStorage.isAlarmSoundEnabled(this)) {
                audioStarted = true
                startAudio()
                if (NightModeStorage.isAlarmAntiCheat(this)) {
                    rampHandler.postDelayed(volumeGuardRunnable, 1500L)
                }
            }
            if (NightModeStorage.isAlarmVibrationEnabled(this)) {
                startVibration(roommateSafe = false)
            }
        }

        try {
            startActivity(fullScreenIntent)
        } catch (_: Exception) {
        }
    }

    private fun acquireWakeLock() {
        if (wakeLock == null) {
            val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
            wakeLock = pm.newWakeLock(
                PowerManager.PARTIAL_WAKE_LOCK,
                "NightMode:AlarmWakeLock"
            ).apply {
                acquire(10 * 60 * 1000L)
            }
        }
    }

    private fun startAudio() {
        if (mediaPlayer != null) return
        try {
            val savedUri = NightModeStorage.getAlarmToneUri(this)
            val uri = if (!savedUri.isNullOrBlank()) {
                Uri.parse(savedUri)
            } else {
                RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
                    ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
                    ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_RINGTONE)
            }

            val ramp = NightModeStorage.isVolumeRampEnabled(this)
            currentVolume = if (ramp) 0.15f else 1.0f

            val player = MediaPlayer().apply {
                setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_ALARM)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                        .build()
                )
                setDataSource(this@AlarmService, uri)
                isLooping = true
                prepare()
                setVolume(currentVolume, currentVolume)
                start()
            }
            mediaPlayer = player

            if (ramp) {
                rampHandler.postDelayed(rampRunnable, 2500L)
            }
        } catch (_: Exception) {
        }
    }

    private fun startVibration(roommateSafe: Boolean = false) {
        val pattern = if (roommateSafe) {
            longArrayOf(0, 220, 480, 380, 420, 650, 350)
        } else {
            longArrayOf(0, 600, 400)
        }
        vibrator = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val vm = getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as VibratorManager
            vm.defaultVibrator
        } else {
            @Suppress("DEPRECATION")
            getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            if (roommateSafe && vibrator?.hasAmplitudeControl() == true) {
                val amplitudes = intArrayOf(0, 80, 0, 150, 0, 240, 0)
                vibrator?.vibrate(VibrationEffect.createWaveform(pattern, amplitudes, 0))
            } else {
                vibrator?.vibrate(VibrationEffect.createWaveform(pattern, 0))
            }
        } else {
            @Suppress("DEPRECATION")
            vibrator?.vibrate(pattern, 0)
        }
    }

    private fun stopAlarmAndCleanup() {
        rampHandler.removeCallbacksAndMessages(null)
        NightModeStorage.setAlarmRinging(this, false)
        DndController.disableBedtimeDnd(this)

        try {
            mediaPlayer?.stop()
            mediaPlayer?.release()
        } catch (_: Exception) {
        } finally {
            mediaPlayer = null
        }

        try {
            vibrator?.cancel()
        } catch (_: Exception) {
        } finally {
            vibrator = null
        }

        try {
            if (wakeLock?.isHeld == true) {
                wakeLock?.release()
            }
        } catch (_: Exception) {
        } finally {
            wakeLock = null
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } else {
            @Suppress("DEPRECATION")
            stopForeground(true)
        }
        stopSelf()
    }

    override fun onDestroy() {
        stopAlarmAndCleanup()
        super.onDestroy()
    }
}
