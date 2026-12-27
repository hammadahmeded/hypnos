package com.hj.hypnos

import android.annotation.SuppressLint
import android.app.Activity
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.pdf.PdfRenderer
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.ParcelFileDescriptor
import android.os.PowerManager
import android.provider.Settings
import android.view.WindowManager
import java.io.File
import java.io.FileOutputStream
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    private val channelName = "com.hj.hypnos/night_mode"
    private var methodChannel: MethodChannel? = null
    private var pendingToneResult: MethodChannel.Result? = null
    private var pendingSharedImagePath: String? = null

    companion object {
        private const val REQ_PICK_RINGTONE = 5001
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        configureLockScreenFlags()
        NightModeNotifications.ensureChannels(this)
        NightPickupMonitor.register(applicationContext)
        handleIncomingShareIntent(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        if (shouldOpenPuzzle(intent)) {
            methodChannel?.invokeMethod("openPuzzle", null)
        }
        handleIncomingShareIntent(intent)
    }

    private fun handleIncomingShareIntent(intent: Intent?) {
        if (intent?.action != Intent.ACTION_SEND) return
        val mime = intent.type ?: ""
        @Suppress("DEPRECATION")
        val uri: Uri? = intent.getParcelableExtra(Intent.EXTRA_STREAM)
        if (uri == null) return

        val savedPath = when {
            mime == "application/pdf" || uri.toString().lowercase().endsWith(".pdf") ->
                renderSharedPdfToImage(uri)
            mime.startsWith("image/") ->
                copySharedImageToCache(uri)
            else -> null
        } ?: return

        pendingSharedImagePath = savedPath
        methodChannel?.invokeMethod("openSharedImport", savedPath)
    }

    private fun copySharedImageToCache(uri: Uri): String? {
        return try {
            val outFile = File(cacheDir, "shared_import_${System.currentTimeMillis()}.png")
            contentResolver.openInputStream(uri)?.use { input ->
                FileOutputStream(outFile).use { output ->
                    input.copyTo(output)
                }
            } ?: return null
            outFile.absolutePath
        } catch (_: Exception) {
            null
        }
    }

    private fun renderSharedPdfToImage(uri: Uri): String? {
        var pfd: ParcelFileDescriptor? = null
        var renderer: PdfRenderer? = null
        return try {
            pfd = contentResolver.openFileDescriptor(uri, "r") ?: return null
            renderer = PdfRenderer(pfd)
            if (renderer.pageCount <= 0) return null
            val page = renderer.openPage(0)
            val targetWidth = 2200
            val scale = targetWidth.toFloat() / page.width.coerceAtLeast(1)
            val targetHeight = (page.height * scale).toInt().coerceAtLeast(1)
            val bitmap = Bitmap.createBitmap(targetWidth, targetHeight, Bitmap.Config.ARGB_8888)
            val canvas = Canvas(bitmap)
            canvas.drawColor(Color.WHITE)
            page.render(bitmap, null, null, PdfRenderer.Page.RENDER_MODE_FOR_PRINT)
            page.close()

            val outFile = File(cacheDir, "shared_pdf_${System.currentTimeMillis()}.png")
            FileOutputStream(outFile).use { fos ->
                bitmap.compress(Bitmap.CompressFormat.PNG, 95, fos)
            }
            bitmap.recycle()
            outFile.absolutePath
        } catch (_: Exception) {
            null
        } finally {
            try { renderer?.close() } catch (_: Exception) {}
            try { pfd?.close() } catch (_: Exception) {}
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == REQ_PICK_RINGTONE) {
            val res = pendingToneResult
            pendingToneResult = null
            if (res != null) {
                if (resultCode == Activity.RESULT_OK && data != null) {
                    @Suppress("DEPRECATION")
                    val uri: Uri? = data.getParcelableExtra(RingtoneManager.EXTRA_RINGTONE_PICKED_URI)
                    val title = if (uri != null) {
                        RingtoneManager.getRingtone(this, uri)?.getTitle(this) ?: "Custom Tone"
                    } else {
                        "Default Alarm"
                    }
                    res.success(
                        mapOf(
                            "uri" to uri?.toString(),
                            "title" to title
                        )
                    )
                } else {
                    res.success(null)
                }
            }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        methodChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            channelName
        ).apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "syncSchedule" -> {
                        val enabled = call.argument<Boolean>("enabled") ?: false
                        val bedHour = call.argument<Int>("bedHour") ?: 23
                        val bedMinute = call.argument<Int>("bedMinute") ?: 0
                        val wakeHour = call.argument<Int>("wakeHour") ?: 7
                        val wakeMinute = call.argument<Int>("wakeMinute") ?: 0
                        val activeDays = call.argument<List<Int>>("activeDays") ?: emptyList()

                        val weekendEnabled = call.argument<Boolean>("weekendEnabled") ?: false
                        val weekendBedHour = call.argument<Int>("weekendBedHour") ?: 0
                        val weekendBedMinute = call.argument<Int>("weekendBedMinute") ?: 30
                        val weekendWakeHour = call.argument<Int>("weekendWakeHour") ?: 9
                        val weekendWakeMinute = call.argument<Int>("weekendWakeMinute") ?: 0
                        val weekendDays = call.argument<List<Int>>("weekendDays") ?: listOf(6, 7)

                        val alarmToneUri = call.argument<String>("alarmToneUri")
                        val alarmToneTitle = call.argument<String>("alarmToneTitle") ?: "Default Alarm"
                        val alarmSoundEnabled = call.argument<Boolean>("alarmSoundEnabled") ?: true
                        val alarmVibrationEnabled = call.argument<Boolean>("alarmVibrationEnabled") ?: true
                        val volumeRampEnabled = call.argument<Boolean>("volumeRampEnabled") ?: true
                        val allowRepeatCallers = call.argument<Boolean>("allowRepeatCallers") ?: true
                        val autoLinkFirstClass = call.argument<Boolean>("autoLinkFirstClass") ?: false
                        val wakeLeadMinutes = call.argument<Int>("wakeLeadMinutes") ?: 60
                        val alarmAntiCheat = call.argument<Boolean>("alarmAntiCheat") ?: true
                        val allowPriorityConversations = call.argument<Boolean>("allowPriorityConversations") ?: false
                        val autoClassDnd = call.argument<Boolean>("autoClassDnd") ?: false
                        val classLeadMinutes = call.argument<Int>("classLeadMinutes") ?: 15
                        val wakeUpCheckEnabled = call.argument<Boolean>("wakeUpCheckEnabled") ?: false
                        val examWeekPause = call.argument<Boolean>("examWeekPause") ?: false
                        val windDownMediaPause = call.argument<Boolean>("windDownMediaPause") ?: false
                        val roommateSafeAlarm = call.argument<Boolean>("roommateSafeAlarm") ?: false
                        val roommateSafeGraceSeconds = call.argument<Int>("roommateSafeGraceSeconds") ?: 45
                        val themeMode = call.argument<String>("themeMode") ?: "obsidianLime"
                        val accentTheme = call.argument<String>("accentTheme") ?: "electricLime"

                        NightModeStorage.saveSchedule(
                            this@MainActivity,
                            enabled,
                            bedHour,
                            bedMinute,
                            wakeHour,
                            wakeMinute,
                            activeDays,
                            weekendEnabled,
                            weekendBedHour,
                            weekendBedMinute,
                            weekendWakeHour,
                            weekendWakeMinute,
                            weekendDays,
                            alarmToneUri,
                            alarmToneTitle,
                            alarmSoundEnabled,
                            alarmVibrationEnabled,
                            volumeRampEnabled,
                            allowRepeatCallers,
                            autoLinkFirstClass,
                            wakeLeadMinutes,
                            alarmAntiCheat,
                            allowPriorityConversations,
                            autoClassDnd,
                            classLeadMinutes,
                            wakeUpCheckEnabled,
                            examWeekPause,
                            windDownMediaPause,
                            roommateSafeAlarm,
                            roommateSafeGraceSeconds,
                            themeMode,
                            accentTheme
                        )
                        if (!enabled) {
                            DndController.disableBedtimeDnd(this@MainActivity)
                        }
                        NightModeScheduler.rescheduleAll(this@MainActivity)
                        NightModeScheduler.rescheduleClasses(this@MainActivity)
                        HypnosWidgetProvider.updateAll(this@MainActivity)
                        result.success(true)
                    }

                    "syncWhitelist" -> {
                        val numbers = call.argument<List<String>>("numbers") ?: emptyList()
                        NightModeStorage.saveWhitelist(this@MainActivity, numbers)
                        result.success(true)
                    }

                    "syncClasses" -> {
                        @Suppress("UNCHECKED_CAST")
                        val items = call.argument<List<Map<String, Any?>>>("classes") ?: emptyList()
                        NightModeStorage.saveClasses(this@MainActivity, items)
                        NightModeScheduler.rescheduleClasses(this@MainActivity)
                        if (NightModeStorage.isAutoLinkFirstClass(this@MainActivity)) {
                            NightModeScheduler.rescheduleAll(this@MainActivity)
                        }
                        HypnosWidgetProvider.updateAll(this@MainActivity)
                        result.success(true)
                    }

                    "syncExams" -> {
                        @Suppress("UNCHECKED_CAST")
                        val items = call.argument<List<Map<String, Any?>>>("exams") ?: emptyList()
                        NightModeStorage.saveExams(this@MainActivity, items)
                        NightModeScheduler.scheduleExamAutoSwitch(this@MainActivity)
                        HypnosWidgetProvider.updateAll(this@MainActivity)
                        result.success(true)
                    }

                    "setExamsProfileActive" -> {
                        val active = call.argument<Boolean>("active") ?: false
                        NightModeStorage.setExamsProfileActive(this@MainActivity, active)
                        NightModeScheduler.rescheduleClasses(this@MainActivity)
                        HypnosWidgetProvider.updateAll(this@MainActivity)
                        result.success(true)
                    }

                    "consumePendingExamProfileSwitch" -> {
                        val pending = NightModeStorage.isPendingExamProfileSwitch(this@MainActivity)
                        if (pending) {
                            NightModeStorage.setPendingExamProfileSwitch(this@MainActivity, false)
                        }
                        result.success(pending)
                    }

                    "consumePendingSharedImport" -> {
                        val path = pendingSharedImagePath
                        pendingSharedImagePath = null
                        result.success(path)
                    }

                    "launchApp" -> {
                        val target = call.argument<String>("target") ?: ""
                        val ok = launchMorningTarget(target)
                        result.success(ok)
                    }

                    "openUrl" -> {
                        val url = call.argument<String>("url") ?: ""
                        try {
                            val viewIntent = Intent(Intent.ACTION_VIEW, Uri.parse(url)).apply {
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(viewIntent)
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }

                    "notifyPuzzleInteraction" -> {
                        AlarmService.extendRoommateGrace(this@MainActivity)
                        result.success(true)
                    }

                    "muteClassesToday" -> {
                        val cal = java.util.Calendar.getInstance().apply {
                            set(java.util.Calendar.HOUR_OF_DAY, 23)
                            set(java.util.Calendar.MINUTE, 59)
                            set(java.util.Calendar.SECOND, 59)
                        }
                        NightModeStorage.setMuteClassesUntilMillis(this@MainActivity, cal.timeInMillis)
                        NightModeScheduler.rescheduleClasses(this@MainActivity)
                        result.success(true)
                    }

                    "unmuteClassesToday" -> {
                        NightModeStorage.setMuteClassesUntilMillis(this@MainActivity, 0L)
                        NightModeScheduler.rescheduleClasses(this@MainActivity)
                        result.success(true)
                    }

                    "triggerTestClassNotification" -> {
                        val title = call.argument<String>("title") ?: "Class"
                        val room = call.argument<String>("room") ?: "101"
                        NightModeNotifications.showClassNotification(
                            this@MainActivity,
                            title,
                            room,
                            isPreReminder = true,
                            notifId = 7999
                        )
                        result.success(true)
                    }

                    "getStatus" -> {
                        val map = mapOf(
                            "dndActive" to NightModeStorage.isDndActive(this@MainActivity),
                            "alarmRinging" to NightModeStorage.isAlarmRinging(this@MainActivity),
                            "delayedUntilMillis" to NightModeStorage.getDelayedUntilMillis(this@MainActivity),
                            "skipUntilMillis" to NightModeStorage.getSkipUntilMillis(this@MainActivity),
                            "muteClassesUntilMillis" to NightModeStorage.getMuteClassesUntilMillis(this@MainActivity),
                            "nextBedtimeMillis" to (NightModeScheduler.getNextBedtimeMillis(this@MainActivity) ?: 0L),
                            "nextWakeMillis" to (NightModeScheduler.getNextWakeMillis(this@MainActivity) ?: 0L),
                            "napEndMillis" to NightModeStorage.getNapEndMillis(this@MainActivity),
                            "tonightPickups" to NightModeStorage.getTonightPickups(this@MainActivity),
                            "tonightPickupMinutes" to NightModeStorage.getTonightPickupMinutes(this@MainActivity),
                            "hasDndPermission" to DndController.hasDndPermission(this@MainActivity),
                            "canExactAlarm" to NightModeScheduler.canScheduleExactAlarms(this@MainActivity),
                            "ignoringBatteryOptimizations" to isIgnoringBatteryOptimizations(),
                            "openPuzzle" to shouldOpenPuzzle(intent)
                        )
                        result.success(map)
                    }

                    "startPowerNap" -> {
                        val mins = call.argument<Int>("durationMinutes") ?: 20
                        NightModeScheduler.startPowerNap(this@MainActivity, mins)
                        result.success(true)
                    }

                    "cancelPowerNap" -> {
                        NightModeScheduler.cancelPowerNap(this@MainActivity)
                        result.success(true)
                    }

                    "requestDndPermission" -> {
                        val intent = Intent(Settings.ACTION_NOTIFICATION_POLICY_ACCESS_SETTINGS)
                        startActivity(intent)
                        result.success(true)
                    }

                    "requestExactAlarmPermission" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                            val intent = Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM).apply {
                                data = Uri.parse("package:$packageName")
                            }
                            startActivity(intent)
                        }
                        result.success(true)
                    }

                    "requestIgnoreBatteryOptimizations" -> {
                        @SuppressLint("BatteryLife")
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && !isIgnoringBatteryOptimizations()) {
                            val intent = Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS).apply {
                                data = Uri.parse("package:$packageName")
                            }
                            startActivity(intent)
                        }
                        result.success(true)
                    }

                    "pickAlarmTone" -> {
                        pendingToneResult = result
                        val currentUri = NightModeStorage.getAlarmToneUri(this@MainActivity)
                        val intent = Intent(RingtoneManager.ACTION_RINGTONE_PICKER).apply {
                            putExtra(RingtoneManager.EXTRA_RINGTONE_TYPE, RingtoneManager.TYPE_ALARM)
                            putExtra(RingtoneManager.EXTRA_RINGTONE_TITLE, "Select Alarm Tone")
                            putExtra(RingtoneManager.EXTRA_RINGTONE_SHOW_SILENT, false)
                            putExtra(RingtoneManager.EXTRA_RINGTONE_SHOW_DEFAULT, true)
                            if (!currentUri.isNullOrBlank()) {
                                putExtra(RingtoneManager.EXTRA_RINGTONE_EXISTING_URI, Uri.parse(currentUri))
                            }
                        }
                        @Suppress("DEPRECATION")
                        startActivityForResult(intent, REQ_PICK_RINGTONE)
                    }

                    "startBedtimeNow" -> {
                        NightModeNotifications.dismissReminder(this@MainActivity)
                        DndController.enableBedtimeDnd(this@MainActivity)
                        NightModeScheduler.rescheduleAll(this@MainActivity)
                        result.success(true)
                    }

                    "skipTonight" -> {
                        NightModeNotifications.dismissReminder(this@MainActivity)
                        NightModeScheduler.skipTonight(this@MainActivity)
                        result.success(true)
                    }

                    "getHistory" -> {
                        result.success(NightModeStorage.getHistoryJson(this@MainActivity))
                    }

                    "clearHistory" -> {
                        NightModeStorage.clearHistory(this@MainActivity)
                        result.success(true)
                    }

                    "stopAlarm" -> {
                        val wasRinging = NightModeStorage.isAlarmRinging(this@MainActivity)
                        AlarmService.stop(this@MainActivity)
                        if (wasRinging && NightModeStorage.isWakeUpCheckEnabled(this@MainActivity)) {
                            NightModeScheduler.scheduleWakeUpCheck(this@MainActivity)
                        }
                        result.success(true)
                    }

                    "enableDndNow" -> {
                        DndController.enableBedtimeDnd(this@MainActivity)
                        result.success(true)
                    }

                    "disableDndNow" -> {
                        DndController.disableBedtimeDnd(this@MainActivity)
                        result.success(true)
                    }

                    "triggerTestAlarm" -> {
                        AlarmService.start(this@MainActivity)
                        result.success(true)
                    }

                    "triggerTestReminder" -> {
                        NightModeNotifications.showPreBedtimeNotification(this@MainActivity)
                        result.success(true)
                    }

                    else -> result.notImplemented()
                }
            }
        }
    }

    private fun isIgnoringBatteryOptimizations(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return true
        val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
        return pm.isIgnoringBatteryOptimizations(packageName)
    }

    private fun shouldOpenPuzzle(intent: Intent?): Boolean {
        val fromExtra = intent?.getBooleanExtra(AlarmService.EXTRA_OPEN_PUZZLE, false) == true
        return fromExtra || NightModeStorage.isAlarmRinging(this)
    }

    private fun launchMorningTarget(target: String): Boolean {
        return try {
            when (target.lowercase()) {
                "whatsapp" -> {
                    val launch = packageManager.getLaunchIntentForPackage("com.whatsapp")
                        ?: packageManager.getLaunchIntentForPackage("com.whatsapp.w4b")
                    if (launch != null) {
                        launch.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        startActivity(launch)
                        true
                    } else {
                        false
                    }
                }
                "music" -> {
                    val launch = packageManager.getLaunchIntentForPackage("com.spotify.music")
                        ?: packageManager.getLaunchIntentForPackage("com.google.android.apps.youtube.music")
                        ?: Intent.makeMainSelectorActivity(Intent.ACTION_MAIN, Intent.CATEGORY_APP_MUSIC)
                    launch.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    startActivity(launch)
                    true
                }
                else -> {
                    val launch = packageManager.getLaunchIntentForPackage(target)
                    if (launch != null) {
                        launch.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        startActivity(launch)
                        true
                    } else {
                        false
                    }
                }
            }
        } catch (_: Exception) {
            false
        }
    }

    private fun configureLockScreenFlags() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(true)
            setTurnScreenOn(true)
        } else {
            @Suppress("DEPRECATION")
            window.addFlags(
                WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                    WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON or
                    WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
            )
        }
    }
}
