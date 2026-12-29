import 'dart:ui' show Rect;
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import '../models/exam_item.dart';

class ExamOcrLine {
  final String text;
  final Rect box;

  const ExamOcrLine(this.text, this.box);
}

class ExamScanResult {
  final List<ExamItem> exams;
  final String? warning;

  const ExamScanResult({
    required this.exams,
    this.warning,
  });
}

class ExamOcrService {
  // Matches "13/04/2026", "13/04/2026 Mon", "13-04-2026", "2026-04-13"
  static final _numericDateRegex = RegExp(
    r'\b(\d{1,4})[/\-](\d{1,2})[/\-](\d{2,4})\b',
  );

  // Matches "31 Dec 2026", "04 Jan 2027 (Mon)", "08 Jan 2027 (Fri)", "31-Dec-26"
  static final _namedMonthDateRegex = RegExp(
    r'\b(\d{1,2})[\s\-/]+(jan|feb|mar|apr|may|jun|jul|aug|sep|sept|oct|nov|dec)[a-z]*[\s,\-/]+(\d{2,4})\b',
    caseSensitive: false,
  );

  static const _monthMap = <String, int>{
    'jan': 1,
    'feb': 2,
    'mar': 3,
    'apr': 4,
    'may': 5,
    'jun': 6,
    'jul': 7,
    'aug': 8,
    'sep': 9,
    'sept': 9,
    'oct': 10,
    'nov': 11,
    'dec': 12,
  };

  // Matches "02:15 PM", "09:15 AM", "14:15", "9:15"
  static final _timeRegex = RegExp(
    r'\b(\d{1,2})\s*[:.]\s*(\d{2})\s*(am|pm)?\b',
    caseSensitive: false,
  );

  // Matches Admit Card seat numbers like "C-1", "F-5", "A-4", "B-6", "H-3"
  static final _seatNoRegex = RegExp(
    r'\b([A-Z]{1,2}\s*-\s*\d{1,3})\b',
    caseSensitive: false,
  );

  // Matches Admit Card room codes like "F03", "G04", "F07", "G09", "G10", "B25", "Lab-10"
  static final _roomCodeRegex = RegExp(
    r'\b([A-Z]{1,3}\d{1,3}|Lab[-\s]?\d+|CR[-\s]?\d+)\b',
    caseSensitive: false,
  );

  static final _courseCodeRegex = RegExp(
    r'\b[A-Z]{2,5}[-\s]?\d{3,4}[A-Z]?\b',
    caseSensitive: false,
  );

  static final _serialPrefixRegex = RegExp(r'^\d{1,2}\.?\s+');

  static final _parenWeekdayRegex = RegExp(
    r'\(\s*(?:mon|tue|tues|wed|thu|thur|thurs|fri|sat|sun)\s*\)',
    caseSensitive: false,
  );

  /// Scans an exam Admit Card image offline and extracts:
  /// Title, Date, Time, Room, and Seat No.
  static Future<ExamScanResult> scanImage(String imagePath) async {
    final inputImage = InputImage.fromFilePath(imagePath);
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);

    final lines = <ExamOcrLine>[];
    try {
      final recognized = await recognizer.processImage(inputImage);
      for (final block in recognized.blocks) {
        for (final line in block.lines) {
          final t = line.text.trim();
          if (t.isNotEmpty) {
            lines.add(ExamOcrLine(t, line.boundingBox));
          }
        }
      }
    } finally {
      await recognizer.close();
    }

    if (lines.isEmpty) {
      return const ExamScanResult(
        exams: [],
        warning: 'No text could be detected in this admit card image.',
      );
    }

    double maxRight = 1;
    for (final l in lines) {
      if (l.box.right > maxRight) maxRight = l.box.right;
    }

    return parseLines(lines, imageWidth: maxRight);
  }

  /// Detects if an uploaded image is an Exam Admit Card (used to auto-route
  /// when a user accidentally uploads an admit card in regular Classes).
  static bool looksLikeExamDateSheet(List<ExamOcrLine> lines) {
    if (lines.isEmpty) return false;

    int admitSignals = 0;
    int dateCount = 0;
    int timeCount = 0;
    int timeRangeCount = 0;

    final timeRangeRegex = RegExp(
      r'\d{1,2}\s*[:.]\s*\d{2}\s*[-–—~]\s*\d{1,2}\s*[:.]\s*\d{2}',
    );

    for (final l in lines) {
      final lower = l.text.toLowerCase();
      if (lower.contains('admit card') ||
          lower.contains('midterm examination') ||
          lower.contains('final examination') ||
          lower.contains('terminal examination') ||
          lower.contains('seating information') ||
          lower.contains('seating plan') ||
          lower.contains('seat no')) {
        admitSignals += 2;
      } else if (lower.contains('course title') ||
          lower.contains('course code') ||
          lower.contains('invigilator') ||
          lower.contains('examination hall')) {
        admitSignals += 1;
      }

      if (lower.contains('printed on') || lower.contains('system generated')) {
        continue;
      }

      if (parseDateString(l.text) != null) {
        dateCount++;
      }
      if (timeRangeRegex.hasMatch(l.text)) {
        timeRangeCount++;
      } else if (parseTimeString(l.text) != null) {
        timeCount++;
      }
    }

    if (admitSignals >= 2 && dateCount >= 1) return true;
    if (dateCount >= 2 && timeCount >= 2 && timeRangeCount == 0) return true;
    return false;
  }

  /// Pure Admit Card parser (easy to unit test) extracting ONLY:
  /// Title (Course Title), Date, Time, Room, and Seat No.
  /// Automatically ignores student info above the table and Notes/Printed On/Instructions below.
  static ExamScanResult parseLines(
    List<ExamOcrLine> lines, {
    double? imageWidth,
  }) {
    if (lines.isEmpty) {
      return const ExamScanResult(
        exams: [],
        warning: 'No text found in admit card.',
      );
    }

    double maxRight = imageWidth ?? 1;
    for (final l in lines) {
      if (l.box.right > maxRight) maxRight = l.box.right;
    }

    // 1. Locate table header columns (supports both single-line Midterm headers
    // and 2-line wrapped Terminal Admit Card headers):
    // S.# | Course Code | Course Title | Date | Time | Room | Seat No | Invigilator's Sign
    ExamOcrLine? headerCode;
    ExamOcrLine? headerTitle;
    ExamOcrLine? headerDate;
    ExamOcrLine? headerTime;
    ExamOcrLine? headerRoom;
    ExamOcrLine? headerSeat;
    ExamOcrLine? headerSign;

    // First pass: find the anchor header row using unmistakable headers
    for (final l in lines) {
      final norm = l.text.toLowerCase().replaceAll(RegExp(r'[^a-z]'), '');
      if (headerCode == null && (norm == 'coursecode' || norm == 'courseno')) {
        headerCode = l;
      } else if (headerTitle == null &&
          (norm == 'coursetitle' || norm == 'title' || norm == 'subject')) {
        headerTitle = l;
      } else if (headerDate == null && (norm == 'date' || norm == 'examdate')) {
        headerDate = l;
      } else if (headerTime == null && (norm == 'time' || norm == 'examtime')) {
        headerTime = l;
      } else if (headerRoom == null &&
          (norm == 'room' || norm == 'venue' || norm == 'hall')) {
        headerRoom = l;
      } else if (headerSeat == null && (norm == 'seatno' || norm == 'seat')) {
        headerSeat = l;
      } else if (headerSign == null &&
          (norm.contains('invigilator') || norm == 'sign')) {
        headerSign = l;
      }
    }

    // Second pass: handle 2-line wrapped "Course / Code" and "Seat / No" headers
    // near the detected header band Y.
    final seedHeaders = [
      headerTitle,
      headerDate,
      headerTime,
      headerRoom,
      headerSeat,
      headerSign,
    ].whereType<ExamOcrLine>().toList();

    double headerBandY = seedHeaders.isNotEmpty
        ? seedHeaders
                .map((h) => h.box.center.dy)
                .reduce((a, b) => a + b) /
            seedHeaders.length
        : 0;
    double headerBandTol = seedHeaders.isNotEmpty
        ? (seedHeaders
                    .map((h) => h.box.height)
                    .reduce((a, b) => a > b ? a : b) *
                2.8)
            .clamp(28.0, 90.0)
        : 0;

    final extraHeaderLines = <ExamOcrLine>[];
    if (seedHeaders.isNotEmpty) {
      for (final l in lines) {
        if ((l.box.center.dy - headerBandY).abs() > headerBandTol) continue;
        final norm = l.text.toLowerCase().replaceAll(RegExp(r'[^a-z]'), '');
        if (headerCode == null && (norm == 'course' || norm == 'code')) {
          headerCode = l;
          extraHeaderLines.add(l);
        } else if (norm == 'code' ||
            norm == 'no' ||
            norm == 'sign' ||
            norm == 's') {
          extraHeaderLines.add(l);
        }
      }
    }

    final headerLines = [
      headerCode,
      headerTitle,
      headerDate,
      headerTime,
      headerRoom,
      headerSeat,
      headerSign,
      ...extraHeaderLines,
    ].whereType<ExamOcrLine>().toList();

    double tableTopY = 0;
    if (headerLines.isNotEmpty) {
      tableTopY = headerLines
          .map((h) => h.box.bottom)
          .reduce((a, b) => a > b ? a : b);
    }

    // 2. Locate footer boundary below the table
    // ("SEATING:", "Note:", "Printed On", "System generated", "Instructions")
    double tableBottomY = double.infinity;
    for (final l in lines) {
      if (l.box.center.dy <= tableTopY + 5) continue;
      final lower = l.text.trim().toLowerCase();
      if (lower.startsWith('seating:') ||
          lower.contains('column a starts') ||
          lower.startsWith('note:') ||
          lower.startsWith('printed on') ||
          lower.startsWith('system generated') ||
          lower.startsWith('instructions')) {
        if (l.box.top < tableBottomY) {
          tableBottomY = l.box.top;
        }
      }
    }

    // 3. Filter lines strictly inside the exam table region
    final tableLines = lines.where((l) {
      final cy = l.box.center.dy;
      return cy > tableTopY + 1 && cy < tableBottomY - 1;
    }).toList();

    // 4. Find all date anchors inside the table
    final dateAnchors = <_DateAnchor>[];
    for (final l in tableLines) {
      if (headerDate != null) {
        final dx = (l.box.center.dx - headerDate.box.center.dx).abs();
        if (dx > maxRight * 0.20) {
          continue;
        }
      }
      final parsed = parseDateString(l.text);
      if (parsed != null) {
        dateAnchors.add(_DateAnchor(dateIso: parsed, line: l));
      }
    }

    if (dateAnchors.isEmpty) {
      return const ExamScanResult(
        exams: [],
        warning: 'Could not find exam dates in this admit card.',
      );
    }

    dateAnchors.sort((a, b) => a.line.box.center.dy.compareTo(b.line.box.center.dy));

    // Compute row vertical bands around each date anchor
    double medianGap = 42;
    if (dateAnchors.length >= 2) {
      final gaps = <double>[];
      for (int i = 1; i < dateAnchors.length; i++) {
        gaps.add(dateAnchors[i].line.box.center.dy -
            dateAnchors[i - 1].line.box.center.dy);
      }
      gaps.sort();
      medianGap = gaps[gaps.length ~/ 2].clamp(22, 160);
    }

    final rowBands = <_RowBand>[];
    for (int i = 0; i < dateAnchors.length; i++) {
      final curY = dateAnchors[i].line.box.center.dy;
      final topY = i == 0
          ? (tableTopY > 0 ? tableTopY : curY - medianGap * 0.55)
          : (dateAnchors[i - 1].line.box.center.dy + curY) / 2;
      final bottomY = i == dateAnchors.length - 1
          ? curY + medianGap * 0.65
          : (curY + dateAnchors[i + 1].line.box.center.dy) / 2;
      rowBands.add(_RowBand(anchor: dateAnchors[i], topY: topY, bottomY: bottomY));
    }

    // 5. Build horizontal column ranges using header midpoints + actual date anchor left edge
    // so both center-aligned Terminal Admit Card headers and left-aligned Midterm headers work cleanly.
    final colHeaders = <_NamedCol>[
      if (headerCode != null) _NamedCol('code', headerCode.box.left, headerCode.box.right),
      if (headerTitle != null) _NamedCol('title', headerTitle.box.left, headerTitle.box.right),
      if (headerDate != null) _NamedCol('date', headerDate.box.left, headerDate.box.right),
      if (headerTime != null) _NamedCol('time', headerTime.box.left, headerTime.box.right),
      if (headerRoom != null) _NamedCol('room', headerRoom.box.left, headerRoom.box.right),
      if (headerSeat != null) _NamedCol('seat', headerSeat.box.left, headerSeat.box.right),
      if (headerSign != null) _NamedCol('sign', headerSign.box.left, headerSign.box.right),
    ]..sort((a, b) => a.centerX.compareTo(b.centerX));

    final minDateLeft = dateAnchors
        .map((a) => a.line.box.left)
        .reduce((a, b) => a < b ? a : b);

    _ColRange? titleRange;
    _ColRange? timeRange;
    _ColRange? roomRange;
    _ColRange? seatRange;

    if (colHeaders.length >= 3) {
      for (int i = 0; i < colHeaders.length; i++) {
        final col = colHeaders[i];
        double colLeft = i == 0
            ? (col.left - maxRight * 0.02).clamp(0, maxRight)
            : (colHeaders[i - 1].centerX + col.centerX) / 2;
        double colRight = i == colHeaders.length - 1
            ? maxRight
            : (col.centerX + colHeaders[i + 1].centerX) / 2;

        // Title column spans wide between Course Code right edge and Date left edge
        if (col.name == 'title') {
          if (headerCode != null) {
            colLeft = (headerCode.box.right + maxRight * 0.008)
                .clamp(0, col.left);
          }
          colRight = (minDateLeft - maxRight * 0.006).clamp(col.right, maxRight);
        }

        final range = _ColRange(colLeft, colRight);
        switch (col.name) {
          case 'title':
            titleRange = range;
            break;
          case 'time':
            timeRange = range;
            break;
          case 'room':
            roomRange = range;
            break;
          case 'seat':
            seatRange = range;
            break;
        }
      }
    }

    // 6. Extract Title, Date, Time, Room, Seat No per row
    final results = <ExamItem>[];
    final baseId = DateTime.now().millisecondsSinceEpoch;

    for (int i = 0; i < rowBands.length; i++) {
      final band = rowBands[i];
      final rowLines = tableLines.where((l) {
        final cy = l.box.center.dy;
        return cy >= band.topY && cy < band.bottomY;
      }).toList()
        ..sort((a, b) => a.box.left.compareTo(b.box.left));

      // Time
      int examHour = 9;
      int examMinute = 0;
      ExamOcrLine? matchedTimeLine;
      for (final l in rowLines) {
        if (timeRange != null && !timeRange.containsX(l.box.center.dx)) continue;
        final t = parseTimeString(l.text);
        if (t != null) {
          examHour = t.$1;
          examMinute = t.$2;
          matchedTimeLine = l;
          break;
        }
      }
      if (matchedTimeLine == null) {
        for (final l in rowLines) {
          final t = parseTimeString(l.text);
          if (t != null) {
            examHour = t.$1;
            examMinute = t.$2;
            matchedTimeLine = l;
            break;
          }
        }
      }

      // Room
      String room = '';
      if (roomRange != null) {
        final roomLines = rowLines
            .where((l) => roomRange!.containsX(l.box.center.dx))
            .toList();
        room = roomLines.map((l) => l.text.trim()).join(' ').trim();
      }
      final fullRowText = rowLines.map((l) => l.text.trim()).join(' ');
      final timeMatchInRow = _timeRegex.firstMatch(fullRowText);
      final tailAfterTime = timeMatchInRow != null
          ? fullRowText.substring(timeMatchInRow.end).trim()
          : '';

      if (room.isEmpty) {
        final rightOfTime = matchedTimeLine?.box.right ?? band.anchor.line.box.right;
        for (final l in rowLines) {
          if (l.box.left < rightOfTime - 4) continue;
          if (_seatNoRegex.hasMatch(l.text.trim())) continue;
          final m = _roomCodeRegex.firstMatch(l.text.trim());
          if (m != null) {
            room = m.group(1)!.trim();
            break;
          }
        }
      }
      if (room.isEmpty && tailAfterTime.isNotEmpty) {
        final withoutSeat = tailAfterTime.replaceAll(_seatNoRegex, ' ');
        final m = _roomCodeRegex.firstMatch(withoutSeat);
        if (m != null) {
          room = m.group(1)!.trim();
        }
      }

      // Seat No
      String seatNo = '';
      if (seatRange != null) {
        final seatLines = rowLines
            .where((l) => seatRange!.containsX(l.box.center.dx))
            .toList();
        seatNo = seatLines.map((l) => l.text.trim()).join(' ').trim();
      }
      if (seatNo.isEmpty) {
        final rightOfTime = matchedTimeLine?.box.right ?? band.anchor.line.box.right;
        for (final l in rowLines.reversed) {
          if (l.box.left < rightOfTime - 4) continue;
          final m = _seatNoRegex.firstMatch(l.text.trim());
          if (m != null) {
            seatNo = m.group(1)!.replaceAll(' ', '').trim();
            break;
          }
        }
      }
      if (seatNo.isEmpty && tailAfterTime.isNotEmpty) {
        final m = _seatNoRegex.firstMatch(tailAfterTime);
        if (m != null) {
          seatNo = m.group(1)!.replaceAll(' ', '').trim();
        }
      }

      // Course Title
      String title = '';
      if (titleRange != null) {
        final titleLines = rowLines
            .where((l) => titleRange!.containsX(l.box.center.dx))
            .toList()
          ..sort((a, b) {
            final dy = (a.box.top - b.box.top).abs();
            if (dy < 8) return a.box.left.compareTo(b.box.left);
            return a.box.top.compareTo(b.box.top);
          });
        title = titleLines.map((l) => l.text.trim()).join(' ').trim();
      } else {
        final leftOfDate = band.anchor.line.box.left;
        final candidates = rowLines.where((l) {
          if (l == band.anchor.line || l == matchedTimeLine) return false;
          if (l.box.center.dx >= leftOfDate) return false;
          final t = l.text.trim();
          if (RegExp(r'^\d{1,2}\.?$').hasMatch(t)) return false;
          if (RegExp(r'^[A-Z]{2,5}\d{3,4}$', caseSensitive: false).hasMatch(t)) {
            return false;
          }
          return true;
        }).toList()
          ..sort((a, b) => a.box.top.compareTo(b.box.top));
        title = candidates.map((l) => l.text.trim()).join(' ').trim();
      }
      if (title.isEmpty) {
        final dateMatchInRow = _numericDateRegex.firstMatch(fullRowText) ??
            _namedMonthDateRegex.firstMatch(fullRowText);
        if (dateMatchInRow != null && dateMatchInRow.start > 0) {
          title = fullRowText.substring(0, dateMatchInRow.start).trim();
        }
      }

      // Clean any accidentally merged serial number, course code, or "(Thu)" tag from title
      title = title
          .replaceFirst(_serialPrefixRegex, '')
          .replaceAll(_courseCodeRegex, '')
          .replaceAll(_parenWeekdayRegex, '')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();

      if (title.isEmpty) {
        title = 'Exam ${i + 1}';
      }

      results.add(
        ExamItem(
          id: '${baseId}_$i',
          title: title,
          date: band.anchor.dateIso,
          hour: examHour,
          minute: examMinute,
          room: room,
          seatNo: seatNo,
        ),
      );
    }

    results.sort((a, b) {
      final da = a.startDateTime;
      final db = b.startDateTime;
      if (da == null && db == null) return 0;
      if (da == null) return 1;
      if (db == null) return -1;
      return da.compareTo(db);
    });

    return ExamScanResult(exams: results);
  }

  /// Parses dates like "31 Dec 2026 (Thu)", "04 Jan 2027", "13/04/2026 Mon",
  /// "14/04/2026", "2026-04-13" into "YYYY-MM-DD".
  static String? parseDateString(String raw) {
    final trimmed = raw.trim();

    final nm = _namedMonthDateRegex.firstMatch(trimmed);
    if (nm != null) {
      final day = int.tryParse(nm.group(1)!);
      final monKey = nm.group(2)!.toLowerCase();
      final mon = _monthMap[monKey.length >= 4 && monKey.startsWith('sept')
          ? 'sept'
          : monKey.substring(0, 3)];
      final rawYear = int.tryParse(nm.group(3)!);
      if (day != null && mon != null && rawYear != null) {
        final year = rawYear < 100 ? 2000 + rawYear : rawYear;
        if (day >= 1 && day <= 31 && year >= 2000 && year <= 2100) {
          return '${year.toString().padLeft(4, '0')}-${mon.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';
        }
      }
    }

    final m = _numericDateRegex.firstMatch(trimmed);
    if (m == null) return null;
    final p1 = int.tryParse(m.group(1)!);
    final p2 = int.tryParse(m.group(2)!);
    final p3 = int.tryParse(m.group(3)!);
    if (p1 == null || p2 == null || p3 == null) return null;

    int year, mon, day;
    if (p1 >= 1900) {
      year = p1;
      mon = p2;
      day = p3;
    } else {
      day = p1;
      mon = p2;
      year = p3 < 100 ? 2000 + p3 : p3;
    }
    if (mon < 1 || mon > 12 || day < 1 || day > 31) return null;
    return '${year.toString().padLeft(4, '0')}-${mon.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';
  }

  /// Parses times like "02:15 PM", "09:15 AM", "14:15" into (hour24, minute).
  static (int, int)? parseTimeString(String raw) {
    final m = _timeRegex.firstMatch(raw.trim());
    if (m == null) return null;
    int h = int.tryParse(m.group(1)!) ?? -1;
    final min = int.tryParse(m.group(2)!) ?? -1;
    final ampm = m.group(3)?.toLowerCase();
    if (h < 0 || h > 23 || min < 0 || min > 59) return null;
    if (ampm == 'pm' && h < 12) h += 12;
    if (ampm == 'am' && h == 12) h = 0;
    return (h, min);
  }
}

class _DateAnchor {
  final String dateIso;
  final ExamOcrLine line;

  const _DateAnchor({required this.dateIso, required this.line});
}

class _RowBand {
  final _DateAnchor anchor;
  final double topY;
  final double bottomY;

  const _RowBand({
    required this.anchor,
    required this.topY,
    required this.bottomY,
  });
}

class _NamedCol {
  final String name;
  final double left;
  final double right;

  double get centerX => (left + right) / 2;

  const _NamedCol(this.name, this.left, this.right);
}

class _ColRange {
  final double left;
  final double right;

  const _ColRange(this.left, this.right);

  bool containsX(double x) => x >= left && x <= right;
}
