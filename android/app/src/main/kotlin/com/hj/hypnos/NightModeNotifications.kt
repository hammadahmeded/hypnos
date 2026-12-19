package com.hj.hypnos

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import androidx.core.app.NotificationCompat
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

object NightModeNotifications {
    const val CHANNEL_REMINDER = "night_mode_reminder"
    const val CHANNEL_ALARM = "night_mode_alarm"
    const val CHANNEL_CLASSES = "class_reminders"
    const val NOTIF_ID_REMINDER = 2001
    const val NOTIF_ID_ALARM = 2002
    const val NOTIF_ID_WAKE_CHECK = 2003
    const val NOTIF_ID_EXAM_SWITCH = 2004

    fun ensureChannels(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

        val reminderChannel = NotificationChannel(
            CHANNEL_REMINDER,
            "Bedtime Reminders",
            NotificationManager.IMPORTANCE_HIGH
        ).apply {
            description = "Notifies 15 minutes before bedtime starts"
        }

        val alarmChannel = NotificationChannel(
            CHANNEL_ALARM,
            "Wake-Up Alarm",
            NotificationManager.IMPORTANCE_HIGH
        ).apply {
            description = "Wake-up alarm requiring puzzle dismissal"
            setSound(null, null)
            enableVibration(true)
        }

        val classChannel = NotificationChannel(
            CHANNEL_CLASSES,
            "Class Reminders",
            NotificationManager.IMPORTANCE_HIGH
        ).apply {
            description = "Notifies 15 minutes before class and at class time"
        }

        nm.createNotificationChannel(reminderChannel)
        nm.createNotificationChannel(alarmChannel)
        nm.createNotificationChannel(classChannel)
    }

    fun showPreBedtimeNotification(context: Context) {
        ensureChannels(context)
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

        val openIntent = Intent(context, MainActivity::class.java)
        val openPi = PendingIntent.getActivity(
            context,
            3001,
            openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val delayPi = PendingIntent.getBroadcast(
            context,
            3002,
            Intent(context, NightModeReceiver::class.java).apply {
                action = NightModeScheduler.ACTION_DELAY_10_MIN
            },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val startNowPi = PendingIntent.getBroadcast(
            context,
            3003,
            Intent(context, NightModeReceiver::class.java).apply {
                action = NightModeScheduler.ACTION_START_NOW
            },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val skipPi = PendingIntent.getBroadcast(
            context,
            3004,
            Intent(context, NightModeReceiver::class.java).apply {
                action = NightModeScheduler.ACTION_SKIP_TONIGHT
            },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val notif = NotificationCompat.Builder(context, CHANNEL_REMINDER)
            .setSmallIcon(android.R.drawable.ic_lock_idle_alarm)
            .setContentTitle("Hypnos")
            .setContentText("Your bedtime will start in 15 mins.")
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setAutoCancel(true)
            .setContentIntent(openPi)
            .addAction(0, "Delay 10 mins", delayPi)
            .addAction(0, "Start now", startNowPi)
            .addAction(0, "Skip tonight", skipPi)
            .build()

        nm.notify(NOTIF_ID_REMINDER, notif)
    }

    fun showExamAutoSwitchNotification(
        context: Context,
        firstExamTitle: String,
        firstExamTime: String
    ) {
        ensureChannels(context)
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

        val openIntent = Intent(context, MainActivity::class.java)
        val openPi = PendingIntent.getActivity(
            context,
            3010,
            openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val body = "Your first exam ($firstExamTitle) is tomorrow at $firstExamTime. Hypnos switched from Classes to your Exams profile."
        val notif = NotificationCompat.Builder(context, CHANNEL_REMINDER)
            .setSmallIcon(android.R.drawable.ic_lock_idle_alarm)
            .setContentTitle("Switched to Exams Profile")
            .setContentText(body)
            .setStyle(NotificationCompat.BigTextStyle().bigText(body))
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setAutoCancel(true)
            .setContentIntent(openPi)
            .build()

        nm.notify(NOTIF_ID_EXAM_SWITCH, notif)
    }

    fun showDelayedConfirmation(context: Context, delayedUntilMillis: Long) {
        ensureChannels(context)
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val timeText = SimpleDateFormat("HH:mm", Locale.getDefault()).format(Date(delayedUntilMillis))

        val notif = NotificationCompat.Builder(context, CHANNEL_REMINDER)
            .setSmallIcon(android.R.drawable.ic_lock_idle_alarm)
            .setContentTitle("Hypnos")
            .setContentText("Bedtime delayed by 10 mins for today. Starts at $timeText.")
            .setPriority(NotificationCompat.PRIORITY_DEFAULT)
            .setAutoCancel(true)
            .build()

        nm.notify(NOTIF_ID_REMINDER, notif)
    }

    fun showSkippedConfirmation(context: Context) {
        ensureChannels(context)
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

        val notif = NotificationCompat.Builder(context, CHANNEL_REMINDER)
            .setSmallIcon(android.R.drawable.ic_lock_idle_alarm)
            .setContentTitle("Hypnos")
            .setContentText("Bedtime skipped for tonight. Schedule remains unchanged.")
            .setPriority(NotificationCompat.PRIORITY_DEFAULT)
            .setAutoCancel(true)
            .build()

        nm.notify(NOTIF_ID_REMINDER, notif)
    }

    fun dismissReminder(context: Context) {
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        nm.cancel(NOTIF_ID_REMINDER)
    }

    fun showClassNotification(
        context: Context,
        title: String,
        room: String,
        isPreReminder: Boolean,
        notifId: Int
    ) {
        ensureChannels(context)
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

        val openIntent = Intent(context, MainActivity::class.java)
        val openPi = PendingIntent.getActivity(
            context,
            notifId,
            openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val leadMins = NightModeStorage.getClassLeadMinutes(context)
        val cleanTitle = if (title.isBlank()) "Class" else title.trim()
        val cleanRoom = if (room.isBlank()) "assigned room" else room.trim()
        val body = if (isPreReminder) {
            "You have $cleanTitle in room $cleanRoom in $leadMins mins."
        } else {
            "You have $cleanTitle in room $cleanRoom."
        }

        val notif = NotificationCompat.Builder(context, CHANNEL_CLASSES)
            .setSmallIcon(android.R.drawable.ic_lock_idle_alarm)
            .setContentTitle(if (isPreReminder) "Upcoming Class" else "Class Starting")
            .setContentText(body)
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setAutoCancel(true)
            .setContentIntent(openPi)
            .build()

        nm.notify(notifId, notif)
    }

    fun showWakeCheckNotification(context: Context) {
        ensureChannels(context)
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

        val confirmPi = PendingIntent.getBroadcast(
            context,
            3010,
            Intent(context, NightModeReceiver::class.java).apply {
                action = NightModeScheduler.ACTION_WAKE_CHECK_CONFIRM
            },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val notif = NotificationCompat.Builder(context, CHANNEL_REMINDER)
            .setSmallIcon(android.R.drawable.ic_lock_idle_alarm)
            .setContentTitle("Hypnos — Still Awake?")
            .setContentText("Tap \"I'm Awake!\" within 60 seconds or the alarm will restart.")
            .setPriority(NotificationCompat.PRIORITY_MAX)
            .setOngoing(true)
            .addAction(0, "I'm Awake!", confirmPi)
            .build()

        nm.notify(NOTIF_ID_WAKE_CHECK, notif)
    }

    fun dismissWakeCheckNotification(context: Context) {
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        nm.cancel(NOTIF_ID_WAKE_CHECK)
    }
}
