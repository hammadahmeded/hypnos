import 'dart:convert';

class ClassReminder {
  final String id;
  final String title;
  final String room;
  final int hour;
  final int minute;
  final int endHour;
  final int endMinute;
  // ISO weekdays: 1 (Mon) .. 7 (Sun)
  final List<int> days;
  final bool enabled;

  /// If set (YYYY-MM-DD), this is a one-off Makeup class or Exam on that exact date.
  final String? specificDate;

  /// True when this entry represents an exam (never labeled as a Makeup class).
  final bool _isExam;
  bool get isExam => _isExam || id.startsWith('exam_');

  /// If set (YYYY-MM-DD), this recurring class is temporarily cancelled on that date only.
  final String? cancelledDate;

  /// If set (YYYY-MM-DD), this class is temporarily moved to overrideHour/Minute/Room on that date only.
  final String? overrideDate;
  final int? overrideHour;
  final int? overrideMinute;
  final int? overrideEndHour;
  final int? overrideEndMinute;
  final String? overrideRoom;

  const ClassReminder({
    required this.id,
    required this.title,
    required this.room,
    required this.hour,
    required this.minute,
    int? endHour,
    int? endMinute,
    required this.days,
    this.enabled = true,
    this.specificDate,
    bool isExam = false,
    this.cancelledDate,
    this.overrideDate,
    this.overrideHour,
    this.overrideMinute,
    this.overrideEndHour,
    this.overrideEndMinute,
    this.overrideRoom,
  })  : _isExam = isExam,
        endHour = endHour ?? ((hour * 60 + minute + 60) ~/ 60) % 24,
        endMinute = endMinute ?? (hour * 60 + minute + 60) % 60;

  bool get isMakeup => !isExam && specificDate != null && specificDate!.isNotEmpty;

  static String dateKey(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static String todayKey() => dateKey(DateTime.now());

  bool isCancelledOn(String dKey) => cancelledDate == dKey;

  bool isMovedOn(String dKey) => overrideDate == dKey;

  bool occursOnDate(DateTime dt) {
    final key = dateKey(dt);
    if (specificDate != null && specificDate!.isNotEmpty) {
      return specificDate == key;
    }
    return days.contains(dt.weekday);
  }

  int effectiveHour(String dKey) =>
      (overrideDate == dKey && overrideHour != null) ? overrideHour! : hour;

  int effectiveMinute(String dKey) =>
      (overrideDate == dKey && overrideMinute != null) ? overrideMinute! : minute;

  int effectiveEndHour(String dKey) =>
      (overrideDate == dKey && overrideEndHour != null)
          ? overrideEndHour!
          : endHour;

  int effectiveEndMinute(String dKey) =>
      (overrideDate == dKey && overrideEndMinute != null)
          ? overrideEndMinute!
          : endMinute;

  String effectiveRoom(String dKey) =>
      (overrideDate == dKey &&
              overrideRoom != null &&
              overrideRoom!.isNotEmpty)
          ? overrideRoom!
          : room;

  int get startTotalMinutes => hour * 60 + minute;

  int get endTotalMinutes {
    final end = endHour * 60 + endMinute;
    return end > startTotalMinutes ? end : startTotalMinutes + 60;
  }

  int effectiveStartMinutes(String dKey) =>
      effectiveHour(dKey) * 60 + effectiveMinute(dKey);

  int effectiveEndMinutes(String dKey) {
    final s = effectiveStartMinutes(dKey);
    final e = effectiveEndHour(dKey) * 60 + effectiveEndMinute(dKey);
    return e > s ? e : s + 60;
  }

  ClassReminder copyWith({
    String? id,
    String? title,
    String? room,
    int? hour,
    int? minute,
    int? endHour,
    int? endMinute,
    List<int>? days,
    bool? enabled,
    String? specificDate,
    bool clearSpecificDate = false,
    bool? isExam,
    String? cancelledDate,
    bool clearCancelledDate = false,
    String? overrideDate,
    bool clearOverride = false,
    int? overrideHour,
    int? overrideMinute,
    int? overrideEndHour,
    int? overrideEndMinute,
    String? overrideRoom,
  }) {
    return ClassReminder(
      id: id ?? this.id,
      title: title ?? this.title,
      room: room ?? this.room,
      hour: hour ?? this.hour,
      minute: minute ?? this.minute,
      endHour: endHour ?? this.endHour,
      endMinute: endMinute ?? this.endMinute,
      days: days ?? this.days,
      enabled: enabled ?? this.enabled,
      specificDate:
          clearSpecificDate ? null : (specificDate ?? this.specificDate),
      isExam: isExam ?? this.isExam,
      cancelledDate:
          clearCancelledDate ? null : (cancelledDate ?? this.cancelledDate),
      overrideDate:
          clearOverride ? null : (overrideDate ?? this.overrideDate),
      overrideHour:
          clearOverride ? null : (overrideHour ?? this.overrideHour),
      overrideMinute:
          clearOverride ? null : (overrideMinute ?? this.overrideMinute),
      overrideEndHour:
          clearOverride ? null : (overrideEndHour ?? this.overrideEndHour),
      overrideEndMinute:
          clearOverride ? null : (overrideEndMinute ?? this.overrideEndMinute),
      overrideRoom:
          clearOverride ? null : (overrideRoom ?? this.overrideRoom),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'room': room,
        'hour': hour,
        'minute': minute,
        'endHour': endHour,
        'endMinute': endMinute,
        'days': days,
        'enabled': enabled,
        'specificDate': specificDate,
        'isExam': isExam,
        'cancelledDate': cancelledDate,
        'overrideDate': overrideDate,
        'overrideHour': overrideHour,
        'overrideMinute': overrideMinute,
        'overrideEndHour': overrideEndHour,
        'overrideEndMinute': overrideEndMinute,
        'overrideRoom': overrideRoom,
      };

  factory ClassReminder.fromJson(Map<String, dynamic> json) {
    final daysRaw = json['days'] as List<dynamic>? ?? [1, 2, 3, 4, 5];
    final h = json['hour'] as int? ?? 9;
    final m = json['minute'] as int? ?? 0;
    final defaultEndMin = h * 60 + m + 60;
    return ClassReminder(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? 'Class',
      room: json['room'] as String? ?? '',
      hour: h,
      minute: m,
      endHour: json['endHour'] as int? ?? (defaultEndMin ~/ 60) % 24,
      endMinute: json['endMinute'] as int? ?? defaultEndMin % 60,
      days: daysRaw.map((e) => e as int).toList()..sort(),
      enabled: json['enabled'] as bool? ?? true,
      specificDate: json['specificDate'] as String?,
      isExam: json['isExam'] as bool? ?? false,
      cancelledDate: json['cancelledDate'] as String?,
      overrideDate: json['overrideDate'] as String?,
      overrideHour: json['overrideHour'] as int?,
      overrideMinute: json['overrideMinute'] as int?,
      overrideEndHour: json['overrideEndHour'] as int?,
      overrideEndMinute: json['overrideEndMinute'] as int?,
      overrideRoom: json['overrideRoom'] as String?,
    );
  }

  static String encodeList(List<ClassReminder> items) {
    return jsonEncode(items.map((e) => e.toJson()).toList());
  }

  static List<ClassReminder> decodeList(String raw) {
    final list = jsonDecode(raw) as List<dynamic>;
    return list
        .map((e) => ClassReminder.fromJson(e as Map<String, dynamic>))
        .toList();
  }
}
