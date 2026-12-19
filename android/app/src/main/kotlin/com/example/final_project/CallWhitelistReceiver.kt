package com.example.final_project

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.telephony.TelephonyManager

class CallWhitelistReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent?) {
        if (intent?.action != TelephonyManager.ACTION_PHONE_STATE_CHANGED) return
        if (!NightModeStorage.isDndActive(context)) return

        val state = intent.getStringExtra(TelephonyManager.EXTRA_STATE) ?: return

        when (state) {
            TelephonyManager.EXTRA_STATE_RINGING -> {
                @Suppress("DEPRECATION")
                val incomingNumber = intent.getStringExtra(TelephonyManager.EXTRA_INCOMING_NUMBER)
                val whitelisted = NightModeStorage.isNumberWhitelisted(context, incomingNumber)
                val repeatAllowed = NightModeStorage.isAllowRepeatCallers(context) &&
                    NightModeStorage.recordIncomingCallAndCheckRepeat(context, incomingNumber)

                if (whitelisted || repeatAllowed) {
                    DndController.temporarilyAllowCall(context)
                }
            }

            TelephonyManager.EXTRA_STATE_IDLE -> {
                DndController.restoreDndAfterCall(context)
            }
        }
    }
}
