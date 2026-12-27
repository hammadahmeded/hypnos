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
            val palette = WidgetThemeHelper.resolve(context)
            views.setInt(R.id.compact_widget_root, "setBackgroundResource", palette.backgroundRes)
            views.setTextColor(R.id.compact_brand, palette.accentColor)
            views.setTextColor(R.id.compact_time, palette.accentColor)
            views.setTextColor(R.id.compact_badge, palette.secondaryColor)
            views.setInt(R.id.compact_btn_dnd, "setBackgroundResource", palette.secondaryPillRes)
            views.setTextColor(R.id.compact_btn_dnd, palette.secondaryColor)
            views.setInt(R.id.compact_btn_nap, "setBackgroundResource", palette.accentPillRes)
            views.setTextColor(R.id.compact_btn_nap, palette.accentColor)

            val launchIntent = Intent(context, MainActivity::class.java)
            val launchPi = PendingIntent.getActivity(
                context,
                8002,
                launchIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.compact_widget_root, launchPi)

            val dndPi = PendingIntent.getBroadcast(
                context,
                8102,
                Intent(context, NightModeReceiver::class.java).apply {
                    action = NightModeScheduler.ACTION_WIDGET_TOGGLE_DND
                },
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            val napPi = PendingIntent.getBroadcast(
                context,
                8103,
                Intent(context, NightModeReceiver::class.java).apply {
                    action = NightModeScheduler.ACTION_WIDGET_TOGGLE_NAP
                },
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            val isDnd = NightModeStorage.isDndActive(context)
            val isNap = NightModeStorage.getNapEndMillis(context) > System.currentTimeMillis()
            views.setTextViewText(R.id.compact_btn_dnd, if (isDnd) "DND ON" else "DND")
            views.setTextViewText(R.id.compact_btn_nap, if (isNap) "Stop Nap" else "20m Nap")
            views.setOnClickPendingIntent(R.id.compact_btn_dnd, dndPi)
            views.setOnClickPendingIntent(R.id.compact_btn_nap, napPi)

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
            val isWeekend = todayIso == 6 || todayIso == 7

            val bedEnabled = NightModeStorage.isEnabled(context)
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

            // 1. If Exams profile is active and there is an upcoming exam, show it
            val nextExam = if (NightModeStorage.isExamsProfileActive(context)) {
                NightModeStorage.getExams(context)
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
            } else null

            if (nextExam != null) {
                val (exam, startMs) = nextExam
                val timeStr = String.format(Locale.getDefault(), "%02d:%02d", exam.hour, exam.minute)
                val diffMin = ((startMs - nowMs) / 60_000L).coerceAtLeast(0L)
                val badge = when {
                    diffMin == 0L -> "NOW"
                    diffMin < 60L -> "IN ${diffMin}M"
                    diffMin < 1440L -> "IN ${diffMin / 60}H"
                    else -> "IN ${diffMin / 1440}D"
                }
                views.setTextViewText(R.id.compact_badge, "EXAM $badge")
                views.setTextViewText(R.id.compact_title, exam.title)
                views.setTextViewText(R.id.compact_time, "${exam.date.takeLast(5)}  $timeStr")
                views.setTextViewText(R.id.compact_meta, exam.slot.ifBlank { "Exam" })
                manager.updateAppWidget(widgetId, views)
                return
            }

            // 2. Follow the exact same 4-mode time-aware schedule as the primary widget
            when {
                // Weekend -> daily sarcastic weekend quote + bedtime
                isWeekend -> {
                    views.setTextViewText(R.id.compact_badge, "WEEKEND")
                    views.setTextViewText(R.id.compact_title, HypnosWidgetProvider.dailyWeekendQuote(cal))
                    views.setTextViewText(R.id.compact_time, if (bedEnabled) "Bed $bedStr" else "Rest Day")
                    views.setTextViewText(R.id.compact_meta, if (bedEnabled) "Wake $wakeStr" else "Weekend mode")
                }

                // Weekday 16:30 to 17:00 -> daily sarcastic "go home & relax" quote
                nowMin in 990 until 1020 -> {
                    views.setTextViewText(R.id.compact_badge, "DONE")
                    views.setTextViewText(R.id.compact_title, HypnosWidgetProvider.dailyAfterUniQuote(cal))
                    views.setTextViewText(R.id.compact_time, "16:30 Wrap")
                    views.setTextViewText(R.id.compact_meta, "Bedtime $bedStr")
                }

                // Weekday 17:00 to 08:00 -> Bedtime & Wake-Up schedule
                nowMin >= 1020 || nowMin < 480 -> {
                    if (NightModeStorage.isDndActive(context)) {
                        views.setTextViewText(R.id.compact_badge, "DND")
                        views.setTextViewText(R.id.compact_title, "Bedtime DND Active")
                        views.setTextViewText(R.id.compact_time, "Wake $wakeStr")
                        views.setTextViewText(R.id.compact_meta, "Sleep guardian on")
                    } else if (bedEnabled) {
                        views.setTextViewText(R.id.compact_badge, "BEDTIME")
                        views.setTextViewText(R.id.compact_title, "Bedtime Schedule")
                        views.setTextViewText(R.id.compact_time, bedStr)
                        views.setTextViewText(R.id.compact_meta, "Wake $wakeStr")
                    } else {
                        views.setTextViewText(R.id.compact_badge, "OFF")
                        views.setTextViewText(R.id.compact_title, "Bedtime Off")
                        views.setTextViewText(R.id.compact_time, "--:--")
                        views.setTextViewText(R.id.compact_meta, "Tap to arm")
                    }
                }

                // Weekday 08:00 to 16:30 -> University classes
                else -> {
                    if (NightModeStorage.isExamWeekPause(context)) {
                        views.setTextViewText(R.id.compact_badge, "EXAMS")
                        views.setTextViewText(R.id.compact_title, "Exam Week Mode")
                        views.setTextViewText(R.id.compact_time, "Paused")
                        views.setTextViewText(R.id.compact_meta, "Classes muted")
                    } else {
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
                            views.setTextViewText(R.id.compact_badge, "FREE")
                            views.setTextViewText(R.id.compact_title, "Classes wrapped up")
                            views.setTextViewText(R.id.compact_time, "Until 16:30")
                            views.setTextViewText(R.id.compact_meta, "Bedtime $bedStr")
                        }
                    }
                }
            }

            manager.updateAppWidget(widgetId, views)
        }
    }
}
