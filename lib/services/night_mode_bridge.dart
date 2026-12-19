import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/class_reminder.dart';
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
  static const _channel = MethodChannel('com.example.final_project/night_mode');
  static const _prefsScheduleKey = 'night_mode_schedule_v1';
  static const _prefsContactsKey = 'night_mode_whitelist_v1';
  static const _prefsClassesKey = 'night_mode_classes_v1';
  static const _prefsProfilesKey = 'hypnos_profiles_v1';
  static const _prefsActiveProfileKey = 'hypnos_active_profile_v1';

  static void setOpenPuzzleHandler(VoidCallback onOpenPuzzle) {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'openPuzzle') {
        onOpenPuzzle();
      }
    });
  }

  static Future<NightSchedule> loadSchedule() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsScheduleKey);
    if (raw == null || raw.isEmpty) {
      return NightSchedule.defaults();
    }
    try {
      final sched = NightSchedule.decode(raw);
      AppTheme.setMode(AppTheme.parseMode(sched.themeMode));
      return sched;
    } catch (_) {
      return NightSchedule.defaults();
    }
  }

  static Future<void> saveAndSyncSchedule(NightSchedule schedule) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsScheduleKey, schedule.encode());
    AppTheme.setMode(AppTheme.parseMode(schedule.themeMode));
    await _syncCurrentIntoActiveProfile(schedule: schedule);
    await _channel.invokeMethod('syncSchedule', schedule.toJson());
  }

  static Future<List<WhitelistedContact>> loadWhitelist() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsContactsKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => WhitelistedContact.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> saveAndSyncWhitelist(
    List<WhitelistedContact> contacts,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(contacts.map((c) => c.toJson()).toList());
    await prefs.setString(_prefsContactsKey, encoded);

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
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsClassesKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      return ClassReminder.decodeList(raw);
    } catch (_) {
      return [];
    }
  }

  static Future<void> saveAndSyncClasses(List<ClassReminder> items) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsClassesKey, ClassReminder.encodeList(items));
    await _syncCurrentIntoActiveProfile(classes: items);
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
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsProfilesKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        final list = jsonDecode(raw) as List<dynamic>;
        final parsed = list
            .map((e) => ScheduleProfile.fromJson(e as Map<String, dynamic>))
            .toList();
        if (parsed.isNotEmpty) return parsed;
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
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_prefsActiveProfileKey) ?? 'default';
  }

  static Future<void> saveProfiles(
    List<ScheduleProfile> profiles, {
    String? activeId,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(profiles.map((p) => p.toJson()).toList());
    await prefs.setString(_prefsProfilesKey, encoded);
    if (activeId != null) {
      await prefs.setString(_prefsActiveProfileKey, activeId);
    }
  }

  static Future<void> _syncCurrentIntoActiveProfile({
    NightSchedule? schedule,
    List<ClassReminder>? classes,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsProfilesKey);
    if (raw == null || raw.isEmpty) return;
    try {
      final activeId = prefs.getString(_prefsActiveProfileKey) ?? 'default';
      final list = (jsonDecode(raw) as List<dynamic>)
          .map((e) => ScheduleProfile.fromJson(e as Map<String, dynamic>))
          .toList();
      final idx = list.indexWhere((p) => p.id == activeId);
      if (idx >= 0) {
        list[idx] = list[idx].copyWith(
          schedule: schedule ?? list[idx].schedule,
          classes: classes ?? list[idx].classes,
        );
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
    final curIdx = profiles.indexWhere((p) => p.id == currentId);
    if (curIdx >= 0) {
      profiles[curIdx] = profiles[curIdx].copyWith(
        schedule: await loadSchedule(),
        classes: await loadClasses(),
      );
    }

    final target = profiles[targetIdx];
    await saveProfiles(profiles, activeId: target.id);
    await saveAndSyncSchedule(target.schedule);
    await saveAndSyncClasses(target.classes);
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

  static Future<String> exportBackupJson() async {
    final schedule = await loadSchedule();
    final whitelist = await loadWhitelist();
    final classes = await loadClasses();
    return const JsonEncoder.withIndent('  ').convert({
      'schedule': schedule.toJson(),
      'whitelist': whitelist.map((c) => c.toJson()).toList(),
      'classes': classes.map((c) => c.toJson()).toList(),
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
      return true;
    } catch (_) {
      return false;
    }
  }
}
