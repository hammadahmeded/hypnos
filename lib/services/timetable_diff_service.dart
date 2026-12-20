import '../models/class_reminder.dart';

class MovedClassDiff {
  final ClassReminder oldItem;
  final ClassReminder newItem;

  const MovedClassDiff({required this.oldItem, required this.newItem});

  String summaryChange() {
    final parts = <String>[];
    final oldDays = _daysLabel(oldItem.days);
    final newDays = _daysLabel(newItem.days);
    final oldTime =
        '${oldItem.hour.toString().padLeft(2, '0')}:${oldItem.minute.toString().padLeft(2, '0')}';
    final newTime =
        '${newItem.hour.toString().padLeft(2, '0')}:${newItem.minute.toString().padLeft(2, '0')}';
    if (oldDays != newDays || oldTime != newTime) {
      parts.add('$oldDays $oldTime → $newDays $newTime');
    }
    if (oldItem.room.trim().toLowerCase() != newItem.room.trim().toLowerCase()) {
      final r1 = oldItem.room.trim().isEmpty ? 'TBA' : oldItem.room.trim();
      final r2 = newItem.room.trim().isEmpty ? 'TBA' : newItem.room.trim();
      parts.add('Room $r1 → $r2');
    }
    return parts.isEmpty ? 'Updated timing' : parts.join('  •  ');
  }

  static String _daysLabel(List<int> days) {
    const names = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final sorted = List<int>.from(days)..sort();
    return sorted
        .where((d) => d >= 1 && d <= 7)
        .map((d) => names[d - 1])
        .join('/');
  }
}

class TimetableDiffResult {
  final List<MovedClassDiff> moved;
  final List<ClassReminder> added;
  final List<ClassReminder> removed;
  final List<ClassReminder> unchanged;

  const TimetableDiffResult({
    required this.moved,
    required this.added,
    required this.removed,
    required this.unchanged,
  });

  bool get hasChanges =>
      moved.isNotEmpty || added.isNotEmpty || removed.isNotEmpty;
}

class TimetableDiffService {
  static String _normTitle(String title) {
    return title
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
        .trim();
  }

  static bool _sameDays(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    final sa = List<int>.from(a)..sort();
    final sb = List<int>.from(b)..sort();
    for (int i = 0; i < sa.length; i++) {
      if (sa[i] != sb[i]) return false;
    }
    return true;
  }

  static bool _isExactMatch(ClassReminder a, ClassReminder b) {
    return _normTitle(a.title) == _normTitle(b.title) &&
        a.hour == b.hour &&
        a.minute == b.minute &&
        a.endHour == b.endHour &&
        a.endMinute == b.endMinute &&
        a.room.trim().toLowerCase() == b.room.trim().toLowerCase() &&
        _sameDays(a.days, b.days);
  }

  /// Compares existing recurring classes against a newly scanned v2/v3
  /// timetable and categorizes every item as unchanged, moved, added, or removed.
  static TimetableDiffResult computeDiff({
    required List<ClassReminder> existing,
    required List<ClassReminder> scanned,
  }) {
    final recurringExisting =
        existing.where((c) => !c.isMakeup && !c.isExam).toList();
    final usedExisting = <int>{};
    final usedScanned = <int>{};

    final unchanged = <ClassReminder>[];
    final moved = <MovedClassDiff>[];
    final added = <ClassReminder>[];
    final removed = <ClassReminder>[];

    // 1. Exact matches first
    for (int si = 0; si < scanned.length; si++) {
      for (int ei = 0; ei < recurringExisting.length; ei++) {
        if (usedExisting.contains(ei)) continue;
        if (_isExactMatch(recurringExisting[ei], scanned[si])) {
          usedExisting.add(ei);
          usedScanned.add(si);
          unchanged.add(recurringExisting[ei]);
          break;
        }
      }
    }

    // 2. Moved / Updated matches (same normalized title, different time/day/room)
    for (int si = 0; si < scanned.length; si++) {
      if (usedScanned.contains(si)) continue;
      final sNorm = _normTitle(scanned[si].title);
      int bestEi = -1;
      for (int ei = 0; ei < recurringExisting.length; ei++) {
        if (usedExisting.contains(ei)) continue;
        final eNorm = _normTitle(recurringExisting[ei].title);
        if (eNorm == sNorm ||
            (sNorm.length >= 6 &&
                (eNorm.contains(sNorm) || sNorm.contains(eNorm)))) {
          bestEi = ei;
          break;
        }
      }
      if (bestEi >= 0) {
        usedExisting.add(bestEi);
        usedScanned.add(si);
        moved.add(
          MovedClassDiff(
            oldItem: recurringExisting[bestEi],
            newItem: scanned[si].copyWith(id: recurringExisting[bestEi].id),
          ),
        );
      }
    }

    // 3. Remaining scanned -> Added
    for (int si = 0; si < scanned.length; si++) {
      if (!usedScanned.contains(si)) {
        added.add(scanned[si]);
      }
    }

    // 4. Remaining existing -> Removed
    for (int ei = 0; ei < recurringExisting.length; ei++) {
      if (!usedExisting.contains(ei)) {
        removed.add(recurringExisting[ei]);
      }
    }

    return TimetableDiffResult(
      moved: moved,
      added: added,
      removed: removed,
      unchanged: unchanged,
    );
  }

  /// Applies user-approved diff selections onto the existing class list,
  /// preserving one-off makeup classes untouched.
  static List<ClassReminder> applyDiff({
    required List<ClassReminder> existing,
    required TimetableDiffResult diff,
    required Set<String> acceptedMoveIds,
    required Set<String> acceptedAddIds,
    required Set<String> acceptedRemoveIds,
  }) {
    final result = <ClassReminder>[];

    // Preserve one-off makeups
    result.addAll(existing.where((c) => c.isMakeup));

    // Keep unchanged classes
    result.addAll(diff.unchanged);

    // Apply moves (or keep old if unchecked)
    for (final m in diff.moved) {
      if (acceptedMoveIds.contains(m.oldItem.id)) {
        result.add(m.newItem);
      } else {
        result.add(m.oldItem);
      }
    }

    // Keep removed items unless user confirmed removal
    for (final r in diff.removed) {
      if (!acceptedRemoveIds.contains(r.id)) {
        result.add(r);
      }
    }

    // Add newly accepted classes
    for (final a in diff.added) {
      if (acceptedAddIds.contains(a.id)) {
        result.add(a);
      }
    }

    result.sort((a, b) => (a.hour * 60 + a.minute).compareTo(b.hour * 60 + b.minute));
    return result;
  }
}
