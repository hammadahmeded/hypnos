import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import '../models/class_reminder.dart';
import '../models/exam_item.dart';
import 'exam_ocr_service.dart';

class TimetableScanResult {
  final List<ClassReminder> classes;
  final int daysDetected;
  final int slotsDetected;
  final String? warning;
  final bool detectedExamSheet;
  final List<ExamItem> detectedExams;

  const TimetableScanResult({
    required this.classes,
    required this.daysDetected,
    required this.slotsDetected,
    this.warning,
    this.detectedExamSheet = false,
    this.detectedExams = const [],
  });
}

class _OcrLine {
  final String text;
  final Rect box;

  const _OcrLine(this.text, this.box);
}

class _DayRow {
  final int isoDay;
  final double centerY;
  double top;
  double bottom;

  _DayRow({
    required this.isoDay,
    required this.centerY,
    required this.top,
    required this.bottom,
  });
}

class _TimeSlot {
  final int hour;
  final int minute;
  final int endHour;
  final int endMinute;
  final double left;
  final double right;

  double get centerX => (left + right) / 2;
  double get width => right - left;

  const _TimeSlot({
    required this.hour,
    required this.minute,
    required this.endHour,
    required this.endMinute,
    required this.left,
    required this.right,
  });
}

class TimetableOcrService {
  static final _timeRangeRegex = RegExp(
    r'(\d{1,2})\s*[:.]\s*(\d{2})\s*[-–—~to]+\s*(\d{1,2})\s*[:.]\s*(\d{2})',
    caseSensitive: false,
  );

  static final _roomRegex = RegExp(
    r'^(?:[A-Z]{1,3}-\d{1,3}(?:\s*\([^)]+\))?|Lab[-\s]?\d+(?:\s*\([^)]+\))?|\d{2,4}[A-Z]?|(?:Room|Rm|CR|LT)\s*[-:]?\s*[A-Z0-9-]+)$',
    caseSensitive: false,
  );

  static final _embeddedLabRegex = RegExp(
    r'\b(Lab[-\s]?\d+(?:\s*\([^)]+\))?)',
    caseSensitive: false,
  );

  static final _instructorRegex = RegExp(
    r'^(?:Mr\.?|Ms\.?|Mrs\.?|Miss|Dr\.?|Prof\.?|Engr\.?|Sir|Madam|Syed)\b',
    caseSensitive: false,
  );

  static int? _parseDay(String raw) {
    final clean = raw.trim().toLowerCase().replaceAll(RegExp(r'[^a-z]'), '');
    if (clean.isEmpty) return null;
    if (clean == 'mo' || clean == 'mon' || clean == 'monday') return 1;
    if (clean == 'tu' || clean == 'tue' || clean == 'tues' || clean == 'tuesday') return 2;
    if (clean == 'we' || clean == 'wed' || clean == 'wednesday') return 3;
    if (clean == 'th' || clean == 'thu' || clean == 'thur' || clean == 'thurs' || clean == 'thursday') return 4;
    if (clean == 'fr' || clean == 'fri' || clean == 'friday') return 5;
    if (clean == 'sa' || clean == 'sat' || clean == 'saturday') return 6;
    if (clean == 'su' || clean == 'sun' || clean == 'sunday') return 7;
    return null;
  }

  /// Scans a local timetable image completely offline using ML Kit + grid geometry.
  static Future<TimetableScanResult> scanImage(String imagePath) async {
    final file = File(imagePath);
    final bytes = await file.readAsBytes();

    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    final image = frame.image;
    final imgW = image.width;
    final imgH = image.height;
    final byteData = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    image.dispose();

    final inputImage = InputImage.fromFilePath(imagePath);
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);

    final List<_OcrLine> lines = [];
    try {
      final recognized = await recognizer.processImage(inputImage);
      for (final block in recognized.blocks) {
        for (final line in block.lines) {
          final t = line.text.trim();
          if (t.isNotEmpty) {
            lines.add(_OcrLine(t, line.boundingBox));
          }
        }
      }
    } finally {
      await recognizer.close();
    }

    if (lines.isEmpty) {
      return const TimetableScanResult(
        classes: [],
        daysDetected: 0,
        slotsDetected: 0,
        warning: 'No text could be detected in this image.',
      );
    }

    // 0. Auto-detect if user accidentally uploaded an Exam Date Sheet
    final examOcrLines =
        lines.map((l) => ExamOcrLine(l.text, l.box)).toList();
    if (ExamOcrService.looksLikeExamDateSheet(examOcrLines)) {
      final examRes = ExamOcrService.parseLines(
        examOcrLines,
        imageWidth: imgW.toDouble(),
      );
      if (examRes.exams.isNotEmpty) {
        return TimetableScanResult(
          classes: const [],
          daysDetected: 0,
          slotsDetected: 0,
          detectedExamSheet: true,
          detectedExams: examRes.exams,
        );
      }
    }

    // 1. Detect Day rows on the left side
    final dayCandidates = <_DayRow>[];
    for (final l in lines) {
      if (l.box.center.dx < imgW * 0.18) {
        final day = _parseDay(l.text);
        if (day != null) {
          // Avoid duplicate day detections
          if (!dayCandidates.any((d) => d.isoDay == day)) {
            dayCandidates.add(_DayRow(
              isoDay: day,
              centerY: l.box.center.dy,
              top: l.box.top,
              bottom: l.box.bottom,
            ));
          }
        }
      }
    }
    dayCandidates.sort((a, b) => a.centerY.compareTo(b.centerY));

    if (dayCandidates.isEmpty) {
      return const TimetableScanResult(
        classes: [],
        daysDetected: 0,
        slotsDetected: 0,
        warning: 'Could not find day labels (Mo, Tu, We, Th, Fr) on the left.',
      );
    }

    // 2. Detect horizontal grid lines from RGBA pixels
    final hLines = byteData != null
        ? _detectHorizontalGridLines(byteData, imgW, imgH)
        : <double>[];

    _assignRowBounds(dayCandidates, hLines, imgH.toDouble());

    final firstRowTop = dayCandidates.first.top;

    // 3. Detect Time slots in the header (above firstRowTop)
    final detectedSlots = <_TimeSlot>[];
    for (final l in lines) {
      if (l.box.center.dy < firstRowTop + 8) {
        final matches = _timeRangeRegex.allMatches(l.text).toList();
        if (matches.isEmpty) continue;
        final textLen = math.max(1, l.text.length);
        for (final match in matches) {
          final sh = int.tryParse(match.group(1)!) ?? 0;
          final sm = int.tryParse(match.group(2)!) ?? 0;
          final eh = int.tryParse(match.group(3)!) ?? 0;
          final em = int.tryParse(match.group(4)!) ?? 0;
          if (sh >= 6 && sh <= 22 && sm < 60 && eh >= 6 && eh <= 23 && em < 60) {
            final startFrac = match.start / textLen;
            final endFrac = match.end / textLen;
            final segLeft = l.box.left + l.box.width * startFrac;
            final segRight = l.box.left + l.box.width * endFrac;
            detectedSlots.add(_TimeSlot(
              hour: sh,
              minute: sm,
              endHour: eh,
              endMinute: em,
              left: segLeft,
              right: segRight,
            ));
          }
        }
      }
    }
    detectedSlots.sort((a, b) => a.centerX.compareTo(b.centerX));

    // Estimate table left & right edges
    final dayLabelMaxRight = dayCandidates
        .map((d) => lines
            .where((l) => l.box.center.dx < imgW * 0.18 && _parseDay(l.text) == d.isoDay)
            .map((l) => l.box.right)
            .fold<double>(0, math.max))
        .fold<double>(0, math.max);

    final slots = _buildCompleteTimeGrid(
      detectedSlots,
      dayLabelMaxRight > 0 ? dayLabelMaxRight + 6 : imgW * 0.08,
      imgW.toDouble() - 4,
    );

    if (slots.isEmpty) {
      return TimetableScanResult(
        classes: const [],
        daysDetected: dayCandidates.length,
        slotsDetected: 0,
        warning: 'Could not detect time slots (e.g. 8:30 - 9:00) in the top header.',
      );
    }

    final tableLeft = slots.first.left;
    final tableRight = slots.last.right;

    // 4. Parse each day row
    final results = <ClassReminder>[];
    final nowSeed = DateTime.now().millisecondsSinceEpoch;
    int counter = 0;

    for (final dayRow in dayCandidates) {
      final rowLines = lines.where((l) {
        final cy = l.box.center.dy;
        final cx = l.box.center.dx;
        return cy >= dayRow.top - 2 &&
            cy <= dayRow.bottom + 2 &&
            cx >= tableLeft - 4 &&
            cx <= tableRight + 4;
      }).toList();

      if (rowLines.isEmpty) continue;

      // Detect vertical cell dividers inside this row
      final dividers = byteData != null
          ? _detectVerticalDividersInRow(
              byteData,
              imgW,
              imgH,
              dayRow.top,
              dayRow.bottom,
              tableLeft,
              tableRight,
            )
          : <double>[];

      final cellBounds = <(double, double)>[];
      if (dividers.length >= 2) {
        final avgSlotW = (tableRight - tableLeft) / slots.length;
        for (int i = 0; i < dividers.length - 1; i++) {
          final l = dividers[i];
          final r = dividers[i + 1];
          if (r - l >= avgSlotW * 0.5) {
            cellBounds.add((l, r));
          }
        }
      }

      if (cellBounds.isNotEmpty) {
        for (final (cLeft, cRight) in cellBounds) {
          final cellLines = rowLines
              .where((l) => l.box.center.dx >= cLeft - 2 && l.box.center.dx <= cRight + 2)
              .toList();
          if (cellLines.isEmpty) continue;

          final slot = _slotForCell(cLeft, slots);
          final endSlot = _endSlotForCell(cRight, slots, slot);
          final parsed = _extractClassFromCell(
            cellLines,
            cLeft,
            cRight,
            dayRow.top,
            dayRow.bottom,
          );
          if (parsed == null) continue;

          results.add(ClassReminder(
            id: 'ocr_${nowSeed}_${counter++}',
            title: parsed.$1,
            room: parsed.$2,
            hour: slot.hour,
            minute: slot.minute,
            endHour: endSlot.endHour,
            endMinute: endSlot.endMinute,
            days: [dayRow.isoDay],
            enabled: true,
          ));
        }
      } else {
        // Fallback: cluster rowLines by X-gap
        final avgSlotW = (tableRight - tableLeft) / slots.length;
        rowLines.sort((a, b) => a.box.left.compareTo(b.box.left));
        final clusters = <List<_OcrLine>>[];
        for (final l in rowLines) {
          if (clusters.isEmpty) {
            clusters.add([l]);
          } else {
            final prevRight = clusters.last.map((e) => e.box.right).reduce(math.max);
            if (l.box.left - prevRight > avgSlotW * 0.65) {
              clusters.add([l]);
            } else {
              clusters.last.add(l);
            }
          }
        }
        for (final cluster in clusters) {
          final cLeft = cluster.map((e) => e.box.left).reduce(math.min);
          final cRight = cluster.map((e) => e.box.right).reduce(math.max);
          final slot = _slotForCell(cLeft, slots);
          final endSlot = _endSlotForCell(cRight, slots, slot);
          final parsed = _extractClassFromCell(
            cluster,
            cLeft,
            cRight,
            dayRow.top,
            dayRow.bottom,
          );
          if (parsed == null) continue;

          results.add(ClassReminder(
            id: 'ocr_${nowSeed}_${counter++}',
            title: parsed.$1,
            room: parsed.$2,
            hour: slot.hour,
            minute: slot.minute,
            endHour: endSlot.endHour,
            endMinute: endSlot.endMinute,
            days: [dayRow.isoDay],
            enabled: true,
          ));
        }
      }
    }

    // Sort chronologically by day, then time
    results.sort((a, b) {
      final tA = a.hour * 60 + a.minute;
      final tB = b.hour * 60 + b.minute;
      if (tA != tB) return tA.compareTo(tB);
      return a.days.first.compareTo(b.days.first);
    });

    return TimetableScanResult(
      classes: results,
      daysDetected: dayCandidates.length,
      slotsDetected: slots.length,
    );
  }

  static List<double> _detectHorizontalGridLines(
    ByteData rgba,
    int imgW,
    int imgH,
  ) {
    final xStart = (imgW * 0.08).round();
    final xEnd = (imgW * 0.92).round();
    final span = math.max(1, xEnd - xStart);
    final step = math.max(1, span ~/ 160); // sample ~160 points per row for speed
    final rawY = <int>[];

    for (int y = 0; y < imgH; y++) {
      int dark = 0;
      int total = 0;
      final rowOffset = y * imgW * 4;
      for (int x = xStart; x < xEnd; x += step) {
        final idx = rowOffset + x * 4;
        final r = rgba.getUint8(idx);
        final g = rgba.getUint8(idx + 1);
        final b = rgba.getUint8(idx + 2);
        if (r + g + b < 420) {
          dark++;
        }
        total++;
      }
      if (total > 0 && dark / total >= 0.55) {
        rawY.add(y);
      }
    }

    return _groupConsecutive(rawY, maxGap: 4);
  }

  static List<double> _detectVerticalDividersInRow(
    ByteData rgba,
    int imgW,
    int imgH,
    double rowTop,
    double rowBottom,
    double tableLeft,
    double tableRight,
  ) {
    final yStart = (rowTop + (rowBottom - rowTop) * 0.12).round().clamp(0, imgH - 1);
    final yEnd = (rowBottom - (rowBottom - rowTop) * 0.12).round().clamp(0, imgH - 1);
    final span = math.max(1, yEnd - yStart);
    final step = math.max(1, span ~/ 60);

    final xStart = tableLeft.round().clamp(0, imgW - 1);
    final xEnd = tableRight.round().clamp(0, imgW - 1);
    final rawX = <int>[];

    for (int x = xStart; x <= xEnd; x++) {
      int dark = 0;
      int total = 0;
      for (int y = yStart; y <= yEnd; y += step) {
        final idx = (y * imgW + x) * 4;
        final r = rgba.getUint8(idx);
        final g = rgba.getUint8(idx + 1);
        final b = rgba.getUint8(idx + 2);
        if (r + g + b < 420) {
          dark++;
        }
        total++;
      }
      if (total > 0 && dark / total >= 0.70) {
        rawX.add(x);
      }
    }

    final grouped = _groupConsecutive(rawX, maxGap: 4);
    if (grouped.isEmpty || (grouped.first - tableLeft).abs() > 18) {
      grouped.insert(0, tableLeft);
    }
    if ((grouped.last - tableRight).abs() > 18) {
      grouped.add(tableRight);
    }
    return grouped;
  }

  static List<double> _groupConsecutive(List<int> coords, {int maxGap = 3}) {
    if (coords.isEmpty) return [];
    final result = <double>[];
    int sum = coords.first;
    int count = 1;
    int prev = coords.first;
    for (int i = 1; i < coords.length; i++) {
      if (coords[i] - prev <= maxGap) {
        sum += coords[i];
        count++;
      } else {
        result.add(sum / count);
        sum = coords[i];
        count = 1;
      }
      prev = coords[i];
    }
    result.add(sum / count);
    return result;
  }

  static void _assignRowBounds(
    List<_DayRow> days,
    List<double> hLines,
    double imgH,
  ) {
    final avgH = days.length > 1
        ? (days.last.centerY - days.first.centerY) / (days.length - 1)
        : imgH / 6;

    for (int i = 0; i < days.length; i++) {
      final d = days[i];
      double? bestAbove;
      double? bestBelow;
      for (final y in hLines) {
        if (y < d.centerY - 6) {
          if (bestAbove == null || y > bestAbove) bestAbove = y;
        } else if (y > d.centerY + 6) {
          if (bestBelow == null || y < bestBelow) bestBelow = y;
        }
      }

      d.top = bestAbove ??
          (i > 0 ? (days[i - 1].centerY + d.centerY) / 2 : math.max(0, d.centerY - avgH / 2));
      d.bottom = bestBelow ??
          (i < days.length - 1
              ? (d.centerY + days[i + 1].centerY) / 2
              : math.min(imgH, d.centerY + avgH / 2));
    }
  }

  static List<_TimeSlot> _buildCompleteTimeGrid(
    List<_TimeSlot> detected,
    double fallbackLeft,
    double fallbackRight,
  ) {
    if (detected.isEmpty) return [];

    // Estimate uniform column width from consecutive detected slots
    final widths = <double>[];
    for (int i = 1; i < detected.length; i++) {
      final dtMin = (detected[i].hour * 60 + detected[i].minute) -
          (detected[i - 1].hour * 60 + detected[i - 1].minute);
      final dx = detected[i].centerX - detected[i - 1].centerX;
      if (dtMin == 30 && dx > 10) {
        widths.add(dx);
      }
    }

    final slotW = widths.isNotEmpty
        ? widths.reduce((a, b) => a + b) / widths.length
        : (fallbackRight - fallbackLeft) / math.max(1, detected.length);

    // Anchor from first detected slot and fill any missing 30-min gaps
    final expanded = <_TimeSlot>[];
    for (int i = 0; i < detected.length; i++) {
      final cur = detected[i];
      expanded.add(_TimeSlot(
        hour: cur.hour,
        minute: cur.minute,
        endHour: cur.endHour,
        endMinute: cur.endMinute,
        left: cur.centerX - slotW / 2,
        right: cur.centerX + slotW / 2,
      ));

      if (i < detected.length - 1) {
        final next = detected[i + 1];
        int curStart = cur.hour * 60 + cur.minute;
        final nextStart = next.hour * 60 + next.minute;
        final steps = ((nextStart - curStart) / 30).round();
        if (steps > 1 && steps <= 6) {
          final stepDx = (next.centerX - cur.centerX) / steps;
          for (int s = 1; s < steps; s++) {
            final startM = curStart + s * 30;
            final endM = startM + 30;
            final cx = cur.centerX + s * stepDx;
            expanded.add(_TimeSlot(
              hour: startM ~/ 60,
              minute: startM % 60,
              endHour: endM ~/ 60,
              endMinute: endM % 60,
              left: cx - slotW / 2,
              right: cx + slotW / 2,
            ));
          }
        }
      }
    }

    expanded.sort((a, b) => a.centerX.compareTo(b.centerX));
    return expanded;
  }

  static _TimeSlot _slotForCell(double cellLeft, List<_TimeSlot> slots) {
    _TimeSlot best = slots.first;
    double bestDist = (slots.first.left - cellLeft).abs();
    for (final s in slots) {
      final d = (s.left - cellLeft).abs();
      if (d < bestDist) {
        bestDist = d;
        best = s;
      }
    }
    return best;
  }

  static _TimeSlot _endSlotForCell(
    double cellRight,
    List<_TimeSlot> slots,
    _TimeSlot startSlot,
  ) {
    _TimeSlot best = startSlot;
    double bestDist = (startSlot.right - cellRight).abs();
    final startMin = startSlot.hour * 60 + startSlot.minute;
    for (final s in slots) {
      final sMin = s.hour * 60 + s.minute;
      if (sMin < startMin) continue;
      final d = (s.right - cellRight).abs();
      if (d < bestDist) {
        bestDist = d;
        best = s;
      }
    }
    return best;
  }

  /// Extracts (title, room) from the OCR lines inside a single cell.
  static (String, String)? _extractClassFromCell(
    List<_OcrLine> cellLines,
    double cellLeft,
    double cellRight,
    double rowTop,
    double rowBottom,
  ) {
    final cellW = math.max(1.0, cellRight - cellLeft);
    final cellH = math.max(1.0, rowBottom - rowTop);

    String? room;
    final titleLines = <_OcrLine>[];

    for (final l in cellLines) {
      final text = l.text.trim();
      if (text.isEmpty || text.toLowerCase() == 'break') continue;

      final relX = (l.box.center.dx - cellLeft) / cellW;
      final relY = (l.box.center.dy - rowTop) / cellH;

      // Check room pattern first
      if (_roomRegex.hasMatch(text)) {
        room ??= text;
        continue;
      }

      // Handle bottom line where ML Kit merges "Lab-2  Mr. Salman Khan"
      if (relY > 0.62) {
        final labMatch = _embeddedLabRegex.firstMatch(text);
        if (labMatch != null) {
          room ??= labMatch.group(1)!.trim();
          continue;
        }
      }

      // Top-right short label is usually room number (e.g., F-02, 501, 411)
      if (relY < 0.34 && relX > 0.55 && text.length <= 16) {
        room ??= text;
        continue;
      }

      // Bottom-left label starting with Lab is room
      if (relY > 0.65 && relX < 0.45 && text.toLowerCase().contains('lab')) {
        room ??= text;
        continue;
      }

      // Instructor line: bottom area or starts with Mr./Ms./Dr./Prof./Syed
      if (_instructorRegex.hasMatch(text) || relY > 0.72) {
        continue;
      }

      titleLines.add(l);
    }

    if (titleLines.isEmpty) return null;

    titleLines.sort((a, b) => a.box.top.compareTo(b.box.top));
    final title = titleLines
        .map((e) => e.text)
        .join(' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    if (title.isEmpty) return null;
    return (title, room ?? 'TBA');
  }
}
