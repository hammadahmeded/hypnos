package com.example.final_project

import android.app.NotificationManager
import android.content.ComponentName
import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.os.Build
import android.service.quicksettings.TileService

object DndController {

    fun hasDndPermission(context: Context): Boolean {
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        return nm.isNotificationPolicyAccessGranted
    }

    fun enableBedtimeDnd(context: Context) {
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (!nm.isNotificationPolicyAccessGranted) return

        if (!NightModeStorage.isDndActive(context)) {
            NightModeStorage.setPreviousFilter(context, nm.currentInterruptionFilter)
        }

        var categories = NotificationManager.Policy.PRIORITY_CATEGORY_ALARMS
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R &&
            NightModeStorage.isAllowPriorityConversations(context)
        ) {
            categories = categories or NotificationManager.Policy.PRIORITY_CATEGORY_CONVERSATIONS
        }
        val policy = NotificationManager.Policy(
            categories,
            0,
            0
        )
        nm.notificationPolicy = policy
        nm.setInterruptionFilter(NotificationManager.INTERRUPTION_FILTER_PRIORITY)
        NightModeStorage.setDndActive(context, true)
        NightModeStorage.setDelayedUntilMillis(context, 0L)
        NightModeStorage.resetTonightPickups(context)
        NightPickupMonitor.register(context)
        if (NightModeStorage.isWindDownMediaPause(context)) {
            applyWindDownMediaMute(context)
        }
        requestTileUpdate(context)
    }

    fun disableBedtimeDnd(context: Context) {
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (nm.isNotificationPolicyAccessGranted && NightModeStorage.isDndActive(context)) {
            val prev = NightModeStorage.getPreviousFilter(context)
            val targetFilter = if (prev != -1 && prev != NotificationManager.INTERRUPTION_FILTER_UNKNOWN) {
                prev
            } else {
                NotificationManager.INTERRUPTION_FILTER_ALL
            }
            nm.setInterruptionFilter(targetFilter)
        }
        NightModeStorage.recordPickupEnd(context)
        NightModeStorage.setDndActive(context, false)
        NightModeStorage.setTempCallBypass(context, false)
        NightModeStorage.setDelayedUntilMillis(context, 0L)
        restoreWindDownMediaVolume(context)
        requestTileUpdate(context)
    }

    private fun applyWindDownMediaMute(context: Context) {
        try {
            val am = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val req = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN)
                    .setAudioAttributes(
                        AudioAttributes.Builder()
                            .setUsage(AudioAttributes.USAGE_MEDIA)
                            .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                            .build()
                    )
                    .build()
                am.requestAudioFocus(req)
                am.abandonAudioFocusRequest(req)
            } else {
                @Suppress("DEPRECATION")
                am.requestAudioFocus(null, AudioManager.STREAM_MUSIC, AudioManager.AUDIOFOCUS_GAIN)
            }
            val currentVol = am.getStreamVolume(AudioManager.STREAM_MUSIC)
            if (NightModeStorage.getSavedMediaVolume(context) < 0) {
                NightModeStorage.setSavedMediaVolume(context, currentVol)
            }
            am.setStreamVolume(AudioManager.STREAM_MUSIC, 0, 0)
        } catch (_: Exception) {
        }
    }

    private fun restoreWindDownMediaVolume(context: Context) {
        val saved = NightModeStorage.getSavedMediaVolume(context)
        if (saved < 0) return
        NightModeStorage.setSavedMediaVolume(context, -1)
        try {
            val am = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
            val max = am.getStreamMaxVolume(AudioManager.STREAM_MUSIC)
            am.setStreamVolume(AudioManager.STREAM_MUSIC, saved.coerceIn(0, max), 0)
        } catch (_: Exception) {
        }
    }

    fun enableClassDnd(context: Context) {
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (!nm.isNotificationPolicyAccessGranted) return
        if (NightModeStorage.isDndActive(context)) return

        if (!NightModeStorage.isClassDndActive(context)) {
            NightModeStorage.setPreviousFilter(context, nm.currentInterruptionFilter)
        }
        nm.setInterruptionFilter(NotificationManager.INTERRUPTION_FILTER_PRIORITY)
        NightModeStorage.setClassDndActive(context, true)
    }

    fun disableClassDnd(context: Context) {
        if (!NightModeStorage.isClassDndActive(context)) return
        NightModeStorage.setClassDndActive(context, false)
        if (NightModeStorage.isDndActive(context)) return

        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (nm.isNotificationPolicyAccessGranted) {
            val prev = NightModeStorage.getPreviousFilter(context)
            val targetFilter = if (prev != -1 && prev != NotificationManager.INTERRUPTION_FILTER_UNKNOWN) {
                prev
            } else {
                NotificationManager.INTERRUPTION_FILTER_ALL
            }
            nm.setInterruptionFilter(targetFilter)
        }
    }

    fun temporarilyAllowCall(context: Context) {
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (!nm.isNotificationPolicyAccessGranted) return
        if (!NightModeStorage.isDndActive(context)) return

        NightModeStorage.setTempCallBypass(context, true)
        nm.setInterruptionFilter(NotificationManager.INTERRUPTION_FILTER_ALL)
    }

    fun restoreDndAfterCall(context: Context) {
        if (!NightModeStorage.isTempCallBypass(context)) return
        NightModeStorage.setTempCallBypass(context, false)

        if (NightModeStorage.isDndActive(context)) {
            val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            if (nm.isNotificationPolicyAccessGranted) {
                nm.setInterruptionFilter(NotificationManager.INTERRUPTION_FILTER_PRIORITY)
            }
        }
    }

    private fun requestTileUpdate(context: Context) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            try {
                TileService.requestListeningState(
                    context,
                    ComponentName(context, NightModeTileService::class.java)
                )
            } catch (_: Exception) {
            }
        }
    }
}
