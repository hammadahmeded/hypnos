package com.hj.hypnos

import android.content.Context
import android.content.SharedPreferences
import org.json.JSONArray
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

object NightModeStorage {
    private const val PREFS_NAME = "night_mode_native_prefs"

    private const val KEY_ENABLED = "enabled"
    private const val KEY_BED_HOUR = "bed_hour"
    private const val KEY_BED_MINUTE = "bed_minute"
    private const val KEY_WAKE_HOUR = "wake_hour"
    private const val KEY_WAKE_MINUTE = "wake_minute"
    private const val KEY_ACTIVE_DAYS = "active_days"

    private const val KEY_WEEKEND_ENABLED = "weekend_enabled"
    private const val KEY_WEEKEND_BED_HOUR = "weekend_bed_hour"
    private const val KEY_WEEKEND_BED_MINUTE = "weekend_bed_minute"
    private const val KEY_WEEKEND_WAKE_HOUR = "weekend_wake_hour"
    private const val KEY_WEEKEND_WAKE_MINUTE = "weekend_wake_minute"
    private const val KEY_WEEKEND_DAYS = "weekend_days"

    private const val KEY_ALARM_TONE_URI = "alarm_tone_uri"
    private const val KEY_ALARM_TONE_TITLE = "alarm_tone_title"
    private const val KEY_ALARM_SOUND = "alarm_sound_enabled"
    private const val KEY_ALARM_VIBRATION = "alarm_vibration_enabled"
    private const val KEY_VOLUME_RAMP = "volume_ramp_enabled"
    private const val KEY_ALLOW_REPEAT_CALLERS = "allow_repeat_callers"
    private const val KEY_AUTO_LINK_CLASS = "auto_link_first_class"
    private const val KEY_WAKE_LEAD_MIN = "wake_lead_minutes"
    private const val KEY_ALARM_ANTI_CHEAT = "alarm_anti_cheat"
    private const val KEY_ALLOW_CONVERSATIONS = "allow_priority_conversations"
    private const val KEY_AUTO_CLASS_DND = "auto_class_dnd"
    private const val KEY_CLASS_LEAD_MIN = "class_lead_minutes"
    private const val KEY_CLASS_DND_ACTIVE = "class_dnd_active"
    private const val KEY_WAKE_UP_CHECK = "wake_up_check_enabled"
    private const val KEY_EXAM_WEEK_PAUSE = "exam_week_pause"
    private const val KEY_WIND_DOWN_MEDIA = "wind_down_media_pause"
    private const val KEY_ROOMMATE_SAFE_ALARM = "roommate_safe_alarm"
    private const val KEY_ROOMMATE_SAFE_GRACE_SEC = "roommate_safe_grace_sec"
    private const val KEY_TIMELINE_DAY_OFFSET = "widget_timeline_day_offset"
    private const val KEY_SAVED_MEDIA_VOL = "saved_media_volume"
    private const val KEY_NAP_END_MILLIS = "nap_end_millis"
    private const val KEY_TONIGHT_PICKUPS = "tonight_pickups"
    private const val KEY_TONIGHT_PICKUP_MS = "tonight_pickup_ms"
    private const val KEY_PICKUP_START_MS = "pickup_session_start_ms"
    private const val KEY_MUTE_CLASSES_UNTIL = "mute_classes_until_millis"

    private const val KEY_DND_ACTIVE = "dnd_active"
    private const val KEY_PREV_FILTER = "prev_interruption_filter"
    private const val KEY_DELAYED_UNTIL = "delayed_until_millis"
    private const val KEY_SKIP_UNTIL = "skip_until_millis"
    private const val KEY_ALARM_RINGING = "alarm_ringing"
    private const val KEY_WHITELIST = "whitelist_numbers"
    private const val KEY_TEMP_CALL_BYPASS = "temp_call_bypass"
    private const val KEY_RECENT_CALLS = "recent_incoming_calls"
    private const val KEY_HISTORY = "sleep_history_json"
    private const val KEY_CLASSES = "class_reminders_json"
    private const val KEY_EXAMS = "exams_json"
    private const val KEY_EXAMS_PROFILE_ACTIVE = "exams_profile_active"
    private const val KEY_CLASS_REQ_CODES = "class_req_codes"
    private const val KEY_PENDING_EXAM_SWITCH = "pending_exam_profile_switch"
    private const val KEY_LAST_AUTO_SWITCH_EXAM_DATE = "last_auto_switch_exam_date"
    private const val KEY_THEME_MODE = "theme_mode"
    private const val KEY_ACCENT_THEME = "accent_theme"

    private fun prefs(context: Context): SharedPreferences {
        return context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
    }

    fun isEnabled(context: Context): Boolean = prefs(context).getBoolean(KEY_ENABLED, false)
    fun getBedHour(context: Context): Int = prefs(context).getInt(KEY_BED_HOUR, 23)
    fun getBedMinute(context: Context): Int = prefs(context).getInt(KEY_BED_MINUTE, 0)
    fun getWakeHour(context: Context): Int = prefs(context).getInt(KEY_WAKE_HOUR, 7)
    fun getWakeMinute(context: Context): Int = prefs(context).getInt(KEY_WAKE_MINUTE, 0)

    fun getActiveDays(context: Context): Set<Int> {
        val raw = prefs(context).getStringSet(KEY_ACTIVE_DAYS, null)
            ?: return setOf(1, 2, 3, 4, 5)
        return raw.mapNotNull { it.toIntOrNull() }.toSet()
    }

    fun isWeekendEnabled(context: Context): Boolean =
        prefs(context).getBoolean(KEY_WEEKEND_ENABLED, false)

    fun getWeekendBedHour(context: Context): Int =
        prefs(context).getInt(KEY_WEEKEND_BED_HOUR, 0)

    fun getWeekendBedMinute(context: Context): Int =
        prefs(context).getInt(KEY_WEEKEND_BED_MINUTE, 30)

    fun getWeekendWakeHour(context: Context): Int =
        prefs(context).getInt(KEY_WEEKEND_WAKE_HOUR, 9)

    fun getWeekendWakeMinute(context: Context): Int =
        prefs(context).getInt(KEY_WEEKEND_WAKE_MINUTE, 0)

    fun getWeekendDays(context: Context): Set<Int> {
        val raw = prefs(context).getStringSet(KEY_WEEKEND_DAYS, null)
            ?: return setOf(6, 7)
        return raw.mapNotNull { it.toIntOrNull() }.toSet()
    }

    fun getAlarmToneUri(context: Context): String? =
        prefs(context).getString(KEY_ALARM_TONE_URI, null)

    fun getAlarmToneTitle(context: Context): String =
        prefs(context).getString(KEY_ALARM_TONE_TITLE, "Default Alarm") ?: "Default Alarm"

    fun isAlarmSoundEnabled(context: Context): Boolean =
        prefs(context).getBoolean(KEY_ALARM_SOUND, true)

    fun isAlarmVibrationEnabled(context: Context): Boolean =
        prefs(context).getBoolean(KEY_ALARM_VIBRATION, true)

    fun isVolumeRampEnabled(context: Context): Boolean =
        prefs(context).getBoolean(KEY_VOLUME_RAMP, true)

    fun isAllowRepeatCallers(context: Context): Boolean =
        prefs(context).getBoolean(KEY_ALLOW_REPEAT_CALLERS, true)

    fun isAutoLinkFirstClass(context: Context): Boolean =
        prefs(context).getBoolean(KEY_AUTO_LINK_CLASS, false)

    fun getWakeLeadMinutes(context: Context): Int =
        prefs(context).getInt(KEY_WAKE_LEAD_MIN, 60)

    fun isAlarmAntiCheat(context: Context): Boolean =
        prefs(context).getBoolean(KEY_ALARM_ANTI_CHEAT, true)

    fun isAllowPriorityConversations(context: Context): Boolean =
        prefs(context).getBoolean(KEY_ALLOW_CONVERSATIONS, false)

    fun isAutoClassDnd(context: Context): Boolean =
        prefs(context).getBoolean(KEY_AUTO_CLASS_DND, false)

    fun getClassLeadMinutes(context: Context): Int =
        prefs(context).getInt(KEY_CLASS_LEAD_MIN, 15).coerceIn(1, 60)

    fun isClassDndActive(context: Context): Boolean =
        prefs(context).getBoolean(KEY_CLASS_DND_ACTIVE, false)

    fun setClassDndActive(context: Context, active: Boolean) {
        prefs(context).edit().putBoolean(KEY_CLASS_DND_ACTIVE, active).apply()
    }

    fun isWakeUpCheckEnabled(context: Context): Boolean =
        prefs(context).getBoolean(KEY_WAKE_UP_CHECK, false)

    fun isExamWeekPause(context: Context): Boolean =
        prefs(context).getBoolean(KEY_EXAM_WEEK_PAUSE, false)

    fun isWindDownMediaPause(context: Context): Boolean =
        prefs(context).getBoolean(KEY_WIND_DOWN_MEDIA, false)

    fun getSavedMediaVolume(context: Context): Int =
        prefs(context).getInt(KEY_SAVED_MEDIA_VOL, -1)

    fun setSavedMediaVolume(context: Context, vol: Int) {
        prefs(context).edit().putInt(KEY_SAVED_MEDIA_VOL, vol).apply()
    }

    fun getNapEndMillis(context: Context): Long =
        prefs(context).getLong(KEY_NAP_END_MILLIS, 0L)

    fun setNapEndMillis(context: Context, millis: Long) {
        prefs(context).edit().putLong(KEY_NAP_END_MILLIS, millis).apply()
    }

    fun getTonightPickups(context: Context): Int =
        prefs(context).getInt(KEY_TONIGHT_PICKUPS, 0)

    fun getTonightPickupMinutes(context: Context): Int {
        var totalMs = prefs(context).getLong(KEY_TONIGHT_PICKUP_MS, 0L)
        val openStart = prefs(context).getLong(KEY_PICKUP_START_MS, 0L)
        if (openStart > 0L && isDndActive(context)) {
            totalMs += (System.currentTimeMillis() - openStart).coerceAtLeast(0L)
        }
        return (totalMs / 60_000L).toInt()
    }

    fun recordPickupStart(context: Context) {
        val p = prefs(context)
        val count = p.getInt(KEY_TONIGHT_PICKUPS, 0) + 1
        p.edit()
            .putInt(KEY_TONIGHT_PICKUPS, count)
            .putLong(KEY_PICKUP_START_MS, System.currentTimeMillis())
            .apply()
    }

    fun recordPickupEnd(context: Context) {
        val p = prefs(context)
        val start = p.getLong(KEY_PICKUP_START_MS, 0L)
        if (start <= 0L) return
        val delta = (System.currentTimeMillis() - start).coerceIn(0L, 4 * 60 * 60 * 1000L)
        val total = p.getLong(KEY_TONIGHT_PICKUP_MS, 0L) + delta
        p.edit()
            .putLong(KEY_TONIGHT_PICKUP_MS, total)
            .putLong(KEY_PICKUP_START_MS, 0L)
            .apply()
    }

    fun resetTonightPickups(context: Context) {
        prefs(context).edit()
            .putInt(KEY_TONIGHT_PICKUPS, 0)
            .putLong(KEY_TONIGHT_PICKUP_MS, 0L)
            .putLong(KEY_PICKUP_START_MS, 0L)
            .apply()
    }

    fun getThemeMode(context: Context): String =
        prefs(context).getString(KEY_THEME_MODE, "obsidianLime") ?: "obsidianLime"

    fun getAccentTheme(context: Context): String =
        prefs(context).getString(KEY_ACCENT_THEME, "electricLime") ?: "electricLime"

    fun getMuteClassesUntilMillis(context: Context): Long =
        prefs(context).getLong(KEY_MUTE_CLASSES_UNTIL, 0L)

    fun setMuteClassesUntilMillis(context: Context, millis: Long) {
        prefs(context).edit().putLong(KEY_MUTE_CLASSES_UNTIL, millis).apply()
    }

    fun saveSchedule(
        context: Context,
        enabled: Boolean,
        bedHour: Int,
        bedMinute: Int,
        wakeHour: Int,
        wakeMinute: Int,
        activeDays: List<Int>,
        weekendEnabled: Boolean,
        weekendBedHour: Int,
        weekendBedMinute: Int,
        weekendWakeHour: Int,
        weekendWakeMinute: Int,
        weekendDays: List<Int>,
        alarmToneUri: String?,
        alarmToneTitle: String,
        alarmSoundEnabled: Boolean,
        alarmVibrationEnabled: Boolean,
        volumeRampEnabled: Boolean,
        allowRepeatCallers: Boolean,
        autoLinkFirstClass: Boolean,
        wakeLeadMinutes: Int,
        alarmAntiCheat: Boolean,
        allowPriorityConversations: Boolean,
        autoClassDnd: Boolean = false,
        classLeadMinutes: Int = 15,
        wakeUpCheckEnabled: Boolean = false,
        examWeekPause: Boolean = false,
        windDownMediaPause: Boolean = false,
        roommateSafeAlarm: Boolean = false,
        roommateSafeGraceSeconds: Int = 45,
        themeMode: String = "obsidianLime",
        accentTheme: String = "electricLime"
    ) {
        prefs(context).edit()
            .putBoolean(KEY_ENABLED, enabled)
            .putInt(KEY_BED_HOUR, bedHour)
            .putInt(KEY_BED_MINUTE, bedMinute)
            .putInt(KEY_WAKE_HOUR, wakeHour)
            .putInt(KEY_WAKE_MINUTE, wakeMinute)
            .putStringSet(KEY_ACTIVE_DAYS, activeDays.map { it.toString() }.toSet())
            .putBoolean(KEY_WEEKEND_ENABLED, weekendEnabled)
            .putInt(KEY_WEEKEND_BED_HOUR, weekendBedHour)
            .putInt(KEY_WEEKEND_BED_MINUTE, weekendBedMinute)
            .putInt(KEY_WEEKEND_WAKE_HOUR, weekendWakeHour)
            .putInt(KEY_WEEKEND_WAKE_MINUTE, weekendWakeMinute)
            .putStringSet(KEY_WEEKEND_DAYS, weekendDays.map { it.toString() }.toSet())
            .putString(KEY_ALARM_TONE_URI, alarmToneUri)
            .putString(KEY_ALARM_TONE_TITLE, alarmToneTitle)
            .putBoolean(KEY_ALARM_SOUND, alarmSoundEnabled)
            .putBoolean(KEY_ALARM_VIBRATION, alarmVibrationEnabled)
            .putBoolean(KEY_VOLUME_RAMP, volumeRampEnabled)
            .putBoolean(KEY_ALLOW_REPEAT_CALLERS, allowRepeatCallers)
            .putBoolean(KEY_AUTO_LINK_CLASS, autoLinkFirstClass)
            .putInt(KEY_WAKE_LEAD_MIN, wakeLeadMinutes)
            .putBoolean(KEY_ALARM_ANTI_CHEAT, alarmAntiCheat)
            .putBoolean(KEY_ALLOW_CONVERSATIONS, allowPriorityConversations)
            .putBoolean(KEY_AUTO_CLASS_DND, autoClassDnd)
            .putInt(KEY_CLASS_LEAD_MIN, classLeadMinutes)
            .putBoolean(KEY_WAKE_UP_CHECK, wakeUpCheckEnabled)
            .putBoolean(KEY_EXAM_WEEK_PAUSE, examWeekPause)
            .putBoolean(KEY_WIND_DOWN_MEDIA, windDownMediaPause)
            .putBoolean(KEY_ROOMMATE_SAFE_ALARM, roommateSafeAlarm)
            .putInt(KEY_ROOMMATE_SAFE_GRACE_SEC, roommateSafeGraceSeconds.coerceIn(15, 120))
            .putString(KEY_THEME_MODE, themeMode)
            .putString(KEY_ACCENT_THEME, accentTheme)
            .apply()
    }

    fun isDndActive(context: Context): Boolean = prefs(context).getBoolean(KEY_DND_ACTIVE, false)
    fun setDndActive(context: Context, active: Boolean) {
        prefs(context).edit().putBoolean(KEY_DND_ACTIVE, active).apply()
    }

    fun getPreviousFilter(context: Context): Int = prefs(context).getInt(KEY_PREV_FILTER, -1)
    fun setPreviousFilter(context: Context, filter: Int) {
        prefs(context).edit().putInt(KEY_PREV_FILTER, filter).apply()
    }

    fun getDelayedUntilMillis(context: Context): Long =
        prefs(context).getLong(KEY_DELAYED_UNTIL, 0L)

    fun setDelayedUntilMillis(context: Context, millis: Long) {
        prefs(context).edit().putLong(KEY_DELAYED_UNTIL, millis).apply()
    }

    fun getSkipUntilMillis(context: Context): Long =
        prefs(context).getLong(KEY_SKIP_UNTIL, 0L)

    fun setSkipUntilMillis(context: Context, millis: Long) {
        prefs(context).edit().putLong(KEY_SKIP_UNTIL, millis).apply()
    }

    fun isAlarmRinging(context: Context): Boolean =
        prefs(context).getBoolean(KEY_ALARM_RINGING, false)

    fun setAlarmRinging(context: Context, ringing: Boolean) {
        prefs(context).edit().putBoolean(KEY_ALARM_RINGING, ringing).apply()
    }

    fun isTempCallBypass(context: Context): Boolean =
        prefs(context).getBoolean(KEY_TEMP_CALL_BYPASS, false)

    fun setTempCallBypass(context: Context, bypass: Boolean) {
        prefs(context).edit().putBoolean(KEY_TEMP_CALL_BYPASS, bypass).apply()
    }

    fun saveWhitelist(context: Context, numbers: List<String>) {
        val normalized = numbers.map { normalizePhone(it) }.filter { it.isNotEmpty() }.toSet()
        prefs(context).edit().putStringSet(KEY_WHITELIST, normalized).apply()
    }

    fun getWhitelist(context: Context): Set<String> {
        return prefs(context).getStringSet(KEY_WHITELIST, emptySet()) ?: emptySet()
    }

    fun normalizePhone(raw: String): String {
        return raw.filter { it.isDigit() }
    }

    private fun tailMatch(a: String, b: String): Boolean {
        if (a == b) return true
        val tailA = if (a.length > 10) a.takeLast(10) else a
        val tailB = if (b.length > 10) b.takeLast(10) else b
        return tailA.length >= 7 && tailB.length >= 7 && tailA == tailB
    }

    fun isNumberWhitelisted(context: Context, incoming: String?): Boolean {
        if (incoming.isNullOrBlank()) return false
        val incomingDigits = normalizePhone(incoming)
        if (incomingDigits.isEmpty()) return false
        val whitelist = getWhitelist(context)
        return whitelist.any { tailMatch(it, incomingDigits) }
    }

    fun recordIncomingCallAndCheckRepeat(context: Context, incoming: String?): Boolean {
        if (incoming.isNullOrBlank()) return false
        val digits = normalizePhone(incoming)
        if (digits.isEmpty()) return false

        val now = System.currentTimeMillis()
        val windowMs = 3 * 60 * 1000L
        val raw = prefs(context).getString(KEY_RECENT_CALLS, "[]") ?: "[]"
        val arr = try { JSONArray(raw) } catch (_: Exception) { JSONArray() }
        val kept = JSONArray()
        var matchCount = 0

        for (i in 0 until arr.length()) {
            val obj = arr.optJSONObject(i) ?: continue
            val ts = obj.optLong("ts", 0L)
            val num = obj.optString("num", "")
            if (now - ts <= windowMs) {
                kept.put(obj)
                if (tailMatch(num, digits)) {
                    matchCount++
                }
            }
        }

        kept.put(JSONObject().put("num", digits).put("ts", now))
        prefs(context).edit().putString(KEY_RECENT_CALLS, kept.toString()).apply()
        return matchCount >= 1
    }

    fun appendHistory(context: Context, status: String) {
        val now = Date()
        val dateStr = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(now)
        val timeStr = SimpleDateFormat("HH:mm", Locale.getDefault()).format(now)
        val raw = prefs(context).getString(KEY_HISTORY, "[]") ?: "[]"
        val arr = try { JSONArray(raw) } catch (_: Exception) { JSONArray() }

        val entry = JSONObject()
            .put("date", dateStr)
            .put("status", status)
            .put("time", timeStr)
            .put("pickups", getTonightPickups(context))
            .put("pickupMinutes", getTonightPickupMinutes(context))

        val updated = JSONArray()
        updated.put(entry)
        val limit = minOf(arr.length(), 59)
        for (i in 0 until limit) {
            updated.put(arr.get(i))
        }
        prefs(context).edit().putString(KEY_HISTORY, updated.toString()).apply()
    }

    fun getHistoryJson(context: Context): String {
        return prefs(context).getString(KEY_HISTORY, "[]") ?: "[]"
    }

    fun clearHistory(context: Context) {
        prefs(context).edit().putString(KEY_HISTORY, "[]").apply()
    }

    data class ClassReminderData(
        val id: String,
        val title: String,
        val room: String,
        val hour: Int,
        val minute: Int,
        val endHour: Int,
        val endMinute: Int,
        val days: Set<Int>,
        val enabled: Boolean,
        val specificDate: String? = null,
        val cancelledDate: String? = null,
        val overrideDate: String? = null,
        val overrideHour: Int? = null,
        val overrideMinute: Int? = null,
        val overrideEndHour: Int? = null,
        val overrideEndMinute: Int? = null,
        val overrideRoom: String? = null
    ) {
        fun effectiveHour(dateKey: String): Int =
            if (overrideDate == dateKey && overrideHour != null) overrideHour else hour

        fun effectiveMinute(dateKey: String): Int =
            if (overrideDate == dateKey && overrideMinute != null) overrideMinute else minute

        fun effectiveEndHour(dateKey: String): Int =
            if (overrideDate == dateKey && overrideEndHour != null) overrideEndHour else endHour

        fun effectiveEndMinute(dateKey: String): Int =
            if (overrideDate == dateKey && overrideEndMinute != null) overrideEndMinute else endMinute

        fun effectiveRoom(dateKey: String): String =
            if (overrideDate == dateKey && !overrideRoom.isNullOrBlank()) overrideRoom else room
    }

    fun saveClasses(context: Context, items: List<Map<String, Any?>>) {
        val arr = JSONArray()
        for (item in items) {
            val h = (item["hour"] as? Number)?.toInt() ?: 9
            val m = (item["minute"] as? Number)?.toInt() ?: 0
            val defaultEnd = h * 60 + m + 60
            val obj = JSONObject()
                .put("id", item["id"]?.toString() ?: "")
                .put("title", item["title"]?.toString() ?: "Class")
                .put("room", item["room"]?.toString() ?: "")
                .put("hour", h)
                .put("minute", m)
                .put("endHour", (item["endHour"] as? Number)?.toInt() ?: (defaultEnd / 60) % 24)
                .put("endMinute", (item["endMinute"] as? Number)?.toInt() ?: defaultEnd % 60)
                .put("enabled", item["enabled"] as? Boolean ?: true)
            item["specificDate"]?.toString()?.takeIf { it.isNotBlank() }?.let { obj.put("specificDate", it) }
            item["cancelledDate"]?.toString()?.takeIf { it.isNotBlank() }?.let { obj.put("cancelledDate", it) }
            item["overrideDate"]?.toString()?.takeIf { it.isNotBlank() }?.let { obj.put("overrideDate", it) }
            (item["overrideHour"] as? Number)?.toInt()?.let { obj.put("overrideHour", it) }
            (item["overrideMinute"] as? Number)?.toInt()?.let { obj.put("overrideMinute", it) }
            (item["overrideEndHour"] as? Number)?.toInt()?.let { obj.put("overrideEndHour", it) }
            (item["overrideEndMinute"] as? Number)?.toInt()?.let { obj.put("overrideEndMinute", it) }
            item["overrideRoom"]?.toString()?.takeIf { it.isNotBlank() }?.let { obj.put("overrideRoom", it) }
            val daysArr = JSONArray()
            val daysList = item["days"] as? List<*> ?: emptyList<Any>()
            for (d in daysList) {
                (d as? Number)?.toInt()?.let { daysArr.put(it) }
            }
            obj.put("days", daysArr)
            arr.put(obj)
        }
        prefs(context).edit().putString(KEY_CLASSES, arr.toString()).apply()
    }

    fun getClasses(context: Context): List<ClassReminderData> {
        val raw = prefs(context).getString(KEY_CLASSES, "[]") ?: "[]"
        val arr = try { JSONArray(raw) } catch (_: Exception) { return emptyList() }
        val result = mutableListOf<ClassReminderData>()
        for (i in 0 until arr.length()) {
            val obj = arr.optJSONObject(i) ?: continue
            val daysArr = obj.optJSONArray("days") ?: JSONArray()
            val days = mutableSetOf<Int>()
            for (j in 0 until daysArr.length()) {
                days.add(daysArr.optInt(j))
            }
            val h = obj.optInt("hour", 9)
            val m = obj.optInt("minute", 0)
            val defaultEnd = h * 60 + m + 60
            result.add(
                ClassReminderData(
                    id = obj.optString("id", i.toString()),
                    title = obj.optString("title", "Class"),
                    room = obj.optString("room", ""),
                    hour = h,
                    minute = m,
                    endHour = obj.optInt("endHour", (defaultEnd / 60) % 24),
                    endMinute = obj.optInt("endMinute", defaultEnd % 60),
                    days = days,
                    enabled = obj.optBoolean("enabled", true),
                    specificDate = obj.optString("specificDate", "").takeIf { it.isNotBlank() },
                    cancelledDate = obj.optString("cancelledDate", "").takeIf { it.isNotBlank() },
                    overrideDate = obj.optString("overrideDate", "").takeIf { it.isNotBlank() },
                    overrideHour = if (obj.has("overrideHour")) obj.optInt("overrideHour") else null,
                    overrideMinute = if (obj.has("overrideMinute")) obj.optInt("overrideMinute") else null,
                    overrideEndHour = if (obj.has("overrideEndHour")) obj.optInt("overrideEndHour") else null,
                    overrideEndMinute = if (obj.has("overrideEndMinute")) obj.optInt("overrideEndMinute") else null,
                    overrideRoom = obj.optString("overrideRoom", "").takeIf { it.isNotBlank() }
                )
            )
        }
        return result
    }

    fun getSavedClassRequestCodes(context: Context): Set<Int> {
        val raw = prefs(context).getStringSet(KEY_CLASS_REQ_CODES, emptySet()) ?: emptySet()
        return raw.mapNotNull { it.toIntOrNull() }.toSet()
    }

    fun saveClassRequestCodes(context: Context, codes: Set<Int>) {
        prefs(context).edit()
            .putStringSet(KEY_CLASS_REQ_CODES, codes.map { it.toString() }.toSet())
            .apply()
    }

    data class ExamEntry(
        val id: String,
        val title: String,
        val date: String,
        val hour: Int,
        val minute: Int,
        val durationMinutes: Int,
        val slot: String
    )

    fun saveExams(context: Context, items: List<Map<String, Any?>>) {
        val arr = JSONArray()
        for (item in items) {
            val obj = JSONObject()
                .put("id", item["id"]?.toString() ?: "")
                .put("title", item["title"]?.toString() ?: "Exam")
                .put("date", item["date"]?.toString() ?: "")
                .put("hour", (item["hour"] as? Number)?.toInt() ?: 9)
                .put("minute", (item["minute"] as? Number)?.toInt() ?: 0)
                .put("durationMinutes", (item["durationMinutes"] as? Number)?.toInt() ?: 180)
                .put("slot", item["slot"]?.toString() ?: "")
            arr.put(obj)
        }
        prefs(context).edit().putString(KEY_EXAMS, arr.toString()).apply()
    }

    fun getExams(context: Context): List<ExamEntry> {
        val raw = prefs(context).getString(KEY_EXAMS, "[]") ?: "[]"
        val arr = try { JSONArray(raw) } catch (_: Exception) { return emptyList() }
        val result = mutableListOf<ExamEntry>()
        for (i in 0 until arr.length()) {
            val obj = arr.optJSONObject(i) ?: continue
            result.add(
                ExamEntry(
                    id = obj.optString("id", i.toString()),
                    title = obj.optString("title", "Exam"),
                    date = obj.optString("date", ""),
                    hour = obj.optInt("hour", 9),
                    minute = obj.optInt("minute", 0),
                    durationMinutes = obj.optInt("durationMinutes", 180),
                    slot = obj.optString("slot", "")
                )
            )
        }
        return result
    }

    fun isPendingExamProfileSwitch(context: Context): Boolean =
        prefs(context).getBoolean(KEY_PENDING_EXAM_SWITCH, false)

    fun setPendingExamProfileSwitch(context: Context, pending: Boolean) {
        prefs(context).edit().putBoolean(KEY_PENDING_EXAM_SWITCH, pending).apply()
    }

    fun getLastAutoSwitchExamDate(context: Context): String =
        prefs(context).getString(KEY_LAST_AUTO_SWITCH_EXAM_DATE, "") ?: ""

    fun setLastAutoSwitchExamDate(context: Context, date: String) {
        prefs(context).edit().putString(KEY_LAST_AUTO_SWITCH_EXAM_DATE, date).apply()
    }

    fun isExamsProfileActive(context: Context): Boolean =
        prefs(context).getBoolean(KEY_EXAMS_PROFILE_ACTIVE, false)

    fun setExamsProfileActive(context: Context, active: Boolean) {
        prefs(context).edit().putBoolean(KEY_EXAMS_PROFILE_ACTIVE, active).apply()
    }

    fun isRoommateSafeAlarm(context: Context): Boolean =
        prefs(context).getBoolean(KEY_ROOMMATE_SAFE_ALARM, false)

    fun getRoommateSafeGraceSeconds(context: Context): Int =
        prefs(context).getInt(KEY_ROOMMATE_SAFE_GRACE_SEC, 45).coerceIn(15, 120)

    fun getTimelineDayOffset(context: Context): Int =
        prefs(context).getInt(KEY_TIMELINE_DAY_OFFSET, 0).coerceIn(0, 6)

    fun setTimelineDayOffset(context: Context, offset: Int) {
        prefs(context).edit().putInt(KEY_TIMELINE_DAY_OFFSET, offset.coerceIn(0, 6)).apply()
    }
}
