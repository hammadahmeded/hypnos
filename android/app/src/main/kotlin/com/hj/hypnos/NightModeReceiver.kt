package com.hj.hypnos

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

class NightModeReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent?) {
        val action = intent?.action ?: return

        when (action) {
            NightModeScheduler.ACTION_PRE_BEDTIME -> {
                if (NightModeStorage.isEnabled(context)) {
                    NightModeNotifications.showPreBedtimeNotification(context)
                }
            }

            NightModeScheduler.ACTION_DELAY_10_MIN -> {
                if (NightModeStorage.isEnabled(context)) {
                    val delayedUntil = NightModeScheduler.delayBedtimeBy10MinutesToday(context)
                    NightModeStorage.appendHistory(context, "delayed")
                    NightModeNotifications.showDelayedConfirmation(context, delayedUntil)
                }
            }

            NightModeScheduler.ACTION_START_NOW -> {
                NightModeNotifications.dismissReminder(context)
                DndController.enableBedtimeDnd(context)
                NightModeScheduler.rescheduleAll(context)
            }

            NightModeScheduler.ACTION_SKIP_TONIGHT -> {
                NightModeNotifications.dismissReminder(context)
                NightModeScheduler.skipTonight(context)
                NightModeNotifications.showSkippedConfirmation(context)
            }

            NightModeScheduler.ACTION_START_DND -> {
                if (NightModeStorage.isEnabled(context)) {
                    NightModeNotifications.dismissReminder(context)
                    NightModeStorage.setSkipUntilMillis(context, 0L)
                    DndController.enableBedtimeDnd(context)
                    NightModeScheduler.rescheduleAll(context)
                }
            }

            NightModeScheduler.ACTION_WAKE_ALARM -> {
                if (NightModeStorage.isEnabled(context)) {
                    NightModeStorage.setSkipUntilMillis(context, 0L)
                    AlarmService.start(context)
                    NightModeScheduler.rescheduleAll(context)
                }
            }

            NightModeScheduler.ACTION_CLASS_PRE,
            NightModeScheduler.ACTION_CLASS_START -> {
                val title = intent.getStringExtra(NightModeScheduler.EXTRA_CLASS_TITLE) ?: "Class"
                val room = intent.getStringExtra(NightModeScheduler.EXTRA_CLASS_ROOM) ?: ""
                val notifId = intent.getIntExtra(NightModeScheduler.EXTRA_NOTIF_ID, 7000)
                val isPre = action == NightModeScheduler.ACTION_CLASS_PRE
                NightModeNotifications.showClassNotification(context, title, room, isPre, notifId)
                if (!isPre && NightModeStorage.isAutoClassDnd(context)) {
                    DndController.enableClassDnd(context)
                }
                NightModeScheduler.rescheduleClasses(context)
                HypnosWidgetProvider.updateAll(context)
            }

            NightModeScheduler.ACTION_CLASS_END -> {
                DndController.disableClassDnd(context)
                NightModeScheduler.rescheduleClasses(context)
                HypnosWidgetProvider.updateAll(context)
            }

            NightModeScheduler.ACTION_WAKE_CHECK_PROMPT -> {
                NightModeNotifications.showWakeCheckNotification(context)
                NightModeScheduler.scheduleWakeCheckRestart(context)
            }

            NightModeScheduler.ACTION_WAKE_CHECK_CONFIRM -> {
                NightModeScheduler.cancelWakeUpCheck(context)
                NightModeNotifications.dismissWakeCheckNotification(context)
            }

            NightModeScheduler.ACTION_WAKE_CHECK_RESTART -> {
                NightModeNotifications.dismissWakeCheckNotification(context)
                AlarmService.start(context)
            }

            NightModeScheduler.ACTION_NAP_ALARM -> {
                NightModeStorage.setNapEndMillis(context, 0L)
                DndController.disableClassDnd(context)
                AlarmService.start(context)
                HypnosWidgetProvider.updateAll(context)
            }

            NightModeScheduler.ACTION_WIDGET_TOGGLE_DND -> {
                if (NightModeStorage.isDndActive(context)) {
                    DndController.disableBedtimeDnd(context)
                } else {
                    DndController.enableBedtimeDnd(context)
                }
                HypnosWidgetProvider.updateAll(context)
            }

            NightModeScheduler.ACTION_WIDGET_TOGGLE_NAP -> {
                val now = System.currentTimeMillis()
                if (NightModeStorage.getNapEndMillis(context) > now) {
                    NightModeScheduler.cancelPowerNap(context)
                } else {
                    NightModeScheduler.startPowerNap(context, 20)
                }
                HypnosWidgetProvider.updateAll(context)
            }

            NightModeScheduler.ACTION_WIDGET_TIMELINE_PREV -> {
                val cur = NightModeStorage.getTimelineDayOffset(context)
                NightModeStorage.setTimelineDayOffset(context, (cur - 1).coerceAtLeast(0))
                HypnosTimelineWidgetProvider.updateAll(context)
            }

            NightModeScheduler.ACTION_WIDGET_TIMELINE_NEXT -> {
                val cur = NightModeStorage.getTimelineDayOffset(context)
                NightModeStorage.setTimelineDayOffset(context, (cur + 1).coerceAtMost(6))
                HypnosTimelineWidgetProvider.updateAll(context)
            }

            NightModeScheduler.ACTION_WIDGET_TIMELINE_TODAY -> {
                NightModeStorage.setTimelineDayOffset(context, 0)
                HypnosTimelineWidgetProvider.updateAll(context)
            }

            NightModeScheduler.ACTION_EXAM_AUTO_SWITCH -> {
                val examTitle = intent.getStringExtra(NightModeScheduler.EXTRA_CLASS_TITLE) ?: "Exam"
                val examTime = intent.getStringExtra(NightModeScheduler.EXTRA_CLASS_ROOM) ?: ""
                val examDate = intent.getStringExtra(NightModeScheduler.EXTRA_EXAM_DATE) ?: ""
                if (examDate.isNotBlank()) {
                    NightModeStorage.setLastAutoSwitchExamDate(context, examDate)
                }
                NightModeStorage.setPendingExamProfileSwitch(context, true)
                NightModeStorage.setExamsProfileActive(context, true)
                NightModeScheduler.rescheduleClasses(context)
                if (NightModeStorage.isAutoLinkFirstClass(context)) {
                    NightModeScheduler.rescheduleAll(context)
                }
                HypnosWidgetProvider.updateAll(context)
                NightModeNotifications.showExamAutoSwitchNotification(context, examTitle, examTime)
            }

            Intent.ACTION_BOOT_COMPLETED -> {
                NightModeScheduler.rescheduleAll(context)
                NightModeScheduler.rescheduleClasses(context)
                NightModeScheduler.scheduleExamAutoSwitch(context)
                HypnosWidgetProvider.updateAll(context)
            }
        }
    }
}
