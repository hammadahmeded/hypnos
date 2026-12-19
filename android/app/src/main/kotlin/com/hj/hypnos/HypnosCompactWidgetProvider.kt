package com.hj.hypnos

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
import java.util.Calendar
import java.util.Locale

class HypnosCompactWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (widgetId in appWidgetIds) {
            updateWidget(context, appWidgetManager, widgetId)
        }
    }

    companion object {
        fun updateAll(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(
                ComponentName(context, HypnosCompactWidgetProvider::class.java)
            )
            for (id in ids) {
                updateWidget(context, manager, id)
            }
        }

        private fun updateWidget(
            context: Context,
            manager: AppWidgetManager,
            widgetId: Int
        ) {
            val views = RemoteViews(context.packageName, R.layout.hypnos_widget_compact)

            val launchIntent = Intent(context, MainActivity::class.java)
            val launchPi = PendingIntent.getActivity(
                context,
                8002,
                launchIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.compact_widget_root, launchPi)

            val cal = Calendar.getInstance()
            val todayKey = String.format(
                Locale.US,
                "%04d-%02d-%02d",
                cal.get(Calendar.YEAR),
                cal.get(Calendar.MONTH) + 1,
                cal.get(Calendar.DAY_OF_MONTH)
            )
            val todayIso = when (cal.get(Calendar.DAY_OF_WEEK)) {
                Calendar.MONDAY -> 1
                Calendar.TUESDAY -> 2
                Calendar.WEDNESDAY -> 3
                Calendar.THURSDAY -> 4
                Calendar.FRIDAY -> 5
                Calendar.SATURDAY -> 6
                else -> 7
            }
            val nowMin = cal.get(Calendar.HOUR_OF_DAY) * 60 + cal.get(Calendar.MINUTE)
            val nowMs = cal.timeInMillis

            // 1. Prioritize upcoming exam if one is scheduled
            val nextExam = NightModeStorage.getExams(context)
                .mapNotNull { exam ->
                    val parts = exam.date.split("-")
                    if (parts.size != 3) return@mapNotNull null
                    val y = parts[0].toIntOrNull() ?: return@mapNotNull null
                    val m = parts[1].toIntOrNull() ?: return@mapNotNull null
                    val d = parts[2].toIntOrNull() ?: return@mapNotNull null
                    val exCal = Calendar.getInstance().apply {
                        set(y, m - 1, d, exam.hour, exam.minute, 0)
                        set(Calendar.MILLISECOND, 0)
                    }
                    val endMs = exCal.timeInMillis + exam.durationMinutes * 60_000L
                    if (endMs > nowMs) Pair(exam, exCal.timeInMillis) else null
                }
                .minByOrNull { it.second }

            if (nextExam != null) {
                val (exam, startMs) = nextExam
                val timeStr = String.format(Locale.getDefault(), "%02d:%02d", exam.hour, exam.minute)
                val slotText = if (exam.slot.isBlank()) "" else " • Slot ${exam.slot}"
                val diffMin = ((startMs - nowMs) / 60_000L).coerceAtLeast(0L)
                val badge = when {
                    diffMin == 0L -> "NOW"
                    diffMin < 60L -> "IN ${diffMin}M"
                    diffMin < 1440L -> "IN ${diffMin / 60}H"
                    else -> "IN ${diffMin / 1440}D"
                }
                views.setTextViewText(R.id.compact_badge, "EXAM $badge")
                views.setTextViewText(R.id.compact_title, exam.title)
                views.setTextViewText(R.id.compact_time, "${exam.date}  $timeStr")
                views.setTextViewText(R.id.compact_meta, "Exam$slotText")
                manager.updateAppWidget(widgetId, views)
                return
            }

            // 2. Otherwise show ongoing or next class today
            val todayClasses = NightModeStorage.getClasses(context)
                .filter { item ->
                    if (!item.enabled) return@filter false
                    if (item.cancelledDate == todayKey) return@filter false
                    if (item.specificDate != null) {
                        item.specificDate == todayKey
                    } else {
                        item.days.contains(todayIso)
                    }
                }
                .sortedBy { it.effectiveHour(todayKey) * 60 + it.effectiveMinute(todayKey) }

            val ongoing = todayClasses.firstOrNull {
                val s = it.effectiveHour(todayKey) * 60 + it.effectiveMinute(todayKey)
                val e = it.effectiveEndHour(todayKey) * 60 + it.effectiveEndMinute(todayKey)
                nowMin in s until e
            }
            val upcoming = todayClasses.firstOrNull {
                (it.effectiveHour(todayKey) * 60 + it.effectiveMinute(todayKey)) >= nowMin
            }

            if (ongoing != null) {
                val endStr = String.format(
                    Locale.getDefault(),
                    "%02d:%02d",
                    ongoing.effectiveEndHour(todayKey),
                    ongoing.effectiveEndMinute(todayKey)
                )
                val room = ongoing.effectiveRoom(todayKey).ifBlank { "TBA" }
                views.setTextViewText(R.id.compact_badge, "NOW")
                views.setTextViewText(R.id.compact_title, ongoing.title)
                views.setTextViewText(R.id.compact_time, "Until $endStr")
                views.setTextViewText(R.id.compact_meta, "Room $room")
            } else if (upcoming != null) {
                val startStr = String.format(
                    Locale.getDefault(),
                    "%02d:%02d",
                    upcoming.effectiveHour(todayKey),
                    upcoming.effectiveMinute(todayKey)
                )
                val room = upcoming.effectiveRoom(todayKey).ifBlank { "TBA" }
                views.setTextViewText(R.id.compact_badge, "NEXT")
                views.setTextViewText(R.id.compact_title, upcoming.title)
                views.setTextViewText(R.id.compact_time, startStr)
                views.setTextViewText(R.id.compact_meta, "Room $room")
            } else {
                val bedStr = String.format(
                    Locale.getDefault(),
                    "%02d:%02d",
                    NightModeStorage.getBedHour(context),
                    NightModeStorage.getBedMinute(context)
                )
                val wakeStr = String.format(
                    Locale.getDefault(),
                    "%02d:%02d",
                    NightModeStorage.getWakeHour(context),
                    NightModeStorage.getWakeMinute(context)
                )
                views.setTextViewText(
                    R.id.compact_badge,
                    if (NightModeStorage.isDndActive(context)) "DND" else "SLEEP"
                )
                views.setTextViewText(
                    R.id.compact_title,
                    if (NightModeStorage.isEnabled(context)) "Bedtime" else "Schedule Off"
                )
                views.setTextViewText(R.id.compact_time, bedStr)
                views.setTextViewText(R.id.compact_meta, "Wake $wakeStr")
            }

            manager.updateAppWidget(widgetId, views)
        }
    }
}
