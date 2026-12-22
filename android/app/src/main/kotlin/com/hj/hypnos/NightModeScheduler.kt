package com.hj.hypnos

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import java.util.Calendar

object NightModeScheduler {
    const val ACTION_PRE_BEDTIME = "com.hj.hypnos.ACTION_PRE_BEDTIME"
    const val ACTION_START_DND = "com.hj.hypnos.ACTION_START_DND"
    const val ACTION_DELAY_10_MIN = "com.hj.hypnos.ACTION_DELAY_10_MIN"
    const val ACTION_START_NOW = "com.hj.hypnos.ACTION_START_NOW"
    const val ACTION_SKIP_TONIGHT = "com.hj.hypnos.ACTION_SKIP_TONIGHT"
    const val ACTION_WAKE_ALARM = "com.hj.hypnos.ACTION_WAKE_ALARM"
    const val ACTION_CLASS_PRE = "com.hj.hypnos.ACTION_CLASS_PRE"
    const val ACTION_CLASS_START = "com.hj.hypnos.ACTION_CLASS_START"
    const val ACTION_CLASS_END = "com.hj.hypnos.ACTION_CLASS_END"
    const val ACTION_WAKE_CHECK_PROMPT = "com.hj.hypnos.ACTION_WAKE_CHECK_PROMPT"
    const val ACTION_WAKE_CHECK_CONFIRM = "com.hj.hypnos.ACTION_WAKE_CHECK_CONFIRM"
    const val ACTION_WAKE_CHECK_RESTART = "com.hj.hypnos.ACTION_WAKE_CHECK_RESTART"
    const val ACTION_NAP_ALARM = "com.hj.hypnos.ACTION_NAP_ALARM"
    const val ACTION_EXAM_AUTO_SWITCH = "com.hj.hypnos.ACTION_EXAM_AUTO_SWITCH"
    const val ACTION_WIDGET_TOGGLE_DND = "com.hj.hypnos.ACTION_WIDGET_TOGGLE_DND"
    const val ACTION_WIDGET_TOGGLE_NAP = "com.hj.hypnos.ACTION_WIDGET_TOGGLE_NAP"
    const val ACTION_WIDGET_TIMELINE_PREV = "com.hj.hypnos.ACTION_WIDGET_TIMELINE_PREV"
    const val ACTION_WIDGET_TIMELINE_NEXT = "com.hj.hypnos.ACTION_WIDGET_TIMELINE_NEXT"
    const val ACTION_WIDGET_TIMELINE_TODAY = "com.hj.hypnos.ACTION_WIDGET_TIMELINE_TODAY"

    const val EXTRA_CLASS_TITLE = "class_title"
    const val EXTRA_CLASS_ROOM = "class_room"
    const val EXTRA_NOTIF_ID = "notif_id"
    const val EXTRA_EXAM_DATE = "exam_date"

    private const val REQ_PRE_BEDTIME = 1001
    private const val REQ_START_DND = 1002
    private const val REQ_WAKE_ALARM = 1003
    private const val REQ_WAKE_CHECK_PROMPT = 1004
    private const val REQ_WAKE_CHECK_RESTART = 1005
    private const val REQ_NAP_ALARM = 1006
    private const val REQ_EXAM_AUTO_SWITCH = 1007

    private data class DaySchedule(val bedHour: Int, val bedMinute: Int, val wakeHour: Int, val wakeMinute: Int)

    private fun scheduleForIsoDay(context: Context, isoDay: Int): DaySchedule? {
        if (NightModeStorage.isWeekendEnabled(context)) {
            val weekendDays = NightModeStorage.getWeekendDays(context)
            if (weekendDays.contains(isoDay)) {
                return DaySchedule(
                    NightModeStorage.getWeekendBedHour(context),
                    NightModeStorage.getWeekendBedMinute(context),
                    NightModeStorage.getWeekendWakeHour(context),
                    NightModeStorage.getWeekendWakeMinute(context)
                )
            }
        }
        val activeDays = NightModeStorage.getActiveDays(context)
        if (activeDays.contains(isoDay)) {
            return DaySchedule(
                NightModeStorage.getBedHour(context),
                NightModeStorage.getBedMinute(context),
                NightModeStorage.getWakeHour(context),
                NightModeStorage.getWakeMinute(context)
            )
        }
        return null
    }

    fun rescheduleAll(context: Context, startFromOffsetDays: Int = 0) {
        cancelAll(context)
        if (!NightModeStorage.isEnabled(context)) return

        val nextBedtimeMillis = getNextBedtimeMillis(context, startFromOffsetDays)
        if (nextBedtimeMillis != null) {
            scheduleExact(context, nextBedtimeMillis, ACTION_START_DND, REQ_START_DND, isAlarmClock = false)

            val preBedtimeMillis = nextBedtimeMillis - 15 * 60 * 1000L
            if (preBedtimeMillis > System.currentTimeMillis()) {
                scheduleExact(context, preBedtimeMillis, ACTION_PRE_BEDTIME, REQ_PRE_BEDTIME, isAlarmClock = false)
            }
        }

        val nextWakeMillis = getNextWakeMillis(context, startFromOffsetDays)
        if (nextWakeMillis != null) {
            scheduleExact(context, nextWakeMillis, ACTION_WAKE_ALARM, REQ_WAKE_ALARM, isAlarmClock = true)
        }
        rescheduleClasses(context)
        scheduleExamAutoSwitch(context)
    }

    /**
     * Schedules an automatic switch from regular Classes to the Exams profile
     * on the night before the first upcoming exam, 1 hour before bedtime.
     */
    fun scheduleExamAutoSwitch(context: Context) {
        val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val cancelIntent = Intent(context, NightModeReceiver::class.java).apply {
            action = ACTION_EXAM_AUTO_SWITCH
        }
        val existingPi = PendingIntent.getBroadcast(
            context,
            REQ_EXAM_AUTO_SWITCH,
            cancelIntent,
            PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE
        )
        if (existingPi != null) {
            am.cancel(existingPi)
            existingPi.cancel()
        }

        val nowMs = System.currentTimeMillis()
        val exams = NightModeStorage.getExams(context)
        if (exams.isEmpty()) return

        val firstUpcoming = exams.mapNotNull { exam ->
            val parts = exam.date.split("-")
            if (parts.size != 3) return@mapNotNull null
            val y = parts[0].toIntOrNull() ?: return@mapNotNull null
            val m = parts[1].toIntOrNull() ?: return@mapNotNull null
            val d = parts[2].toIntOrNull() ?: return@mapNotNull null
            val startCal = Calendar.getInstance().apply {
                set(y, m - 1, d, exam.hour, exam.minute, 0)
                set(Calendar.MILLISECOND, 0)
            }
            val endMs = startCal.timeInMillis + exam.durationMinutes * 60_000L
            if (endMs > nowMs) Pair(exam, startCal) else null
        }.minByOrNull { it.second.timeInMillis } ?: return

        val (firstExam, examStartCal) = firstUpcoming
        if (NightModeStorage.getLastAutoSwitchExamDate(context) == firstExam.date) {
            return
        }

        // Determine bedtime on the night before the first exam
        val prevDayCal = (examStartCal.clone() as Calendar).apply {
            add(Calendar.DAY_OF_YEAR, -1)
        }
        val prevIsoDay = when (prevDayCal.get(Calendar.DAY_OF_WEEK)) {
            Calendar.MONDAY -> 1
            Calendar.TUESDAY -> 2
            Calendar.WEDNESDAY -> 3
            Calendar.THURSDAY -> 4
            Calendar.FRIDAY -> 5
            Calendar.SATURDAY -> 6
            else -> 7
        }
        val daySched = scheduleForIsoDay(context, prevIsoDay)
        val bedH = daySched?.bedHour ?: NightModeStorage.getBedHour(context)
        val bedM = daySched?.bedMinute ?: NightModeStorage.getBedMinute(context)

        // If bedtime is after midnight (00:00..05:59), that bedtime belongs to
        // the early morning of the exam date itself; otherwise it's the evening before.
        val bedCal = if (bedH < 6) {
            (examStartCal.clone() as Calendar).apply {
                set(Calendar.HOUR_OF_DAY, bedH)
                set(Calendar.MINUTE, bedM)
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
            }
        } else {
            (prevDayCal.clone() as Calendar).apply {
                set(Calendar.HOUR_OF_DAY, bedH)
                set(Calendar.MINUTE, bedM)
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
            }
        }

        // 1 hour before bedtime
        val triggerMillis = bedCal.timeInMillis - 60 * 60 * 1000L
        if (triggerMillis <= nowMs) return

        val timeText = String.format(
            java.util.Locale.getDefault(),
            "%02d:%02d",
            firstExam.hour,
            firstExam.minute
        )
        val intent = Intent(context, NightModeReceiver::class.java).apply {
            action = ACTION_EXAM_AUTO_SWITCH
            putExtra(EXTRA_CLASS_TITLE, firstExam.title)
            putExtra(EXTRA_CLASS_ROOM, timeText)
            putExtra(EXTRA_EXAM_DATE, firstExam.date)
        }
        val pi = PendingIntent.getBroadcast(
            context,
            REQ_EXAM_AUTO_SWITCH,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && am.canScheduleExactAlarms()) {
                am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerMillis, pi)
            } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerMillis, pi)
            } else {
                am.setExact(AlarmManager.RTC_WAKEUP, triggerMillis, pi)
            }
        } catch (_: SecurityException) {
            am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerMillis, pi)
        }
    }

    fun rescheduleClasses(context: Context) {
        val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager

        // Cancel previously scheduled class reminders
        for (reqCode in NightModeStorage.getSavedClassRequestCodes(context)) {
            for (action in listOf(ACTION_CLASS_PRE, ACTION_CLASS_START, ACTION_CLASS_END)) {
                val intent = Intent(context, NightModeReceiver::class.java).apply {
                    this.action = action
                }
                val pi = PendingIntent.getBroadcast(
                    context,
                    reqCode,
                    intent,
                    PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE
                )
                if (pi != null) {
                    am.cancel(pi)
                    pi.cancel()
                }
            }
        }

        // If Exam Week Pause or Exams profile is active, do not schedule regular class reminders
        if (NightModeStorage.isExamWeekPause(context) || NightModeStorage.isExamsProfileActive(context)) {
            NightModeStorage.saveClassRequestCodes(context, emptySet())
            return
        }

        val classes = NightModeStorage.getClasses(context)
        val newCodes = mutableSetOf<Int>()
        val now = System.currentTimeMillis()
        val muteUntil = NightModeStorage.getMuteClassesUntilMillis(context)
        val effectiveNow = if (muteUntil > now) muteUntil else now

        val leadMinutes = NightModeStorage.getClassLeadMinutes(context)
        val autoClassDnd = NightModeStorage.isAutoClassDnd(context)

        classes.forEachIndexed { index, item ->
            if (!item.enabled) return@forEachIndexed
            if (item.specificDate == null && item.days.isEmpty()) return@forEachIndexed

            val baseCode = 6000 + index * 3
            val preCode = baseCode
            val startCode = baseCode + 1
            val endCode = baseCode + 2

            val nextStartInfo = findNextClassOccurrenceForItem(item, useEndTime = false, offsetMinutes = 0, now = effectiveNow)
            if (nextStartInfo != null) {
                scheduleClassExact(context, am, nextStartInfo.first, ACTION_CLASS_START, startCode, item.title, nextStartInfo.second, 7000 + index * 2 + 1)
                newCodes.add(startCode)
            }

            val nextPreInfo = findNextClassOccurrenceForItem(item, useEndTime = false, offsetMinutes = -leadMinutes, now = effectiveNow)
            if (nextPreInfo != null) {
                scheduleClassExact(context, am, nextPreInfo.first, ACTION_CLASS_PRE, preCode, item.title, nextPreInfo.second, 7000 + index * 2)
                newCodes.add(preCode)
            }

            if (autoClassDnd) {
                val nextEndInfo = findNextClassOccurrenceForItem(item, useEndTime = true, offsetMinutes = 0, now = effectiveNow)
                if (nextEndInfo != null) {
                    scheduleClassExact(context, am, nextEndInfo.first, ACTION_CLASS_END, endCode, item.title, nextEndInfo.second, 7000 + index * 2 + 1)
                    newCodes.add(endCode)
                }
            }
        }

        NightModeStorage.saveClassRequestCodes(context, newCodes)
    }

    private fun scheduleClassExact(
        context: Context,
        am: AlarmManager,
        triggerAtMillis: Long,
        action: String,
        requestCode: Int,
        title: String,
        room: String,
        notifId: Int
    ) {
        val intent = Intent(context, NightModeReceiver::class.java).apply {
            this.action = action
            putExtra(EXTRA_CLASS_TITLE, title)
            putExtra(EXTRA_CLASS_ROOM, room)
            putExtra(EXTRA_NOTIF_ID, notifId)
        }
        val pi = PendingIntent.getBroadcast(
            context,
            requestCode,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && !am.canScheduleExactAlarms()) {
            am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMillis, pi)
        } else {
            am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMillis, pi)
        }
    }

    private fun dateKeyForCal(cal: Calendar): String {
        val y = cal.get(Calendar.YEAR)
        val m = cal.get(Calendar.MONTH) + 1
        val d = cal.get(Calendar.DAY_OF_MONTH)
        return String.format(java.util.Locale.US, "%04d-%02d-%02d", y, m, d)
    }

    private fun findNextClassOccurrenceForItem(
        item: NightModeStorage.ClassReminderData,
        useEndTime: Boolean,
        offsetMinutes: Int,
        now: Long
    ): Pair<Long, String>? {
        // One-off Makeup class for a specific date (today or future)
        val specific = item.specificDate
        if (specific != null) {
            val parts = specific.split("-")
            if (parts.size != 3) return null
            val y = parts[0].toIntOrNull() ?: return null
            val m = parts[1].toIntOrNull() ?: return null
            val d = parts[2].toIntOrNull() ?: return null
            val cal = Calendar.getInstance().apply {
                set(Calendar.YEAR, y)
                set(Calendar.MONTH, m - 1)
                set(Calendar.DAY_OF_MONTH, d)
                set(Calendar.HOUR_OF_DAY, if (useEndTime) item.endHour else item.hour)
                set(Calendar.MINUTE, if (useEndTime) item.endMinute else item.minute)
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
                add(Calendar.MINUTE, offsetMinutes)
            }
            return if (cal.timeInMillis > now) Pair(cal.timeInMillis, item.room) else null
        }

        // Recurring weekly class (respecting cancelledDate and overrideDate)
        for (offset in 0..7) {
            val cal = Calendar.getInstance().apply {
                add(Calendar.DAY_OF_YEAR, offset)
            }
            val isoDay = calendarToIsoDay(cal.get(Calendar.DAY_OF_WEEK))
            if (!item.days.contains(isoDay)) continue

            val dKey = dateKeyForCal(cal)
            if (item.cancelledDate == dKey) continue

            val h = if (useEndTime) item.effectiveEndHour(dKey) else item.effectiveHour(dKey)
            val m = if (useEndTime) item.effectiveEndMinute(dKey) else item.effectiveMinute(dKey)
            val room = item.effectiveRoom(dKey)
            cal.set(Calendar.HOUR_OF_DAY, h)
            cal.set(Calendar.MINUTE, m)
            cal.set(Calendar.SECOND, 0)
            cal.set(Calendar.MILLISECOND, 0)
            cal.add(Calendar.MINUTE, offsetMinutes)
            if (cal.timeInMillis > now) {
                return Pair(cal.timeInMillis, room)
            }
        }
        return null
    }

    fun delayBedtimeBy10MinutesToday(context: Context): Long {
        val now = System.currentTimeMillis()
        val cal = Calendar.getInstance()
        val isoDay = calendarToIsoDay(cal.get(Calendar.DAY_OF_WEEK))
        val daySched = scheduleForIsoDay(context, isoDay)
        val bedHour = daySched?.bedHour ?: NightModeStorage.getBedHour(context)
        val bedMinute = daySched?.bedMinute ?: NightModeStorage.getBedMinute(context)

        val todayBedCal = Calendar.getInstance().apply {
            set(Calendar.HOUR_OF_DAY, bedHour)
            set(Calendar.MINUTE, bedMinute)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }

        val baseMillis = maxOf(todayBedCal.timeInMillis, now)
        val delayedMillis = baseMillis + 10 * 60 * 1000L

        cancelAction(context, ACTION_START_DND, REQ_START_DND)
        scheduleExact(context, delayedMillis, ACTION_START_DND, REQ_START_DND, isAlarmClock = false)
        NightModeStorage.setDelayedUntilMillis(context, delayedMillis)

        return delayedMillis
    }

    fun skipTonight(context: Context) {
        val tomorrow = Calendar.getInstance().apply {
            add(Calendar.DAY_OF_YEAR, 1)
            set(Calendar.HOUR_OF_DAY, 12)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 0)
        }.timeInMillis
        NightModeStorage.setSkipUntilMillis(context, tomorrow)
        NightModeStorage.setDelayedUntilMillis(context, 0L)
        NightModeStorage.appendHistory(context, "skipped")
        rescheduleAll(context, startFromOffsetDays = 1)
    }

    fun cancelAll(context: Context) {
        cancelAction(context, ACTION_PRE_BEDTIME, REQ_PRE_BEDTIME)
        cancelAction(context, ACTION_START_DND, REQ_START_DND)
        cancelAction(context, ACTION_WAKE_ALARM, REQ_WAKE_ALARM)
    }

    fun scheduleWakeUpCheck(context: Context) {
        cancelWakeUpCheck(context)
        val triggerAt = System.currentTimeMillis() + 5 * 60 * 1000L
        scheduleExact(context, triggerAt, ACTION_WAKE_CHECK_PROMPT, REQ_WAKE_CHECK_PROMPT, isAlarmClock = false)
    }

    fun scheduleWakeCheckRestart(context: Context) {
        val triggerAt = System.currentTimeMillis() + 60 * 1000L
        scheduleExact(context, triggerAt, ACTION_WAKE_CHECK_RESTART, REQ_WAKE_CHECK_RESTART, isAlarmClock = true)
    }

    fun cancelWakeUpCheck(context: Context) {
        cancelAction(context, ACTION_WAKE_CHECK_PROMPT, REQ_WAKE_CHECK_PROMPT)
        cancelAction(context, ACTION_WAKE_CHECK_RESTART, REQ_WAKE_CHECK_RESTART)
    }

    fun startPowerNap(context: Context, durationMinutes: Int) {
        val triggerAt = System.currentTimeMillis() + durationMinutes.coerceIn(1, 240) * 60 * 1000L
        NightModeStorage.setNapEndMillis(context, triggerAt)
        DndController.enableClassDnd(context)
        scheduleExact(context, triggerAt, ACTION_NAP_ALARM, REQ_NAP_ALARM, isAlarmClock = true)
    }

    fun cancelPowerNap(context: Context) {
        cancelAction(context, ACTION_NAP_ALARM, REQ_NAP_ALARM)
        NightModeStorage.setNapEndMillis(context, 0L)
        DndController.disableClassDnd(context)
    }

    fun canScheduleExactAlarms(context: Context): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return true
        val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        return am.canScheduleExactAlarms()
    }

    fun getNextBedtimeMillis(context: Context, startFromOffsetDays: Int = 0): Long? {
        if (!NightModeStorage.isEnabled(context)) return null
        val now = System.currentTimeMillis()
        val skipUntil = NightModeStorage.getSkipUntilMillis(context)
        val delayed = NightModeStorage.getDelayedUntilMillis(context)
        if (delayed > now && startFromOffsetDays == 0) {
            return delayed
        }

        for (offset in startFromOffsetDays..7) {
            val cal = Calendar.getInstance().apply {
                add(Calendar.DAY_OF_YEAR, offset)
            }
            val isoDay = calendarToIsoDay(cal.get(Calendar.DAY_OF_WEEK))
            val sched = scheduleForIsoDay(context, isoDay) ?: continue
            cal.set(Calendar.HOUR_OF_DAY, sched.bedHour)
            cal.set(Calendar.MINUTE, sched.bedMinute)
            cal.set(Calendar.SECOND, 0)
            cal.set(Calendar.MILLISECOND, 0)

            if (cal.timeInMillis <= now) continue
            if (skipUntil > now && offset == 0) continue
            return cal.timeInMillis
        }
        return null
    }

    fun getNextWakeMillis(context: Context, startFromOffsetDays: Int = 0): Long? {
        if (!NightModeStorage.isEnabled(context)) return null
        val now = System.currentTimeMillis()
        val skipUntil = NightModeStorage.getSkipUntilMillis(context)

        for (offset in startFromOffsetDays..8) {
            val bedCal = Calendar.getInstance().apply {
                add(Calendar.DAY_OF_YEAR, offset)
            }
            val isoDay = calendarToIsoDay(bedCal.get(Calendar.DAY_OF_WEEK))
            val sched = scheduleForIsoDay(context, isoDay) ?: continue

            val bedTotal = sched.bedHour * 60 + sched.bedMinute
            val wakeTotal = sched.wakeHour * 60 + sched.wakeMinute
            val crossesMidnight = wakeTotal <= bedTotal

            val wakeCal = (bedCal.clone() as Calendar).apply {
                if (crossesMidnight) {
                    add(Calendar.DAY_OF_YEAR, 1)
                }
                set(Calendar.HOUR_OF_DAY, sched.wakeHour)
                set(Calendar.MINUTE, sched.wakeMinute)
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
            }

            if (NightModeStorage.isAutoLinkFirstClass(context)) {
                val wakeIsoDay = calendarToIsoDay(wakeCal.get(Calendar.DAY_OF_WEEK))
                val firstClass = NightModeStorage.getClasses(context)
                    .filter { it.enabled && it.days.contains(wakeIsoDay) }
                    .minByOrNull { it.hour * 60 + it.minute }
                if (firstClass != null) {
                    val leadMin = NightModeStorage.getWakeLeadMinutes(context)
                    val classWakeCal = (wakeCal.clone() as Calendar).apply {
                        set(Calendar.HOUR_OF_DAY, firstClass.hour)
                        set(Calendar.MINUTE, firstClass.minute)
                        add(Calendar.MINUTE, -leadMin)
                    }
                    if (classWakeCal.timeInMillis < wakeCal.timeInMillis && classWakeCal.timeInMillis > now) {
                        wakeCal.timeInMillis = classWakeCal.timeInMillis
                    }
                }
            }

            if (wakeCal.timeInMillis <= now) continue
            if (skipUntil > now && offset == 0) continue
            return wakeCal.timeInMillis
        }
        return null
    }

    private fun scheduleExact(
        context: Context,
        triggerAtMillis: Long,
        action: String,
        requestCode: Int,
        isAlarmClock: Boolean
    ) {
        val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val intent = Intent(context, NightModeReceiver::class.java).apply {
            this.action = action
        }
        val pi = PendingIntent.getBroadcast(
            context,
            requestCode,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        if (isAlarmClock) {
            val showIntent = Intent(context, MainActivity::class.java)
            val showPi = PendingIntent.getActivity(
                context,
                requestCode + 100,
                showIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            val info = AlarmManager.AlarmClockInfo(triggerAtMillis, showPi)
            am.setAlarmClock(info, pi)
        } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && !am.canScheduleExactAlarms()) {
            am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMillis, pi)
        } else {
            am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMillis, pi)
        }
    }

    private fun cancelAction(context: Context, action: String, requestCode: Int) {
        val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val intent = Intent(context, NightModeReceiver::class.java).apply {
            this.action = action
        }
        val pi = PendingIntent.getBroadcast(
            context,
            requestCode,
            intent,
            PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE
        )
        if (pi != null) {
            am.cancel(pi)
            pi.cancel()
        }
    }

    private fun calendarToIsoDay(calDay: Int): Int {
        return if (calDay == Calendar.SUNDAY) 7 else calDay - 1
    }
}
