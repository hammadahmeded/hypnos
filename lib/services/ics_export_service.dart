import '../models/class_reminder.dart';
import '../models/exam_item.dart';

class IcsExportService {
  static const _icsDays = ['MO', 'TU', 'WE', 'TH', 'FR', 'SA', 'SU'];

  /// Generates a standard RFC 5545 iCalendar (.ics) string for recurring
  /// classes, one-off makeup classes, exams, and upcoming deadlines.
  static String generateIcs({
    required List<ClassReminder> classes,
    List<ExamItem> exams = const [],
    List<DeadlineItem> deadlines = const [],
    DateTime? referenceDate,
  }) {
    final now = referenceDate ?? DateTime.now();
    final dtStamp = _formatUtc(now.toUtc());
    final buf = StringBuffer()
      ..writeln('BEGIN:VCALENDAR')
      ..writeln('VERSION:2.0')
      ..writeln('PRODID:-//Hypnos by H&J//Student Schedule 1.0.2.0//EN')
      ..writeln('CALSCALE:GREGORIAN')
      ..writeln('METHOD:PUBLISH')
      ..writeln('X-WR-CALNAME:Hypnos Schedule');

    // 1. Classes (recurring & makeup)
    for (final c in classes) {
      if (!c.enabled) continue;
      if (c.isMakeup && c.specificDate != null) {
        final parts = c.specificDate!.split('-');
        if (parts.length != 3) continue;
        final y = int.tryParse(parts[0]);
        final m = int.tryParse(parts[1]);
        final d = int.tryParse(parts[2]);
        if (y == null || m == null || d == null) continue;
        final start = DateTime(y, m, d, c.hour, c.minute);
        final end = DateTime(y, m, d, c.endHour, c.endMinute);
        final safeEnd =
            end.isAfter(start) ? end : start.add(const Duration(hours: 1));
        _writeEvent(
          buf,
          uid: 'class-makeup-${c.id}@hypnos.hj',
          dtStamp: dtStamp,
          start: start,
          end: safeEnd,
          summary: '${c.title} (Makeup)',
          location: c.room,
          description: 'Hypnos one-time makeup class',
        );
      } else if (c.days.isNotEmpty) {
        final sortedDays = List<int>.from(c.days)..sort();
        final byDay = sortedDays
            .where((d) => d >= 1 && d <= 7)
            .map((d) => _icsDays[d - 1])
            .join(',');
        if (byDay.isEmpty) continue;

        final firstDate = _nextOccurrenceOfWeekday(now, sortedDays.first);
        final start = DateTime(
          firstDate.year,
          firstDate.month,
          firstDate.day,
          c.hour,
          c.minute,
        );
        final end = DateTime(
          firstDate.year,
          firstDate.month,
          firstDate.day,
          c.endHour,
          c.endMinute,
        );
        final safeEnd =
            end.isAfter(start) ? end : start.add(const Duration(hours: 1));
        _writeEvent(
          buf,
          uid: 'class-${c.id}@hypnos.hj',
          dtStamp: dtStamp,
          start: start,
          end: safeEnd,
          summary: c.title,
          location: c.room,
          description: 'Hypnos recurring university class',
          rrule: 'FREQ=WEEKLY;BYDAY=$byDay',
        );
      }
    }

    // 2. Exams
    for (final e in exams) {
      final start = e.startDateTime;
      final end = e.endDateTime;
      if (start == null || end == null) continue;
      _writeEvent(
        buf,
        uid: 'exam-${e.id}@hypnos.hj',
        dtStamp: dtStamp,
        start: start,
        end: end,
        summary: 'EXAM: ${e.title}',
        location: e.venueLabel,
        description: 'Hypnos Exam Schedule',
      );
    }

    // 3. Deadlines
    for (final d in deadlines) {
      if (d.completed) continue;
      final due = d.dueDateTime;
      if (due == null) continue;
      final start = due.subtract(const Duration(minutes: 30));
      _writeEvent(
        buf,
        uid: 'deadline-${d.id}@hypnos.hj',
        dtStamp: dtStamp,
        start: start,
        end: due,
        summary: 'DUE: ${d.title}',
        location: d.course,
        description: 'Hypnos Assignment / Deadline',
      );
    }

    buf.writeln('END:VCALENDAR');
    return buf.toString();
  }

  static void _writeEvent(
    StringBuffer buf, {
    required String uid,
    required String dtStamp,
    required DateTime start,
    required DateTime end,
    required String summary,
    String location = '',
    String description = '',
    String? rrule,
  }) {
    buf
      ..writeln('BEGIN:VEVENT')
      ..writeln('UID:$uid')
      ..writeln('DTSTAMP:$dtStamp')
      ..writeln('DTSTART:${_formatLocal(start)}')
      ..writeln('DTEND:${_formatLocal(end)}')
      ..writeln('SUMMARY:${_escape(summary)}');
    if (location.trim().isNotEmpty) {
      buf.writeln('LOCATION:${_escape(location.trim())}');
    }
    if (description.trim().isNotEmpty) {
      buf.writeln('DESCRIPTION:${_escape(description.trim())}');
    }
    if (rrule != null && rrule.isNotEmpty) {
      buf.writeln('RRULE:$rrule');
    }
    buf.writeln('END:VEVENT');
  }

  static DateTime _nextOccurrenceOfWeekday(DateTime from, int isoWeekday) {
    final diff = (isoWeekday - from.weekday + 7) % 7;
    return DateTime(from.year, from.month, from.day).add(Duration(days: diff));
  }

  static String _formatLocal(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    final h = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    final s = dt.second.toString().padLeft(2, '0');
    return '$y$m${d}T$h$min$s';
  }

  static String _formatUtc(DateTime dt) => '${_formatLocal(dt)}Z';

  static String _escape(String value) {
    return value
        .replaceAll('\\', '\\\\')
        .replaceAll('\n', '\\n')
        .replaceAll(',', '\\,')
        .replaceAll(';', '\\;');
  }
}
