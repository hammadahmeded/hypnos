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
import java.util.Random

class HypnosWidgetProvider : AppWidgetProvider() {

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
        private val AFTER_UNI_QUOTES = listOf(
            "Uni is done. Go home, drop the bag, and stop pretending to be productive.",
            "Survived another day. Go home and relax before your brain files a complaint.",
            "Classes are over. Walk out like you actually understood the last lecture.",
            "Clocked out at 4:30. Go home, eat something real, and recover.",
            "Campus survived you. Go home and recharge for tomorrow's chaos.",
            "That's a wrap. Head home — staring at the corridor won't boost your GPA.",
            "Done for the day. Go home, collapse on the bed, and earn your rest.",
            "Lectures finished. Leave campus before someone assigns a surprise quiz.",
            "4:30 hit. Escape now and let tomorrow's version of you worry about labs.",
            "You made it through the timetable. Go home and touch some peace."
        )

        private val WEEKEND_QUOTES = listOf(
            "It's the weekend. Do not ruin it by checking your GPA at 2 AM.",
            "No lectures today. Rest hard — Monday 8:30 AM is already plotting.",
            "Weekend mode: sleep like you don't owe three assignments.",
            "Zero classes today. Take the win and stay off campus.",
            "Enjoy the weekend. Your alarm puzzle is patiently waiting for Monday.",
            "No 8:30 AM rush today. Recover now, suffer professionally on Monday.",
            "Weekend rule #1: relax first, panic about deadlines Sunday night.",
            "Campus is closed and so is your stress department. Breathe.",
            "Two days of freedom. Don't waste both scrolling in bed.",
            "Weekend unlocked. Recharge your sleep debt before the week resets."
        )

        internal fun dailyAfterUniQuote(cal: Calendar): String =
            dailyQuote(AFTER_UNI_QUOTES, cal, salt = 31L)

        internal fun dailyWeekendQuote(cal: Calendar): String =
            dailyQuote(WEEKEND_QUOTES, cal, salt = 77L)

        private fun dailyQuote(pool: List<String>, cal: Calendar, salt: Long): String {
            val daySeed = cal.get(Calendar.YEAR) * 1000L + cal.get(Calendar.DAY_OF_YEAR) + salt
            val shuffled = pool.toMutableList()
            val rng = Random(daySeed)
            for (i in shuffled.size - 1 downTo 1) {
                val j = rng.nextInt(i + 1)
                val tmp = shuffled[i]
                shuffled[i] = shuffled[j]
                shuffled[j] = tmp
            }
            return shuffled[0]
        }

        fun updateAll(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(
                ComponentName(context, HypnosWidgetProvider::class.java)
            )
            for (id in ids) {
                updateWidget(context, manager, id)
            }
            HypnosCompactWidgetProvider.updateAll(context)
            HypnosTimelineWidgetProvider.updateAll(context)
        }

        private fun updateWidget(
            context: Context,
            manager: AppWidgetManager,
            widgetId: Int
        ) {
            val views = RemoteViews(context.packageName, R.layout.hypnos_widget)
            val palette = WidgetThemeHelper.resolve(context)
            views.setInt(R.id.widget_root, "setBackgroundResource", palette.backgroundRes)
            views.setTextColor(R.id.widget_brand, palette.accentColor)
            views.setTextColor(R.id.widget_bedtime_status, palette.secondaryColor)
            views.setInt(R.id.widget_btn_dnd, "setBackgroundResource", palette.accentPillRes)
            views.setTextColor(R.id.widget_btn_dnd, palette.accentColor)

            val launchIntent = Intent(context, MainActivity::class.java)
            val launchPi = PendingIntent.getActivity(
                context,
                8001,
                launchIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.widget_root, launchPi)

            val dndPi = PendingIntent.getBroadcast(
                context,
                8101,
                Intent(context, NightModeReceiver::class.java).apply {
                    action = NightModeScheduler.ACTION_WIDGET_TOGGLE_DND
                },
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            val dndActive = NightModeStorage.isDndActive(context)
            views.setTextViewText(R.id.widget_btn_dnd, if (dndActive) "DND ON" else "DND")
            views.setOnClickPendingIntent(R.id.widget_btn_dnd, dndPi)

            val cal = Calendar.getInstance()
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

            val topRightStatus = when {
                NightModeStorage.isDndActive(context) -> "DND Active"
                NightModeStorage.isExamWeekPause(context) -> "Exam Week"
                bedEnabled -> "Bedtime $bedStr"
                else -> "Bedtime Off"
            }
            views.setTextViewText(R.id.widget_bedtime_status, topRightStatus)

            when {
                // 1. Weekends: Saturday morning through Sunday night -> 1 tough/sarcastic quote per day
                isWeekend -> {
                    val quote = dailyQuote(WEEKEND_QUOTES, cal, salt = 77L)
                    views.setTextViewText(R.id.widget_class_title, quote)
                    views.setTextViewText(
                        R.id.widget_class_meta,
                        if (bedEnabled) "Weekend  •  Bedtime $bedStr  •  Wake $wakeStr" else "Weekend mode"
                    )
                }

                // 2. Weekday 16:30 to 17:00 -> 1 tough/sarcastic "go home and relax" quote per day
                nowMin in 990 until 1020 -> {
                    val quote = dailyQuote(AFTER_UNI_QUOTES, cal, salt = 31L)
                    views.setTextViewText(R.id.widget_class_title, quote)
                    views.setTextViewText(
                        R.id.widget_class_meta,
                        "Uni ended at 16:30  •  Bedtime at $bedStr"
                    )
                }

                // 3. Weekday 17:00 to next morning 08:00 -> Bedtime schedule
                nowMin >= 1020 || nowMin < 480 -> {
                    if (NightModeStorage.isDndActive(context)) {
                        views.setTextViewText(R.id.widget_class_title, "Bedtime DND Active")
                        views.setTextViewText(R.id.widget_class_meta, "Wake-up alarm at $wakeStr")
                    } else if (bedEnabled) {
                        views.setTextViewText(R.id.widget_class_title, "Bedtime at $bedStr")
                        views.setTextViewText(R.id.widget_class_meta, "Wake-up at $wakeStr")
                    } else {
                        views.setTextViewText(R.id.widget_class_title, "Bedtime Schedule Off")
                        views.setTextViewText(R.id.widget_class_meta, "Tap Hypnos to arm bedtime")
                    }
                }

                // 4. Weekday 08:00 to 16:30 -> University hours (upcoming / ongoing classes)
                else -> {
                    if (NightModeStorage.isExamWeekPause(context)) {
                        views.setTextViewText(R.id.widget_class_title, "Exam Week Mode")
                        views.setTextViewText(R.id.widget_class_meta, "Class notifications paused")
                    } else {
                        val todayKey = String.format(
                            Locale.US,
                            "%04d-%02d-%02d",
                            cal.get(Calendar.YEAR),
                            cal.get(Calendar.MONTH) + 1,
                            cal.get(Calendar.DAY_OF_MONTH)
                        )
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
                            val endText = String.format(
                                Locale.getDefault(),
                                "%02d:%02d",
                                ongoing.effectiveEndHour(todayKey),
                                ongoing.effectiveEndMinute(todayKey)
                            )
                            val roomText = ongoing.effectiveRoom(todayKey).ifBlank { "TBA" }
                            views.setTextViewText(R.id.widget_class_title, "Now: ${ongoing.title}")
                            views.setTextViewText(R.id.widget_class_meta, "Until $endText  •  Room $roomText")
                        } else if (upcoming != null) {
                            val startText = String.format(
                                Locale.getDefault(),
                                "%02d:%02d",
                                upcoming.effectiveHour(todayKey),
                                upcoming.effectiveMinute(todayKey)
                            )
                            val endText = String.format(
                                Locale.getDefault(),
                                "%02d:%02d",
                                upcoming.effectiveEndHour(todayKey),
                                upcoming.effectiveEndMinute(todayKey)
                            )
                            val roomText = upcoming.effectiveRoom(todayKey).ifBlank { "TBA" }
                            views.setTextViewText(R.id.widget_class_title, upcoming.title)
                            views.setTextViewText(R.id.widget_class_meta, "$startText–$endText  •  Room $roomText")
                        } else {
                            views.setTextViewText(R.id.widget_class_title, "Classes wrapped up")
                            views.setTextViewText(R.id.widget_class_meta, "Free until 16:30  •  Bedtime $bedStr")
                        }
                    }
                }
            }

            manager.updateAppWidget(widgetId, views)
        }
    }
}
