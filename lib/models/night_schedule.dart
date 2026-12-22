import 'dart:convert';
import 'class_reminder.dart';

enum PuzzleType { math }

enum PuzzleDifficulty { easy, medium, hard }

class NightSchedule {
  final bool enabled;
  final int bedHour;
  final int bedMinute;
  final int wakeHour;
  final int wakeMinute;
  // ISO weekdays: 1 (Mon) .. 7 (Sun)
  final List<int> activeDays;

  final bool weekendEnabled;
  final int weekendBedHour;
  final int weekendBedMinute;
  final int weekendWakeHour;
  final int weekendWakeMinute;
  final List<int> weekendDays;

  final PuzzleType puzzleType;
  final PuzzleDifficulty puzzleDifficulty;

  final String? alarmToneUri;
  final String alarmToneTitle;
  final bool alarmSoundEnabled;
  final bool alarmVibrationEnabled;
  final bool volumeRampEnabled;
  final bool allowRepeatCallers;
  final bool autoLinkFirstClass;
  final int wakeLeadMinutes;
  final bool alarmAntiCheat;
  final bool allowPriorityConversations;
  final bool autoClassDnd;
  final int classLeadMinutes;
  final bool wakeUpCheckEnabled;
  final bool examWeekPause;
  final String themeMode;
  final String accentTheme;
  final String morningLaunchAction;
  final bool windDownMediaPause;
  final bool roommateSafeAlarm;
  final int roommateSafeGraceSeconds;
  final bool useExamBedtime;
  final int examBedHour;
  final int examBedMinute;
  final int examWakeHour;
  final int examWakeMinute;

  const NightSchedule({
    required this.enabled,
    required this.bedHour,
    required this.bedMinute,
    required this.wakeHour,
    required this.wakeMinute,
    required this.activeDays,
    this.weekendEnabled = false,
    this.weekendBedHour = 0,
    this.weekendBedMinute = 30,
    this.weekendWakeHour = 9,
    this.weekendWakeMinute = 0,
    this.weekendDays = const [6, 7],
    this.puzzleType = PuzzleType.math,
    this.puzzleDifficulty = PuzzleDifficulty.medium,
    this.alarmToneUri,
    this.alarmToneTitle = 'Default Alarm',
    this.alarmSoundEnabled = true,
    this.alarmVibrationEnabled = true,
    this.volumeRampEnabled = true,
    this.allowRepeatCallers = true,
    this.autoLinkFirstClass = false,
    this.wakeLeadMinutes = 60,
    this.alarmAntiCheat = true,
    this.allowPriorityConversations = false,
    this.autoClassDnd = false,
    this.classLeadMinutes = 15,
    this.wakeUpCheckEnabled = false,
    this.examWeekPause = false,
    this.themeMode = 'obsidianLime',
    this.accentTheme = 'electricLime',
    this.morningLaunchAction = 'none',
    this.windDownMediaPause = false,
    this.roommateSafeAlarm = false,
    this.roommateSafeGraceSeconds = 45,
    this.useExamBedtime = false,
    this.examBedHour = 23,
    this.examBedMinute = 30,
    this.examWakeHour = 7,
    this.examWakeMinute = 0,
  });

  factory NightSchedule.defaults() {
    return const NightSchedule(
      enabled: false,
      bedHour: 23,
      bedMinute: 0,
      wakeHour: 7,
      wakeMinute: 0,
      activeDays: [1, 2, 3, 4, 5],
      weekendEnabled: false,
      weekendBedHour: 0,
      weekendBedMinute: 30,
      weekendWakeHour: 9,
      weekendWakeMinute: 0,
      weekendDays: [6, 7],
      puzzleType: PuzzleType.math,
      puzzleDifficulty: PuzzleDifficulty.medium,
      alarmToneUri: null,
      alarmToneTitle: 'Default Alarm',
      alarmSoundEnabled: true,
      alarmVibrationEnabled: true,
      volumeRampEnabled: true,
      allowRepeatCallers: true,
    );
  }

  NightSchedule copyWith({
    bool? enabled,
    int? bedHour,
    int? bedMinute,
    int? wakeHour,
    int? wakeMinute,
    List<int>? activeDays,
    bool? weekendEnabled,
    int? weekendBedHour,
    int? weekendBedMinute,
    int? weekendWakeHour,
    int? weekendWakeMinute,
    List<int>? weekendDays,
    PuzzleType? puzzleType,
    PuzzleDifficulty? puzzleDifficulty,
    String? alarmToneUri,
    bool clearAlarmToneUri = false,
    String? alarmToneTitle,
    bool? alarmSoundEnabled,
    bool? alarmVibrationEnabled,
    bool? volumeRampEnabled,
    bool? allowRepeatCallers,
    bool? autoLinkFirstClass,
    int? wakeLeadMinutes,
    bool? alarmAntiCheat,
    bool? allowPriorityConversations,
    bool? autoClassDnd,
    int? classLeadMinutes,
    bool? wakeUpCheckEnabled,
    bool? examWeekPause,
    String? themeMode,
    String? accentTheme,
    String? morningLaunchAction,
    bool? windDownMediaPause,
    bool? roommateSafeAlarm,
    int? roommateSafeGraceSeconds,
    bool? useExamBedtime,
    int? examBedHour,
    int? examBedMinute,
    int? examWakeHour,
    int? examWakeMinute,
  }) {
    return NightSchedule(
      enabled: enabled ?? this.enabled,
      bedHour: bedHour ?? this.bedHour,
      bedMinute: bedMinute ?? this.bedMinute,
      wakeHour: wakeHour ?? this.wakeHour,
      wakeMinute: wakeMinute ?? this.wakeMinute,
      activeDays: activeDays ?? this.activeDays,
      weekendEnabled: weekendEnabled ?? this.weekendEnabled,
      weekendBedHour: weekendBedHour ?? this.weekendBedHour,
      weekendBedMinute: weekendBedMinute ?? this.weekendBedMinute,
      weekendWakeHour: weekendWakeHour ?? this.weekendWakeHour,
      weekendWakeMinute: weekendWakeMinute ?? this.weekendWakeMinute,
      weekendDays: weekendDays ?? this.weekendDays,
      puzzleType: puzzleType ?? this.puzzleType,
      puzzleDifficulty: puzzleDifficulty ?? this.puzzleDifficulty,
      alarmToneUri: clearAlarmToneUri ? null : (alarmToneUri ?? this.alarmToneUri),
      alarmToneTitle: alarmToneTitle ?? this.alarmToneTitle,
      alarmSoundEnabled: alarmSoundEnabled ?? this.alarmSoundEnabled,
      alarmVibrationEnabled:
          alarmVibrationEnabled ?? this.alarmVibrationEnabled,
      volumeRampEnabled: volumeRampEnabled ?? this.volumeRampEnabled,
      allowRepeatCallers: allowRepeatCallers ?? this.allowRepeatCallers,
      autoLinkFirstClass: autoLinkFirstClass ?? this.autoLinkFirstClass,
      wakeLeadMinutes: wakeLeadMinutes ?? this.wakeLeadMinutes,
      alarmAntiCheat: alarmAntiCheat ?? this.alarmAntiCheat,
      allowPriorityConversations:
          allowPriorityConversations ?? this.allowPriorityConversations,
      autoClassDnd: autoClassDnd ?? this.autoClassDnd,
      classLeadMinutes: classLeadMinutes ?? this.classLeadMinutes,
      wakeUpCheckEnabled: wakeUpCheckEnabled ?? this.wakeUpCheckEnabled,
      examWeekPause: examWeekPause ?? this.examWeekPause,
      themeMode: themeMode ?? this.themeMode,
      accentTheme: accentTheme ?? this.accentTheme,
      morningLaunchAction: morningLaunchAction ?? this.morningLaunchAction,
      windDownMediaPause: windDownMediaPause ?? this.windDownMediaPause,
      roommateSafeAlarm: roommateSafeAlarm ?? this.roommateSafeAlarm,
      roommateSafeGraceSeconds:
          roommateSafeGraceSeconds ?? this.roommateSafeGraceSeconds,
      useExamBedtime: useExamBedtime ?? this.useExamBedtime,
      examBedHour: examBedHour ?? this.examBedHour,
      examBedMinute: examBedMinute ?? this.examBedMinute,
      examWakeHour: examWakeHour ?? this.examWakeHour,
      examWakeMinute: examWakeMinute ?? this.examWakeMinute,
    );
  }

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'bedHour': bedHour,
        'bedMinute': bedMinute,
        'wakeHour': wakeHour,
        'wakeMinute': wakeMinute,
        'activeDays': activeDays,
        'weekendEnabled': weekendEnabled,
        'weekendBedHour': weekendBedHour,
        'weekendBedMinute': weekendBedMinute,
        'weekendWakeHour': weekendWakeHour,
        'weekendWakeMinute': weekendWakeMinute,
        'weekendDays': weekendDays,
        'puzzleType': puzzleType.name,
        'puzzleDifficulty': puzzleDifficulty.name,
        'alarmToneUri': alarmToneUri,
        'alarmToneTitle': alarmToneTitle,
        'alarmSoundEnabled': alarmSoundEnabled,
        'alarmVibrationEnabled': alarmVibrationEnabled,
        'volumeRampEnabled': volumeRampEnabled,
        'allowRepeatCallers': allowRepeatCallers,
        'autoLinkFirstClass': autoLinkFirstClass,
        'wakeLeadMinutes': wakeLeadMinutes,
        'alarmAntiCheat': alarmAntiCheat,
        'allowPriorityConversations': allowPriorityConversations,
        'autoClassDnd': autoClassDnd,
        'classLeadMinutes': classLeadMinutes,
        'wakeUpCheckEnabled': wakeUpCheckEnabled,
        'examWeekPause': examWeekPause,
        'themeMode': themeMode,
        'accentTheme': accentTheme,
        'morningLaunchAction': morningLaunchAction,
        'windDownMediaPause': windDownMediaPause,
        'roommateSafeAlarm': roommateSafeAlarm,
        'roommateSafeGraceSeconds': roommateSafeGraceSeconds,
        'useExamBedtime': useExamBedtime,
        'examBedHour': examBedHour,
        'examBedMinute': examBedMinute,
        'examWakeHour': examWakeHour,
        'examWakeMinute': examWakeMinute,
      };

  factory NightSchedule.fromJson(Map<String, dynamic> json) {
    final daysRaw = json['activeDays'] as List<dynamic>? ?? [1, 2, 3, 4, 5];
    final weekendDaysRaw = json['weekendDays'] as List<dynamic>? ?? [6, 7];
    final diffName = json['puzzleDifficulty'] as String? ?? 'medium';
    final rawTheme = json['themeMode'] as String? ?? 'obsidianLime';
    final safeTheme =
        rawTheme == 'amoledBlack' ? 'amoledBlack' : 'obsidianLime';

    return NightSchedule(
      enabled: json['enabled'] as bool? ?? false,
      bedHour: json['bedHour'] as int? ?? 23,
      bedMinute: json['bedMinute'] as int? ?? 0,
      wakeHour: json['wakeHour'] as int? ?? 7,
      wakeMinute: json['wakeMinute'] as int? ?? 0,
      activeDays: daysRaw.map((e) => e as int).toList()..sort(),
      weekendEnabled: json['weekendEnabled'] as bool? ?? false,
      weekendBedHour: json['weekendBedHour'] as int? ?? 0,
      weekendBedMinute: json['weekendBedMinute'] as int? ?? 30,
      weekendWakeHour: json['weekendWakeHour'] as int? ?? 9,
      weekendWakeMinute: json['weekendWakeMinute'] as int? ?? 0,
      weekendDays: weekendDaysRaw.map((e) => e as int).toList()..sort(),
      puzzleType: PuzzleType.math,
      puzzleDifficulty: PuzzleDifficulty.values.firstWhere(
        (e) => e.name == diffName,
        orElse: () => PuzzleDifficulty.medium,
      ),
      alarmToneUri: json['alarmToneUri'] as String?,
      alarmToneTitle: json['alarmToneTitle'] as String? ?? 'Default Alarm',
      alarmSoundEnabled: json['alarmSoundEnabled'] as bool? ?? true,
      alarmVibrationEnabled: json['alarmVibrationEnabled'] as bool? ?? true,
      volumeRampEnabled: json['volumeRampEnabled'] as bool? ?? true,
      allowRepeatCallers: json['allowRepeatCallers'] as bool? ?? true,
      autoLinkFirstClass: json['autoLinkFirstClass'] as bool? ?? false,
      wakeLeadMinutes: json['wakeLeadMinutes'] as int? ?? 60,
      alarmAntiCheat: json['alarmAntiCheat'] as bool? ?? true,
      allowPriorityConversations:
          json['allowPriorityConversations'] as bool? ?? false,
      autoClassDnd: json['autoClassDnd'] as bool? ?? false,
      classLeadMinutes: json['classLeadMinutes'] as int? ?? 15,
      wakeUpCheckEnabled: json['wakeUpCheckEnabled'] as bool? ?? false,
      examWeekPause: json['examWeekPause'] as bool? ?? false,
      themeMode: safeTheme,
      accentTheme: json['accentTheme'] as String? ?? 'electricLime',
      morningLaunchAction: json['morningLaunchAction'] as String? ?? 'none',
      windDownMediaPause: json['windDownMediaPause'] as bool? ?? false,
      roommateSafeAlarm: json['roommateSafeAlarm'] as bool? ?? false,
      roommateSafeGraceSeconds:
          (json['roommateSafeGraceSeconds'] as num?)?.toInt() ?? 45,
      useExamBedtime: json['useExamBedtime'] as bool? ?? false,
      examBedHour: json['examBedHour'] as int? ?? 23,
      examBedMinute: json['examBedMinute'] as int? ?? 30,
      examWakeHour: json['examWakeHour'] as int? ?? 7,
      examWakeMinute: json['examWakeMinute'] as int? ?? 0,
    );
  }

  String encode() => jsonEncode(toJson());

  static NightSchedule decode(String raw) =>
      NightSchedule.fromJson(jsonDecode(raw) as Map<String, dynamic>);

  static String formatTime(int hour, int minute) {
    final h = hour.toString().padLeft(2, '0');
    final m = minute.toString().padLeft(2, '0');
    return '$h:$m';
  }
}

class ScheduleProfile {
  final String id;
  final String name;
  final NightSchedule schedule;
  final List<ClassReminder> classes;

  const ScheduleProfile({
    required this.id,
    required this.name,
    required this.schedule,
    required this.classes,
  });

  ScheduleProfile copyWith({
    String? id,
    String? name,
    NightSchedule? schedule,
    List<ClassReminder>? classes,
  }) {
    return ScheduleProfile(
      id: id ?? this.id,
      name: name ?? this.name,
      schedule: schedule ?? this.schedule,
      classes: classes ?? this.classes,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'schedule': schedule.toJson(),
        'classes': classes.map((c) => c.toJson()).toList(),
      };

  factory ScheduleProfile.fromJson(Map<String, dynamic> json) {
    final schedMap = json['schedule'] as Map<String, dynamic>?;
    final classList = json['classes'] as List<dynamic>? ?? const [];
    return ScheduleProfile(
      id: json['id'] as String? ?? 'default',
      name: json['name'] as String? ?? 'Regular Semester',
      schedule: schedMap != null
          ? NightSchedule.fromJson(schedMap)
          : NightSchedule.defaults(),
      classes: classList
          .map((e) => ClassReminder.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class WhitelistedContact {
  final String id;
  final String name;
  final String phone;
  final String group;

  const WhitelistedContact({
    required this.id,
    required this.name,
    required this.phone,
    this.group = 'Family',
  });

  WhitelistedContact copyWith({
    String? id,
    String? name,
    String? phone,
    String? group,
  }) {
    return WhitelistedContact(
      id: id ?? this.id,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      group: group ?? this.group,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'phone': phone,
        'group': group,
      };

  factory WhitelistedContact.fromJson(Map<String, dynamic> json) {
    return WhitelistedContact(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      phone: json['phone'] as String? ?? '',
      group: json['group'] as String? ?? 'Family',
    );
  }
}

class SleepHistoryEntry {
  final String date;
  final String status;
  final String time;
  final int pickups;
  final int pickupMinutes;

  const SleepHistoryEntry({
    required this.date,
    required this.status,
    required this.time,
    this.pickups = 0,
    this.pickupMinutes = 0,
  });

  factory SleepHistoryEntry.fromJson(Map<String, dynamic> json) {
    return SleepHistoryEntry(
      date: json['date'] as String? ?? '',
      status: json['status'] as String? ?? '',
      time: json['time'] as String? ?? '',
      pickups: (json['pickups'] as num?)?.toInt() ?? 0,
      pickupMinutes: (json['pickupMinutes'] as num?)?.toInt() ?? 0,
    );
  }
}
