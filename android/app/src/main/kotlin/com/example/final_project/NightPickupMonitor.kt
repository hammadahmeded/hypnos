package com.example.final_project

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.Build

object NightPickupMonitor {
    @Volatile
    private var registered = false

    private val receiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent?) {
            val action = intent?.action ?: return
            if (!NightModeStorage.isDndActive(context)) {
                NightModeStorage.recordPickupEnd(context)
                return
            }
            when (action) {
                Intent.ACTION_USER_PRESENT -> {
                    NightModeStorage.recordPickupStart(context)
                }
                Intent.ACTION_SCREEN_OFF -> {
                    NightModeStorage.recordPickupEnd(context)
                }
            }
        }
    }

    fun register(context: Context) {
        if (registered) return
        val appCtx = context.applicationContext
        val filter = IntentFilter().apply {
            addAction(Intent.ACTION_USER_PRESENT)
            addAction(Intent.ACTION_SCREEN_OFF)
        }
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                appCtx.registerReceiver(receiver, filter, Context.RECEIVER_NOT_EXPORTED)
            } else {
                appCtx.registerReceiver(receiver, filter)
            }
            registered = true
        } catch (_: Exception) {
        }
    }
}
