package com.hj.hypnos

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.view.View
import android.widget.RemoteViews
import java.util.Calendar
import java.util.Locale

class HypnosTimelineWidgetProvider : AppWidgetProvider() {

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
                ComponentName(context, HypnosTimelineWidgetProvider::class.java)
            )
            for (id in ids) {
                updateWidget(context, manager, id)
            }
        }

        private data class TimelineRow(
            val time: String,
            val title: String,
            val badge: String
        )

        private fun updateWidget(
            context: Context,
            manager: AppWidgetManager,
            widgetId: Int
        ) {
            val views = RemoteViews(context.packageName, R.layout.hypnos_widget_timeline)

            val launchIntent = Intent(context, MainActivity::class.java)
            val launchPi = PendingIntent.getActivity(
                context,
                8003,
                launchIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.timeline_widget_root, launchPi)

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

            views.setTextViewText(
                R.id.timeline_header_status,
                when {
                    NightModeStorage.isDndActive(context) -> "DND Active"
                    NightModeStorage.isExamWeekPause(context) -> "Exam Week"
                    bedEnabled -> "Bed $bedStr"
                    else -> "Bed Off"
                }
            )

            // 1. If Exams profile is active with upcoming exams, show upcoming exam timeline
            val upcomingExams = if (NightModeStorage.isExamsProfileActive(context)) {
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
                    .sortedBy { it.second }
            } else emptyList()

            if (upcomingExams.isNotEmpty()) {
                views.setTextViewText(R.id.timeline_header_title, "HYPNOS  •  EXAMS")
                val rows = upcomingExams.take(3).map { (exam, _) ->
                    val timeStr = String.format(Locale.getDefault(), "%02d:%02d", exam.hour, exam.minute)
                    val dateShort = exam.date.takeLast(5)
                    TimelineRow("$dateShort $timeStr", exam.title, exam.slot.ifBlank { "Exam" })
                }
                showRows(views, rows, "")
                manager.updateAppWidget(widgetId, views)
                return
            }

            // 2. Follow the exact same 4-mode time-aware schedule as the primary widget
            when {
                isWeekend -> {
                    views.setTextViewText(R.id.timeline_header_title, "HYPNOS  •  WEEKEND")
                    val quote = HypnosWidgetProvider.dailyWeekendQuote(cal)
                    val suffix = if (bedEnabled) "\nBedtime $bedStr  •  Wake $wakeStr" else ""
                    showEmptyMessage(views, "$quote$suffix")
                }

                nowMin in 990 until 1020 -> {
                    views.setTextViewText(R.id.timeline_header_title, "HYPNOS  •  WRAP UP")
                    val quote = HypnosWidgetProvider.dailyAfterUniQuote(cal)
                    showEmptyMessage(views, "$quote\nUni ended at 16:30  •  Bedtime $bedStr")
                }

                nowMin >= 1020 || nowMin < 480 -> {
                    views.setTextViewText(R.id.timeline_header_title, "HYPNOS  •  NIGHT")
                    val msg = when {
                        NightModeStorage.isDndActive(context) ->
                            "Bedtime DND Active\nWake-up puzzle alarm armed for $wakeStr"
                        bedEnabled ->
                            "Bedtime starts at $bedStr\nWake-up alarm set for $wakeStr"
                        else ->
                            "Bedtime Schedule Off\nTap Hypnos to arm your sleep window"
                    }
                    showEmptyMessage(views, msg)
                }

                else -> {
                    views.setTextViewText(R.id.timeline_header_title, "HYPNOS  •  TODAY")
                    if (NightModeStorage.isExamWeekPause(context)) {
                        showEmptyMessage(views, "Exam Week Mode\nClass notifications are paused.")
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
                            .filter { item ->
                                val endMin = item.effectiveEndHour(todayKey) * 60 + item.effectiveEndMinute(todayKey)
                                endMin > nowMin
                            }
                            .sortedBy { it.effectiveHour(todayKey) * 60 + it.effectiveMinute(todayKey) }

                        val rows = todayClasses.take(3).map { c ->
                            val timeStr = String.format(
                                Locale.getDefault(),
                                "%02d:%02d",
                                c.effectiveHour(todayKey),
                                c.effectiveMinute(todayKey)
                            )
                            val room = c.effectiveRoom(todayKey).ifBlank { "TBA" }
                            TimelineRow(timeStr, c.title, room)
                        }
                        showRows(
                            views,
                            rows,
                            "Classes wrapped up\nFree until 16:30  •  Bedtime $bedStr"
                        )
                    }
                }
            }

            manager.updateAppWidget(widgetId, views)
        }

        private fun showEmptyMessage(views: RemoteViews, message: String) {
            views.setTextViewText(R.id.timeline_empty, message)
            views.setViewVisibility(R.id.timeline_empty, View.VISIBLE)
            views.setViewVisibility(R.id.timeline_row_1, View.GONE)
            views.setViewVisibility(R.id.timeline_row_2, View.GONE)
            views.setViewVisibility(R.id.timeline_row_3, View.GONE)
        }

        private fun showRows(views: RemoteViews, rows: List<TimelineRow>, emptyFallback: String) {
            if (rows.isEmpty()) {
                showEmptyMessage(views, emptyFallback)
                return
            }
            views.setViewVisibility(R.id.timeline_empty, View.GONE)
            bindRow(views, rows.getOrNull(0), R.id.timeline_row_1, R.id.timeline_time_1, R.id.timeline_title_1, R.id.timeline_badge_1)
            bindRow(views, rows.getOrNull(1), R.id.timeline_row_2, R.id.timeline_time_2, R.id.timeline_title_2, R.id.timeline_badge_2)
            bindRow(views, rows.getOrNull(2), R.id.timeline_row_3, R.id.timeline_time_3, R.id.timeline_title_3, R.id.timeline_badge_3)
        }

        private fun bindRow(
            views: RemoteViews,
            row: TimelineRow?,
            containerId: Int,
            timeId: Int,
            titleId: Int,
            badgeId: Int
        ) {
            if (row == null) {
                views.setViewVisibility(containerId, View.GONE)
                return
            }
            views.setViewVisibility(containerId, View.VISIBLE)
            views.setTextViewText(timeId, row.time)
            views.setTextViewText(titleId, row.title)
            views.setTextViewText(badgeId, row.badge)
        }
    }
}
