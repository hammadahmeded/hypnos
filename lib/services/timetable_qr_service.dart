import 'dart:convert';
import 'dart:io';
import 'package:google_mlkit_barcode_scanning/google_mlkit_barcode_scanning.dart';
import '../models/class_reminder.dart';

class TimetableQrService {
  static const _prefix = 'HYPNOS1:';

  /// Encodes a list of classes into a compact, offline-shareable QR payload.
  static String encodeClasses(List<ClassReminder> items) {
    final compact = items
        .map((c) => [
              c.title,
              c.room,
              c.hour,
              c.minute,
              c.endHour,
              c.endMinute,
              c.days,
            ])
        .toList();
    final jsonBytes = utf8.encode(jsonEncode(compact));
    final compressed = GZipCodec().encode(jsonBytes);
    return '$_prefix${base64Url.encode(compressed)}';
  }

  /// Decodes a Hypnos QR payload back into ClassReminder items.
  static List<ClassReminder>? decodePayload(String raw) {
    final trimmed = raw.trim();
    if (!trimmed.startsWith(_prefix)) return null;
    try {
      final b64 = trimmed.substring(_prefix.length);
      final compressed = base64Url.decode(b64);
      final jsonStr = utf8.decode(GZipCodec().decode(compressed));
      final list = jsonDecode(jsonStr) as List<dynamic>;
      final seed = DateTime.now().millisecondsSinceEpoch;
      final results = <ClassReminder>[];
      for (int i = 0; i < list.length; i++) {
        final row = list[i] as List<dynamic>;
        if (row.length < 7) continue;
        final days = (row[6] as List<dynamic>)
            .map((e) => (e as num).toInt())
            .toList()
          ..sort();
        results.add(ClassReminder(
          id: 'qr_${seed}_$i',
          title: row[0]?.toString() ?? 'Class',
          room: row[1]?.toString() ?? 'TBA',
          hour: (row[2] as num).toInt(),
          minute: (row[3] as num).toInt(),
          endHour: (row[4] as num).toInt(),
          endMinute: (row[5] as num).toInt(),
          days: days.isEmpty ? [1] : days,
          enabled: true,
        ));
      }
      return results;
    } catch (_) {
      return null;
    }
  }

  /// Scans a local photo/screenshot for a Hypnos timetable QR code completely offline.
  static Future<List<ClassReminder>?> scanQrImage(String imagePath) async {
    final inputImage = InputImage.fromFilePath(imagePath);
    final scanner = BarcodeScanner(formats: [BarcodeFormat.qrCode]);
    try {
      final barcodes = await scanner.processImage(inputImage);
      for (final b in barcodes) {
        final val = b.rawValue;
        if (val != null && val.startsWith(_prefix)) {
          final parsed = decodePayload(val);
          if (parsed != null && parsed.isNotEmpty) {
            return parsed;
          }
        }
      }
      return null;
    } finally {
      await scanner.close();
    }
  }
}
