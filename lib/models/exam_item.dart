import 'dart:convert';
import 'class_reminder.dart';

class ExamItem {
  final String id;
  final String title;
  /// ISO date string YYYY-MM-DD
  final String date;
  final int hour;
  final int minute;
  final int durationMinutes;
  /// Exam room (e.g. "G10", "F01", "B25")
  final String room;
  /// Seat number (e.g. "C-1", "F-5", "A-4")
  final String seatNo;

  const ExamItem({
    required this.id,
    required this.title,
    required this.date,
    required this.hour,
    required this.minute,
    this.durationMinutes = 180,
    this.room = '',
    this.seatNo = '',
  });

  DateTime? get startDateTime {
    final parts = date.split('-');
    if (parts.length != 3) return null;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return null;
    return DateTime(y, m, d, hour, minute);
  }

  DateTime? get endDateTime {
    final s = startDateTime;
    if (s == null) return null;
    return s.add(Duration(minutes: durationMinutes));
  }

  bool isFinishedAt(DateTime now) {
    final end = endDateTime;
    if (end == null) return false;
    return now.isAfter(end);
  }

  bool isOngoingAt(DateTime now) {
    final s = startDateTime;
    final e = endDateTime;
    if (s == null || e == null) return false;
    return !now.isBefore(s) && now.isBefore(e);
  }

  String formattedTime() {
    final h = hour.toString().padLeft(2, '0');
    final m = minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  String formattedDateShort() {
    final dt = startDateTime;
    if (dt == null) return date;
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return '${weekdays[dt.weekday - 1]}, ${dt.day.toString().padLeft(2, '0')} ${months[dt.month - 1]} ${dt.year % 100}';
  }

  String get venueLabel {
    final r = room.trim();
    final s = seatNo.trim();
    if (r.isNotEmpty && s.isNotEmpty) return '$r  •  Seat $s';
    if (r.isNotEmpty) return 'Room $r';
    if (s.isNotEmpty) return 'Seat $s';
    return 'Exam';
  }

  String countdownLabel([DateTime? reference]) {
    final now = reference ?? DateTime.now();
    final start = startDateTime;
    final end = endDateTime;
    if (start == null || end == null) return '';
    if (now.isAfter(end)) return 'Completed';
    if (!now.isBefore(start) && now.isBefore(end)) return 'In progress';
    final diff = start.difference(now);
    if (diff.inDays >= 1) {
      final remHours = diff.inHours % 24;
      return remHours > 0 ? 'in ${diff.inDays}d ${remHours}h' : 'in ${diff.inDays}d';
    }
    if (diff.inHours >= 1) {
      final remMin = diff.inMinutes % 60;
      return remMin > 0 ? 'in ${diff.inHours}h ${remMin}m' : 'in ${diff.inHours}h';
    }
    return 'in ${diff.inMinutes.clamp(1, 59)}m';
  }

  /// Converts this exam into a one-off [ClassReminder] flagged with `isExam: true`
  /// so native alarms, auto-link wake-up, and widgets stay synchronized without
  /// ever marking the exam as a Makeup class.
  ClassReminder toClassReminder() {
    final endTotal = (hour * 60 + minute + durationMinutes) % (24 * 60);
    final dt = startDateTime;
    final weekday = dt?.weekday ?? 1;
    return ClassReminder(
      id: 'exam_$id',
      title: title,
      room: venueLabel,
      hour: hour,
      minute: minute,
      endHour: endTotal ~/ 60,
      endMinute: endTotal % 60,
      days: [weekday],
      enabled: true,
      specificDate: date,
      isExam: true,
    );
  }

  ExamItem copyWith({
    String? id,
    String? title,
    String? date,
    int? hour,
    int? minute,
    int? durationMinutes,
    String? room,
    String? seatNo,
  }) {
    return ExamItem(
      id: id ?? this.id,
      title: title ?? this.title,
      date: date ?? this.date,
      hour: hour ?? this.hour,
      minute: minute ?? this.minute,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      room: room ?? this.room,
      seatNo: seatNo ?? this.seatNo,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'date': date,
        'hour': hour,
        'minute': minute,
        'durationMinutes': durationMinutes,
        'room': room,
        'seatNo': seatNo,
        // Keep 'slot' populated for native Android widget compatibility
        'slot': venueLabel,
      };

  factory ExamItem.fromJson(Map<String, dynamic> json) {
    final legacySlot = json['slot'] as String? ?? '';
    return ExamItem(
      id: json['id'] as String? ??
          DateTime.now().millisecondsSinceEpoch.toString(),
      title: json['title'] as String? ?? 'Exam',
      date: json['date'] as String? ?? ClassReminder.todayKey(),
      hour: (json['hour'] as num?)?.toInt() ?? 9,
      minute: (json['minute'] as num?)?.toInt() ?? 0,
      durationMinutes: (json['durationMinutes'] as num?)?.toInt() ?? 180,
      room: json['room'] as String? ?? '',
      seatNo: (json['seatNo'] as String?) ?? legacySlot,
    );
  }

  static String encodeList(List<ExamItem> items) =>
      jsonEncode(items.map((e) => e.toJson()).toList());

  static List<ExamItem> decodeList(String raw) {
    final list = jsonDecode(raw) as List<dynamic>;
    return list
        .map((e) => ExamItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }
}

class DeadlineItem {
  final String id;
  final String title;
  final String course;
  /// ISO date string YYYY-MM-DD
  final String dueDate;
  final int dueHour;
  final int dueMinute;
  final bool completed;

  const DeadlineItem({
    required this.id,
    required this.title,
    this.course = '',
    required this.dueDate,
    this.dueHour = 23,
    this.dueMinute = 59,
    this.completed = false,
  });

  DateTime? get dueDateTime {
    final parts = dueDate.split('-');
    if (parts.length != 3) return null;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return null;
    return DateTime(y, m, d, dueHour, dueMinute);
  }

  bool isOverdueAt(DateTime now) {
    if (completed) return false;
    final dt = dueDateTime;
    return dt != null && now.isAfter(dt);
  }

  bool isDueOnDate(String dateKey) => dueDate == dateKey;

  String formattedTime() {
    final h = dueHour.toString().padLeft(2, '0');
    final m = dueMinute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  String countdownLabel([DateTime? reference]) {
    if (completed) return 'Done';
    final now = reference ?? DateTime.now();
    final dt = dueDateTime;
    if (dt == null) return dueDate;
    if (now.isAfter(dt)) return 'Overdue';
    final diff = dt.difference(now);
    if (diff.inDays >= 1) {
      return 'in ${diff.inDays}d';
    }
    if (diff.inHours >= 1) {
      return 'in ${diff.inHours}h';
    }
    return 'in ${diff.inMinutes.clamp(1, 59)}m';
  }

  DeadlineItem copyWith({
    String? id,
    String? title,
    String? course,
    String? dueDate,
    int? dueHour,
    int? dueMinute,
    bool? completed,
  }) {
    return DeadlineItem(
      id: id ?? this.id,
      title: title ?? this.title,
      course: course ?? this.course,
      dueDate: dueDate ?? this.dueDate,
      dueHour: dueHour ?? this.dueHour,
      dueMinute: dueMinute ?? this.dueMinute,
      completed: completed ?? this.completed,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'course': course,
        'dueDate': dueDate,
        'dueHour': dueHour,
        'dueMinute': dueMinute,
        'completed': completed,
      };

  factory DeadlineItem.fromJson(Map<String, dynamic> json) {
    return DeadlineItem(
      id: json['id'] as String? ??
          DateTime.now().millisecondsSinceEpoch.toString(),
      title: json['title'] as String? ?? 'Deadline',
      course: json['course'] as String? ?? '',
      dueDate: json['dueDate'] as String? ?? ClassReminder.todayKey(),
      dueHour: (json['dueHour'] as num?)?.toInt() ?? 23,
      dueMinute: (json['dueMinute'] as num?)?.toInt() ?? 59,
      completed: json['completed'] as bool? ?? false,
    );
  }

  static String encodeList(List<DeadlineItem> items) =>
      jsonEncode(items.map((e) => e.toJson()).toList());

  static List<DeadlineItem> decodeList(String raw) {
    final list = jsonDecode(raw) as List<dynamic>;
    return list
        .map((e) => DeadlineItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }
}
