import '../models/class_reminder.dart';

class FreeSlot {
  /// ISO weekday: 1 (Mon) .. 7 (Sun)
  final int isoDay;
  final int startMinutes;
  final int endMinutes;

  const FreeSlot({
    required this.isoDay,
    required this.startMinutes,
    required this.endMinutes,
  });

  int get durationMinutes => endMinutes - startMinutes;

  String get timeRangeLabel {
    String fmt(int mins) {
      final h = (mins ~/ 60).toString().padLeft(2, '0');
      final m = (mins % 60).toString().padLeft(2, '0');
      return '$h:$m';
    }

    return '${fmt(startMinutes)} – ${fmt(endMinutes)}';
  }

  String get durationLabel {
    final h = durationMinutes ~/ 60;
    final m = durationMinutes % 60;
    if (h > 0 && m > 0) return '${h}h ${m}m';
    if (h > 0) return '${h}h';
    return '${m}m';
  }
}

class FreeTogetherService {
  /// Computes shared free time intervals across Mon–Fri (08:30 to 16:30)
  /// where EVERY provided timetable has no scheduled class, filtering out
  /// tiny gaps shorter than [minGapMinutes].
  static Map<int, List<FreeSlot>> computeSharedFreeSlots({
    required List<List<ClassReminder>> timetables,
    int campusStartMin = 8 * 60 + 30, // 08:30
    int campusEndMin = 16 * 60 + 30, // 16:30
    int minGapMinutes = 25,
    List<int> days = const [1, 2, 3, 4, 5],
  }) {
    final result = <int, List<FreeSlot>>{};

    for (final day in days) {
      final busy = <(int, int)>[];
      for (final table in timetables) {
        for (final c in table) {
          if (!c.enabled || c.isMakeup || c.isExam) continue;
          if (!c.days.contains(day)) continue;
          final s = c.startTotalMinutes.clamp(campusStartMin, campusEndMin);
          final e = c.endTotalMinutes.clamp(campusStartMin, campusEndMin);
          if (e > s) {
            busy.add((s, e));
          }
        }
      }

      busy.sort((a, b) => a.$1.compareTo(b.$1));

      // Merge overlapping busy intervals
      final merged = <(int, int)>[];
      for (final interval in busy) {
        if (merged.isEmpty || interval.$1 > merged.last.$2) {
          merged.add(interval);
        } else {
          final last = merged.removeLast();
          merged.add((
            last.$1,
            interval.$2 > last.$2 ? interval.$2 : last.$2,
          ));
        }
      }

      // Complement of merged busy intervals inside [campusStartMin, campusEndMin]
      final free = <FreeSlot>[];
      int cursor = campusStartMin;
      for (final b in merged) {
        if (b.$1 - cursor >= minGapMinutes) {
          free.add(FreeSlot(
            isoDay: day,
            startMinutes: cursor,
            endMinutes: b.$1,
          ));
        }
        if (b.$2 > cursor) cursor = b.$2;
      }
      if (campusEndMin - cursor >= minGapMinutes) {
        free.add(FreeSlot(
          isoDay: day,
          startMinutes: cursor,
          endMinutes: campusEndMin,
        ));
      }

      result[day] = free;
    }

    return result;
  }
}
