import 'dart:ui' show Rect;
import 'package:flutter_test/flutter_test.dart';
import 'package:final_project/models/class_reminder.dart';
import 'package:final_project/models/exam_item.dart';
import 'package:final_project/services/exam_ocr_service.dart';
import 'package:final_project/services/ics_export_service.dart';

void main() {
  group('ExamOcrService (Admit Card)', () {
    test('detects and parses COMSATS admit card extracting title, date, time, room, and seat no while ignoring footer', () {
      final lines = <ExamOcrLine>[
        // Document title
        const ExamOcrLine('ADMIT CARD', Rect.fromLTWH(430, 50, 140, 22)),
        const ExamOcrLine('MIDTERM EXAMINATIONS', Rect.fromLTWH(400, 74, 210, 20)),

        // Table header row
        const ExamOcrLine('S.#', Rect.fromLTWH(60, 220, 30, 20)),
        const ExamOcrLine('Course Code', Rect.fromLTWH(105, 220, 95, 20)),
        const ExamOcrLine('Course Title', Rect.fromLTWH(240, 220, 110, 20)),
        const ExamOcrLine('Date', Rect.fromLTWH(500, 220, 50, 20)),
        const ExamOcrLine('Time', Rect.fromLTWH(630, 220, 50, 20)),
        const ExamOcrLine('Room', Rect.fromLTWH(720, 220, 50, 20)),
        const ExamOcrLine('Seat No', Rect.fromLTWH(800, 220, 70, 20)),

        // Row 1
        const ExamOcrLine('1.', Rect.fromLTWH(60, 250, 18, 18)),
        const ExamOcrLine('CSC210', Rect.fromLTWH(105, 250, 65, 18)),
        const ExamOcrLine('Professional Practices', Rect.fromLTWH(240, 250, 160, 18)),
        const ExamOcrLine('13/04/2026 Mon', Rect.fromLTWH(500, 250, 115, 18)),
        const ExamOcrLine('02:15 PM', Rect.fromLTWH(630, 250, 70, 18)),
        const ExamOcrLine('G10', Rect.fromLTWH(720, 250, 35, 18)),
        const ExamOcrLine('C-1', Rect.fromLTWH(800, 250, 30, 18)),

        // Row 2
        const ExamOcrLine('5.', Rect.fromLTWH(60, 285, 18, 18)),
        const ExamOcrLine('CSC232', Rect.fromLTWH(105, 285, 65, 18)),
        const ExamOcrLine('Information Security', Rect.fromLTWH(240, 285, 150, 18)),
        const ExamOcrLine('20/04/2026 Mon', Rect.fromLTWH(500, 285, 115, 18)),
        const ExamOcrLine('09:15 AM', Rect.fromLTWH(630, 285, 70, 18)),
        const ExamOcrLine('F04', Rect.fromLTWH(720, 285, 35, 18)),
        const ExamOcrLine('A-4', Rect.fromLTWH(800, 285, 30, 18)),

        // Footer (must be ignored!)
        const ExamOcrLine('Note: Column A starts from left, facing the board.', Rect.fromLTWH(60, 340, 320, 18)),
        const ExamOcrLine('Printed On April 13, 2026, 07:04:34am', Rect.fromLTWH(60, 375, 260, 18)),
      ];

      expect(ExamOcrService.looksLikeExamDateSheet(lines), isTrue);

      final result = ExamOcrService.parseLines(lines, imageWidth: 920);
      expect(result.exams.length, 2);

      expect(result.exams[0].title, 'Professional Practices');
      expect(result.exams[0].date, '2026-04-13');
      expect(result.exams[0].hour, 14);
      expect(result.exams[0].minute, 15);
      expect(result.exams[0].room, 'G10');
      expect(result.exams[0].seatNo, 'C-1');

      expect(result.exams[1].title, 'Information Security');
      expect(result.exams[1].date, '2026-04-20');
      expect(result.exams[1].hour, 9);
      expect(result.exams[1].minute, 15);
      expect(result.exams[1].room, 'F04');
      expect(result.exams[1].seatNo, 'A-4');

      // Exams must NOT be marked as makeup classes
      final synced = result.exams[0].toClassReminder();
      expect(synced.isExam, isTrue);
      expect(synced.isMakeup, isFalse);
    });
  });

  group('IcsExportService', () {
    test('exports recurring classes, exams with room & seat, and deadlines into valid VCALENDAR', () {
      final ics = IcsExportService.generateIcs(
        classes: const [
          ClassReminder(
            id: 'c1',
            title: 'Data Structures',
            room: 'F-02',
            hour: 8,
            minute: 30,
            endHour: 10,
            endMinute: 0,
            days: [1, 3],
          ),
        ],
        exams: const [
          ExamItem(
            id: 'e1',
            title: 'Operating Systems',
            date: '2026-04-16',
            hour: 14,
            minute: 15,
            room: 'G03',
            seatNo: 'F-3',
          ),
        ],
        deadlines: const [
          DeadlineItem(
            id: 'd1',
            title: 'Lab 4 Report',
            course: 'CSC303',
            dueDate: '2026-04-10',
            dueHour: 23,
            dueMinute: 59,
          ),
        ],
        referenceDate: DateTime(2026, 4, 1, 8, 0),
      );

      expect(ics, contains('BEGIN:VCALENDAR'));
      expect(ics, contains('END:VCALENDAR'));
      expect(ics, contains('SUMMARY:Data Structures'));
      expect(ics, contains('RRULE:FREQ=WEEKLY;BYDAY=MO,WE'));
      expect(ics, contains('SUMMARY:EXAM: Operating Systems'));
      expect(ics, contains('LOCATION:G03  •  Seat F-3'));
      expect(ics, contains('SUMMARY:DUE: Lab 4 Report'));
    });
  });
}
