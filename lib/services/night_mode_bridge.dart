import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/class_reminder.dart';
import '../models/exam_item.dart';
import '../models/friend_timetable.dart';
import '../models/night_schedule.dart';
import '../theme/app_theme.dart';

class NativeStatus {
  final bool dndActive;
  final bool alarmRinging;
  final int delayedUntilMillis;
  final int skipUntilMillis;
  final int muteClassesUntilMillis;
  final int nextBedtimeMillis;
  final int nextWakeMillis;
  final int napEndMillis;
  final int tonightPickups;
  final int tonightPickupMinutes;
  final bool hasDndPermission;
  final bool canExactAlarm;
  final bool ignoringBatteryOptimizations;
  final bool openPuzzle;

  const NativeStatus({
    required this.dndActive,
    required this.alarmRinging,
    required this.delayedUntilMillis,
    required this.skipUntilMillis,
    required this.muteClassesUntilMillis,
    required this.nextBedtimeMillis,
    required this.nextWakeMillis,
    required this.napEndMillis,
    required this.tonightPickups,
    required this.tonightPickupMinutes,
    required this.hasDndPermission,
    required this.canExactAlarm,
    required this.ignoringBatteryOptimizations,
    required this.openPuzzle,
  });

  factory NativeStatus.fromMap(Map<dynamic, dynamic> map) {
    return NativeStatus(
      dndActive: map['dndActive'] as bool? ?? false,
      alarmRinging: map['alarmRinging'] as bool? ?? false,
      delayedUntilMillis: (map['delayedUntilMillis'] as num?)?.toInt() ?? 0,
      skipUntilMillis: (map['skipUntilMillis'] as num?)?.toInt() ?? 0,
      muteClassesUntilMillis:
          (map['muteClassesUntilMillis'] as num?)?.toInt() ?? 0,
      nextBedtimeMillis: (map['nextBedtimeMillis'] as num?)?.toInt() ?? 0,
      nextWakeMillis: (map['nextWakeMillis'] as num?)?.toInt() ?? 0,
      napEndMillis: (map['napEndMillis'] as num?)?.toInt() ?? 0,
      tonightPickups: (map['tonightPickups'] as num?)?.toInt() ?? 0,
      tonightPickupMinutes: (map['tonightPickupMinutes'] as num?)?.toInt() ?? 0,
      hasDndPermission: map['hasDndPermission'] as bool? ?? false,
      canExactAlarm: map['canExactAlarm'] as bool? ?? true,
      ignoringBatteryOptimizations:
          map['ignoringBatteryOptimizations'] as bool? ?? true,
      openPuzzle: map['openPuzzle'] as bool? ?? false,
    );
  }
}

class PickedTone {
  final String? uri;
  final String title;

  const PickedTone({required this.uri, required this.title});
}

class NightModeBridge {
  static const _channel = MethodChannel('com.hj.hypnos/night_mode');
  static final ValueNotifier<bool> isExamsProfileNotifier =
      ValueNotifier<bool>(false);
  static final ValueNotifier<int> dataVersionNotifier = ValueNotifier<int>(0);

  // In-memory O(1) caches to eliminate redundant SharedPreferences disk I/O
  // and repeated JSON decoding when switching tabs or refreshing screens.
  static SharedPreferences? _prefs;
  static NightSchedule? _scheduleCache;
  static List<ClassReminder>? _classesCache;
  static List<WhitelistedContact>? _whitelistCache;
  static List<FriendTimetable>? _friendsCache;
  static List<ExamItem>? _examsCache;
  static List<DeadlineItem>? _deadlinesCache;
  static List<ScheduleProfile>? _profilesCache;
  static String? _activeProfileIdCache;

  static Future<SharedPreferences> _getPrefs() async {
    return _prefs ??= await SharedPreferences.getInstance();
  }

  static void _bumpDataVersion() {
    dataVersionNotifier.value++;
  }
  static const _prefsScheduleKey = 'night_mode_schedule_v1';
  static const _prefsContactsKey = 'night_mode_whitelist_v1';
  static const _prefsClassesKey = 'night_mode_classes_v1';
  static const _prefsExamsKey = 'hypnos_exams_v1';
  static const _prefsExamsAutoDeleteArmedKey = 'hypnos_exams_auto_delete_armed_v1';
  static const _prefsDeadlinesKey = 'hypnos_deadlines_v1';
  static const _prefsOnboardingKey = 'hypnos_onboarding_done_v1';
  static const _prefsFriendsKey = 'hypnos_friends_v1';
  static const _prefsLastExamAutoSwitchKey = 'hypnos_last_exam_auto_switch_date_v1';
  static const _prefsProfilesKey = 'hypnos_profiles_v1';
  static const _prefsActiveProfileKey = 'hypnos_active_profile_v1';

  static VoidCallback? _openPuzzleHandler;
  static void Function(String path)? _sharedImportHandler;
  static bool _channelHandlerRegistered = false;

  static void _ensureMethodCallHandler() {
    if (_channelHandlerRegistered) return;
    _channelHandlerRegistered = true;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'openPuzzle') {
        _openPuzzleHandler?.call();
      } else if (call.method == 'openSharedImport') {
        final path = call.arguments as String?;
        if (path != null && path.isNotEmpty) {
          _sharedImportHandler?.call(path);
        }
      }
    });
  }

  static void setOpenPuzzleHandler(VoidCallback onOpenPuzzle) {
    _openPuzzleHandler = onOpenPuzzle;
    _ensureMethodCallHandler();
  }

  static void setSharedImportHandler(void Function(String path) onSharedImport) {
    _sharedImportHandler = onSharedImport;
    _ensureMethodCallHandler();
  }

  static Future<String?> consumePendingSharedImport() async {
    try {
      return await _channel.invokeMethod<String>('consumePendingSharedImport');
    } catch (_) {
      return null;
    }
  }

  static Future<bool> launchMorningApp(String target) async {
    try {
      return await _channel.invokeMethod<bool>('launchApp', {'target': target}) ??
          false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> openExternalUrl(String url) async {
    try {
      return await _channel.invokeMethod<bool>('openUrl', {'url': url}) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<List<FriendTimetable>> loadFriends() async {
    if (_friendsCache != null) return List<FriendTimetable>.from(_friendsCache!);
    final prefs = await _getPrefs();
    final raw = prefs.getString(_prefsFriendsKey);
    if (raw == null || raw.isEmpty) {
      _friendsCache = [];
      return [];
    }
    try {
      _friendsCache = FriendTimetable.decodeList(raw);
      return List<FriendTimetable>.from(_friendsCache!);
    } catch (_) {
      _friendsCache = [];
      return [];
    }
  }

  static Future<void> saveFriends(List<FriendTimetable> friends) async {
    _friendsCache = List<FriendTimetable>.from(friends);
    final prefs = await _getPrefs();
    await prefs.setString(_prefsFriendsKey, FriendTimetable.encodeList(friends));
    _bumpDataVersion();
  }

  static Future<NightSchedule> loadSchedule() async {
    if (_scheduleCache != null) return _scheduleCache!;
    final prefs = await _getPrefs();
    final raw = prefs.getString(_prefsScheduleKey);
    if (raw == null || raw.isEmpty) {
      _scheduleCache = NightSchedule.defaults();
      return _scheduleCache!;
    }
    try {
      final sched = NightSchedule.decode(raw);
      _scheduleCache = sched;
      AppTheme.setMode(AppTheme.parseMode(sched.themeMode));
      AppTheme.setAccent(AppTheme.parseAccent(sched.accentTheme));
      return sched;
    } catch (_) {
      _scheduleCache = NightSchedule.defaults();
      return _scheduleCache!;
    }
  }

  static Future<void> saveAndSyncSchedule(NightSchedule schedule) async {
    _scheduleCache = schedule;
    AppTheme.setMode(AppTheme.parseMode(schedule.themeMode));
    AppTheme.setAccent(AppTheme.parseAccent(schedule.accentTheme));
    final prefs = await _getPrefs();
    await prefs.setString(_prefsScheduleKey, schedule.encode());
    await _syncCurrentIntoActiveProfile(schedule: schedule);
    _bumpDataVersion();
    await _channel.invokeMethod('syncSchedule', schedule.toJson());
  }

  static Future<List<WhitelistedContact>> loadWhitelist() async {
    if (_whitelistCache != null) {
      return List<WhitelistedContact>.from(_whitelistCache!);
    }
    final prefs = await _getPrefs();
    final raw = prefs.getString(_prefsContactsKey);
    if (raw == null || raw.isEmpty) {
      _whitelistCache = [];
      return [];
    }
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      _whitelistCache = list
          .map((e) => WhitelistedContact.fromJson(e as Map<String, dynamic>))
          .toList();
      return List<WhitelistedContact>.from(_whitelistCache!);
    } catch (_) {
      _whitelistCache = [];
      return [];
    }
  }

  static Future<void> saveAndSyncWhitelist(
    List<WhitelistedContact> contacts,
  ) async {
    _whitelistCache = List<WhitelistedContact>.from(contacts);
    final prefs = await _getPrefs();
    final encoded = jsonEncode(contacts.map((c) => c.toJson()).toList());
    await prefs.setString(_prefsContactsKey, encoded);
    _bumpDataVersion();

    final numbers = contacts.map((c) => c.phone).toList();
    await _channel.invokeMethod('syncWhitelist', {'numbers': numbers});
  }

  static Future<NativeStatus> getStatus() async {
    final res = await _channel.invokeMethod<Map<dynamic, dynamic>>('getStatus');
    return NativeStatus.fromMap(res ?? {});
  }

  static Future<void> requestDndPermission() async {
    await _channel.invokeMethod('requestDndPermission');
  }

  static Future<void> requestExactAlarmPermission() async {
    await _channel.invokeMethod('requestExactAlarmPermission');
  }

  static Future<void> requestIgnoreBatteryOptimizations() async {
    await _channel.invokeMethod('requestIgnoreBatteryOptimizations');
  }

  static Future<void> startPowerNap(int durationMinutes) async {
    await _channel.invokeMethod('startPowerNap', {
      'durationMinutes': durationMinutes,
    });
  }

  static Future<void> cancelPowerNap() async {
    await _channel.invokeMethod('cancelPowerNap');
  }

  static Future<PickedTone?> pickAlarmTone() async {
    final res =
        await _channel.invokeMethod<Map<dynamic, dynamic>>('pickAlarmTone');
    if (res == null) return null;
    return PickedTone(
      uri: res['uri'] as String?,
      title: res['title'] as String? ?? 'Default Alarm',
    );
  }

  static Future<void> startBedtimeNow() async {
    await _channel.invokeMethod('startBedtimeNow');
  }

  static Future<void> skipTonight() async {
    await _channel.invokeMethod('skipTonight');
  }

  static Future<List<SleepHistoryEntry>> getHistory() async {
    final raw = await _channel.invokeMethod<String>('getHistory') ?? '[]';
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => SleepHistoryEntry.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> clearHistory() async {
    await _channel.invokeMethod('clearHistory');
  }

  static Future<void> stopAlarm() async {
    await _channel.invokeMethod('stopAlarm');
  }

  static Future<void> notifyPuzzleInteraction() async {
    try {
      await _channel.invokeMethod('notifyPuzzleInteraction');
    } catch (_) {}
  }

  static Future<void> enableDndNow() async {
    await _channel.invokeMethod('enableDndNow');
  }

  static Future<void> disableDndNow() async {
    await _channel.invokeMethod('disableDndNow');
  }

  static Future<void> triggerTestAlarm() async {
    await _channel.invokeMethod('triggerTestAlarm');
  }

  static Future<void> triggerTestReminder() async {
    await _channel.invokeMethod('triggerTestReminder');
  }

  static Future<List<ClassReminder>> loadClasses() async {
    if (_classesCache != null) return List<ClassReminder>.from(_classesCache!);
    final prefs = await _getPrefs();
    final raw = prefs.getString(_prefsClassesKey);
    if (raw == null || raw.isEmpty) {
      _classesCache = [];
      return [];
    }
    try {
      // Strictly keep classes separate from any legacy exam reminders
      _classesCache =
          ClassReminder.decodeList(raw).where((c) => !c.isExam).toList();
      return List<ClassReminder>.from(_classesCache!);
    } catch (_) {
      _classesCache = [];
      return [];
    }
  }

  static Future<void> saveAndSyncClasses(List<ClassReminder> items) async {
    _classesCache = List<ClassReminder>.from(items);
    final prefs = await _getPrefs();
    await prefs.setString(_prefsClassesKey, ClassReminder.encodeList(items));
    await _syncCurrentIntoActiveProfile(classes: items);
    _bumpDataVersion();
    await _channel.invokeMethod('syncClasses', {
      'classes': items.map((e) => e.toJson()).toList(),
    });
  }

  static Future<void> triggerTestClassNotification({
    required String title,
    required String room,
  }) async {
    await _channel.invokeMethod('triggerTestClassNotification', {
      'title': title,
      'room': room,
    });
  }

  static Future<void> muteClassesToday() async {
    await _channel.invokeMethod('muteClassesToday');
  }

  static Future<void> unmuteClassesToday() async {
    await _channel.invokeMethod('unmuteClassesToday');
  }

  // --- Multi-Profile / Schedule Switcher ---

  static Future<List<ScheduleProfile>> loadProfiles() async {
    if (_profilesCache != null) {
      return List<ScheduleProfile>.from(_profilesCache!);
    }
    final prefs = await _getPrefs();
    final raw = prefs.getString(_prefsProfilesKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        final list = jsonDecode(raw) as List<dynamic>;
        final parsed = list
            .map((e) => ScheduleProfile.fromJson(e as Map<String, dynamic>))
            .toList();
        if (parsed.isNotEmpty) {
          _profilesCache = parsed;
          return List<ScheduleProfile>.from(parsed);
        }
      } catch (_) {}
    }

    // Bootstrap default profile from current saved schedule + classes
    final currentSchedule = await loadSchedule();
    final currentClasses = await loadClasses();
    final initial = ScheduleProfile(
      id: 'default',
      name: 'Regular Semester',
      schedule: currentSchedule,
      classes: currentClasses,
    );
    await saveProfiles([initial], activeId: initial.id);
    return [initial];
  }

  static Future<String> getActiveProfileId() async {
    if (_activeProfileIdCache != null) return _activeProfileIdCache!;
    final prefs = await _getPrefs();
    _activeProfileIdCache = prefs.getString(_prefsActiveProfileKey) ?? 'default';
    return _activeProfileIdCache!;
  }

  static Future<void> saveProfiles(
    List<ScheduleProfile> profiles, {
    String? activeId,
  }) async {
    _profilesCache = List<ScheduleProfile>.from(profiles);
    final prefs = await _getPrefs();
    final encoded = jsonEncode(profiles.map((p) => p.toJson()).toList());
    await prefs.setString(_prefsProfilesKey, encoded);
    if (activeId != null) {
      _activeProfileIdCache = activeId;
      await prefs.setString(_prefsActiveProfileKey, activeId);
    }
    _bumpDataVersion();
  }

  static Future<void> _syncCurrentIntoActiveProfile({
    NightSchedule? schedule,
    List<ClassReminder>? classes,
  }) async {
    final prefs = await _getPrefs();
    final list = _profilesCache != null
        ? List<ScheduleProfile>.from(_profilesCache!)
        : (() {
            final raw = prefs.getString(_prefsProfilesKey);
            if (raw == null || raw.isEmpty) return null;
            try {
              return (jsonDecode(raw) as List<dynamic>)
                  .map(
                    (e) => ScheduleProfile.fromJson(e as Map<String, dynamic>),
                  )
                  .toList();
            } catch (_) {
              return null;
            }
          })();
    if (list == null) return;
    try {
      final activeId =
          _activeProfileIdCache ?? prefs.getString(_prefsActiveProfileKey) ?? 'default';
      final idx = list.indexWhere((p) => p.id == activeId);
      if (idx >= 0) {
        final isExams = isExamsProfileName(list[idx].name);
        list[idx] = list[idx].copyWith(
          schedule: schedule ?? list[idx].schedule,
          classes: isExams ? const [] : (classes ?? list[idx].classes),
        );
        _profilesCache = list;
        await prefs.setString(
          _prefsProfilesKey,
          jsonEncode(list.map((p) => p.toJson()).toList()),
        );
      }
    } catch (_) {}
  }

  static Future<ScheduleProfile?> switchProfile(String targetId) async {
    final profiles = await loadProfiles();
    final targetIdx = profiles.indexWhere((p) => p.id == targetId);
    if (targetIdx < 0) return null;

    final currentId = await getActiveProfileId();
    final currentSched = await loadSchedule();
    final curIdx = profiles.indexWhere((p) => p.id == currentId);
    final currentIsExams =
        curIdx >= 0 && isExamsProfileName(profiles[curIdx].name);
    if (curIdx >= 0) {
      // Never overwrite regular classes with empty/exam data when leaving Exams profile
      profiles[curIdx] = profiles[curIdx].copyWith(
        schedule: currentSched,
        classes: currentIsExams ? profiles[curIdx].classes : await loadClasses(),
      );
    }

    var target = profiles[targetIdx];
    final targetIsExams = isExamsProfileName(target.name);
    var effectiveSched = target.schedule.copyWith(
      useExamBedtime: currentSched.useExamBedtime,
      examBedHour: currentSched.examBedHour,
      examBedMinute: currentSched.examBedMinute,
      examWakeHour: currentSched.examWakeHour,
      examWakeMinute: currentSched.examWakeMinute,
    );

    if (targetIsExams) {
      if (effectiveSched.useExamBedtime) {
        // Apply custom Exam Bedtime & Wake-Up
        effectiveSched = currentSched.copyWith(
          bedHour: effectiveSched.examBedHour,
          bedMinute: effectiveSched.examBedMinute,
          wakeHour: effectiveSched.examWakeHour,
          wakeMinute: effectiveSched.examWakeMinute,
          examWeekPause: false,
        );
      } else {
        // Use normal bedtime during exams
        effectiveSched = currentSched.copyWith(examWeekPause: false);
      }
      target = target.copyWith(schedule: effectiveSched);
      profiles[targetIdx] = target;
    }

    await saveProfiles(profiles, activeId: target.id);
    isExamsProfileNotifier.value = targetIsExams;
    await saveAndSyncSchedule(effectiveSched);
    try {
      await _channel.invokeMethod('setExamsProfileActive', {
        'active': targetIsExams,
      });
    } catch (_) {}
    if (!targetIsExams) {
      await saveAndSyncClasses(target.classes);
    }
    return target;
  }

  static Future<ScheduleProfile> createProfile(
    String name, {
    bool cloneCurrent = false,
  }) async {
    final profiles = await loadProfiles();
    final currentSchedule = await loadSchedule();
    final currentClasses = await loadClasses();
    final newProfile = ScheduleProfile(
      id: 'prof_${DateTime.now().millisecondsSinceEpoch}',
      name: name.trim(),
      schedule: cloneCurrent
          ? currentSchedule
          : NightSchedule.defaults().copyWith(
              themeMode: currentSchedule.themeMode,
            ),
      classes: cloneCurrent ? List<ClassReminder>.from(currentClasses) : [],
    );
    profiles.add(newProfile);
    await saveProfiles(profiles);
    return newProfile;
  }

  static Future<void> deleteProfile(String profileId) async {
    final profiles = await loadProfiles();
    if (profiles.length <= 1) return;
    final activeId = await getActiveProfileId();
    profiles.removeWhere((p) => p.id == profileId);
    if (activeId == profileId) {
      final fallback = profiles.first;
      await saveProfiles(profiles, activeId: fallback.id);
      await saveAndSyncSchedule(fallback.schedule);
      await saveAndSyncClasses(fallback.classes);
    } else {
      await saveProfiles(profiles);
    }
  }

  static Future<bool> hasCompletedOnboarding() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_prefsOnboardingKey) ?? false;
  }

  static Future<void> setOnboardingCompleted(bool completed) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefsOnboardingKey, completed);
  }

  // --- Exams & Deadlines Hub ---

  static bool isExamsProfileName(String name) {
    final lower = name.toLowerCase();
    return lower.contains('exam') || lower.contains('final');
  }

  static Future<bool> isActiveProfileExams() async {
    final profiles = await loadProfiles();
    final activeId = await getActiveProfileId();
    bool isExams = false;
    for (final p in profiles) {
      if (p.id == activeId) {
        isExams = isExamsProfileName(p.name);
        break;
      }
    }
    isExamsProfileNotifier.value = isExams;
    return isExams;
  }

  static Future<ScheduleProfile> ensureExamsProfile() async {
    final profiles = await loadProfiles();
    for (final p in profiles) {
      if (isExamsProfileName(p.name)) return p;
    }
    final currentSchedule = await loadSchedule();
    final newProfile = ScheduleProfile(
      id: 'prof_${DateTime.now().millisecondsSinceEpoch}',
      name: 'Finals / Exams',
      schedule: currentSchedule.copyWith(examWeekPause: false),
      classes: const [],
    );
    profiles.add(newProfile);
    await saveProfiles(profiles);
    return newProfile;
  }

  static Future<List<ExamItem>> loadExams() async {
    if (_examsCache != null) return List<ExamItem>.from(_examsCache!);
    final prefs = await _getPrefs();
    final raw = prefs.getString(_prefsExamsKey);
    if (raw == null || raw.isEmpty) {
      _examsCache = [];
      return [];
    }
    try {
      final list = ExamItem.decodeList(raw);
      list.sort((a, b) {
        final da = a.startDateTime;
        final db = b.startDateTime;
        if (da == null && db == null) return 0;
        if (da == null) return 1;
        if (db == null) return -1;
        return da.compareTo(db);
      });
      _examsCache = list;
      return List<ExamItem>.from(list);
    } catch (_) {
      _examsCache = [];
      return [];
    }
  }

  static Future<void> saveAndSyncExams(List<ExamItem> exams) async {
    final sorted = List<ExamItem>.from(exams)
      ..sort((a, b) {
        final da = a.startDateTime;
        final db = b.startDateTime;
        if (da == null && db == null) return 0;
        if (da == null) return 1;
        if (db == null) return -1;
        return da.compareTo(db);
      });

    _examsCache = List<ExamItem>.from(sorted);
    final prefs = await _getPrefs();
    await prefs.setString(_prefsExamsKey, ExamItem.encodeList(sorted));

    // Only arm auto-delete when at least one exam is currently in the future.
    // This prevents wiping an old/past admit card immediately after scanning it.
    final now = DateTime.now();
    final hasFutureExam = sorted.any((e) => !e.isFinishedAt(now));
    await prefs.setBool(_prefsExamsAutoDeleteArmedKey, hasFutureExam);
    _bumpDataVersion();

    try {
      await _channel.invokeMethod('syncExams', {
        'exams': sorted.map((e) => e.toJson()).toList(),
      });
    } catch (_) {}
  }

  /// Adds scanned or manual exams directly into the isolated Exams store
  /// (ensuring the Exams profile exists), deduplicating by date + time + title.
  /// Never touches regular Classes storage.
  static Future<ScheduleProfile> addExamsToExamsProfile(
    List<ExamItem> incoming, {
    bool replace = false,
  }) async {
    final examsProfile = await ensureExamsProfile();
    final existing = replace ? <ExamItem>[] : await loadExams();

    final merged = List<ExamItem>.from(existing);
    for (final item in incoming) {
      final isDup = merged.any((e) =>
          e.date == item.date &&
          e.hour == item.hour &&
          e.minute == item.minute &&
          e.title.toLowerCase().trim() == item.title.toLowerCase().trim());
      if (!isDup) {
        merged.add(item);
      }
    }

    await saveAndSyncExams(merged);
    return examsProfile;
  }

  /// Automatically deletes the exams schedule once the last exam has finished,
  /// ONLY if auto-delete was armed when upcoming exams were saved.
  static Future<bool> cleanupExpiredExamsIfFinished({DateTime? now}) async {
    final prefs = await SharedPreferences.getInstance();
    final armed = prefs.getBool(_prefsExamsAutoDeleteArmedKey) ?? false;
    if (!armed) return false;

    final exams = await loadExams();
    if (exams.isEmpty) return false;

    final ref = now ?? DateTime.now();
    DateTime? latestEnd;
    for (final exam in exams) {
      final end = exam.endDateTime;
      if (end != null && (latestEnd == null || end.isAfter(latestEnd))) {
        latestEnd = end;
      }
    }

    if (latestEnd != null && ref.isAfter(latestEnd)) {
      await saveAndSyncExams([]);
      return true;
    }
    return false;
  }

  /// Syncs the automatic switch from normal Classes to the Exams profile.
  /// Triggered either by the native 1-hour-before-bedtime alarm on the night
  /// before the first exam, or caught up locally when the app is opened after
  /// that window.
  static Future<bool> checkAndApplyExamAutoSwitch({DateTime? now}) async {
    bool shouldSwitch = false;
    try {
      final nativePending = await _channel
          .invokeMethod<bool>('consumePendingExamProfileSwitch');
      if (nativePending == true) {
        shouldSwitch = true;
      }
    } catch (_) {}

    final exams = await loadExams();
    if (exams.isEmpty) return false;

    final ref = now ?? DateTime.now();
    final upcoming = exams.where((e) => !e.isFinishedAt(ref)).toList();
    if (upcoming.isEmpty) return false;

    final firstExam = upcoming.first;
    final firstStart = firstExam.startDateTime;
    final prefs = await SharedPreferences.getInstance();
    final lastSwitchedDate =
        prefs.getString(_prefsLastExamAutoSwitchKey) ?? '';

    if (!shouldSwitch &&
        firstStart != null &&
        lastSwitchedDate != firstExam.date) {
      final isAlreadyExams = await isActiveProfileExams();
      if (!isAlreadyExams) {
        final sched = await loadSchedule();
        final prevDay = firstStart.subtract(const Duration(days: 1));
        final useWeekend = sched.weekendEnabled &&
            sched.weekendDays.contains(prevDay.weekday);
        final bedH = useWeekend ? sched.weekendBedHour : sched.bedHour;
        final bedM = useWeekend ? sched.weekendBedMinute : sched.bedMinute;

        final bedDateTime = bedH < 6
            ? DateTime(
                firstStart.year,
                firstStart.month,
                firstStart.day,
                bedH,
                bedM,
              )
            : DateTime(
                prevDay.year,
                prevDay.month,
                prevDay.day,
                bedH,
                bedM,
              );
        final triggerTime = bedDateTime.subtract(const Duration(hours: 1));
        if (!ref.isBefore(triggerTime)) {
          shouldSwitch = true;
        }
      }
    }

    if (!shouldSwitch) return false;

    final examsProfile = await ensureExamsProfile();
    await prefs.setString(_prefsLastExamAutoSwitchKey, firstExam.date);
    final activeId = await getActiveProfileId();
    if (activeId != examsProfile.id) {
      await switchProfile(examsProfile.id);
    }
    return true;
  }

  static Future<List<DeadlineItem>> loadDeadlines() async {
    if (_deadlinesCache != null) {
      return List<DeadlineItem>.from(_deadlinesCache!);
    }
    final prefs = await _getPrefs();
    final raw = prefs.getString(_prefsDeadlinesKey);
    if (raw == null || raw.isEmpty) {
      _deadlinesCache = [];
      return [];
    }
    try {
      final list = DeadlineItem.decodeList(raw);
      list.sort((a, b) {
        if (a.completed != b.completed) return a.completed ? 1 : -1;
        final da = a.dueDateTime;
        final db = b.dueDateTime;
        if (da == null && db == null) return 0;
        if (da == null) return 1;
        if (db == null) return -1;
        return da.compareTo(db);
      });
      _deadlinesCache = list;
      return List<DeadlineItem>.from(list);
    } catch (_) {
      _deadlinesCache = [];
      return [];
    }
  }

  static Future<void> saveDeadlines(List<DeadlineItem> items) async {
    final sorted = List<DeadlineItem>.from(items)
      ..sort((a, b) {
        if (a.completed != b.completed) return a.completed ? 1 : -1;
        final da = a.dueDateTime;
        final db = b.dueDateTime;
        if (da == null && db == null) return 0;
        if (da == null) return 1;
        if (db == null) return -1;
        return da.compareTo(db);
      });
    _deadlinesCache = sorted;
    final prefs = await _getPrefs();
    await prefs.setString(_prefsDeadlinesKey, DeadlineItem.encodeList(sorted));
    _bumpDataVersion();
  }

  static Future<String> exportBackupJson() async {
    final schedule = await loadSchedule();
    final whitelist = await loadWhitelist();
    final classes = await loadClasses();
    final exams = await loadExams();
    final deadlines = await loadDeadlines();
    return const JsonEncoder.withIndent('  ').convert({
      'schedule': schedule.toJson(),
      'whitelist': whitelist.map((c) => c.toJson()).toList(),
      'classes': classes.map((c) => c.toJson()).toList(),
      'exams': exams.map((e) => e.toJson()).toList(),
      'deadlines': deadlines.map((d) => d.toJson()).toList(),
    });
  }

  static Future<bool> importBackupJson(String raw) async {
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      if (decoded['schedule'] is Map<String, dynamic>) {
        final sched = NightSchedule.fromJson(
          decoded['schedule'] as Map<String, dynamic>,
        );
        await saveAndSyncSchedule(sched);
      }
      if (decoded['whitelist'] is List<dynamic>) {
        final contacts = (decoded['whitelist'] as List<dynamic>)
            .map((e) => WhitelistedContact.fromJson(e as Map<String, dynamic>))
            .toList();
        await saveAndSyncWhitelist(contacts);
      }
      if (decoded['classes'] is List<dynamic>) {
        final classes = (decoded['classes'] as List<dynamic>)
            .map((e) => ClassReminder.fromJson(e as Map<String, dynamic>))
            .toList();
        await saveAndSyncClasses(classes);
      }
      if (decoded['exams'] is List<dynamic>) {
        final exams = (decoded['exams'] as List<dynamic>)
            .map((e) => ExamItem.fromJson(e as Map<String, dynamic>))
            .toList();
        await saveAndSyncExams(exams);
      }
      if (decoded['deadlines'] is List<dynamic>) {
        final deadlines = (decoded['deadlines'] as List<dynamic>)
            .map((e) => DeadlineItem.fromJson(e as Map<String, dynamic>))
            .toList();
        await saveDeadlines(deadlines);
      }
      return true;
    } catch (_) {
      return false;
    }
  }
}
