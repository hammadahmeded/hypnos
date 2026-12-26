import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../models/class_reminder.dart';
import '../models/friend_timetable.dart';
import '../models/night_schedule.dart';
import '../services/exam_ocr_service.dart';
import '../services/night_mode_bridge.dart';
import '../services/timetable_diff_service.dart';
import '../services/timetable_ocr_service.dart';
import '../services/timetable_qr_service.dart';
import '../theme/app_theme.dart';
import '../widgets/animated_components.dart';
import '../widgets/open_ui_components.dart';
import '../widgets/time_picker_sheet.dart';
import 'exams_hub_screen.dart';
import 'free_together_screen.dart';

class ClassesScreen extends StatefulWidget {
  const ClassesScreen({super.key});

  @override
  State<ClassesScreen> createState() => _ClassesScreenState();
}

class _ClassesScreenState extends State<ClassesScreen> {
  List<ClassReminder> _classes = [];
  List<FriendTimetable> _friends = [];
  NightSchedule _schedule = NightSchedule.defaults();
  bool _mutedToday = false;
  // 0 = All, -1 = Today, 1..7 = Mon..Sun
  int _dayFilter = 0;
  bool _gridView = false;
  bool _loading = true;
  bool _scanning = false;
  bool _isExamsProfile = false;
  Map<int, int> _weekdayCounts = const {};

  static const _dayLabels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
  static const _dayShort = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  Map<int, int> _computeWeekdayCounts(List<ClassReminder> items) {
    final counts = <int, int>{};
    for (final c in items) {
      if (!c.enabled) continue;
      for (final d in c.days) {
        counts[d] = (counts[d] ?? 0) + 1;
      }
    }
    return counts;
  }

  @override
  void initState() {
    super.initState();
    NightModeBridge.dataVersionNotifier.addListener(_onExternalDataChanged);
    _load();
  }

  @override
  void dispose() {
    NightModeBridge.dataVersionNotifier.removeListener(_onExternalDataChanged);
    super.dispose();
  }

  void _onExternalDataChanged() {
    if (!mounted) return;
    _load(checkCleanup: false);
  }

  Future<void> _load({bool checkCleanup = true}) async {
    final autoCleared = checkCleanup
        ? await NightModeBridge.cleanupExpiredExamsIfFinished()
        : false;
    final results = await Future.wait<dynamic>([
      NightModeBridge.isActiveProfileExams(),
      NightModeBridge.loadClasses(),
      NightModeBridge.loadFriends(),
      NightModeBridge.loadSchedule(),
      NightModeBridge.getStatus(),
    ]);
    final isExams = results[0] as bool;
    final items = results[1] as List<ClassReminder>;
    final friends = results[2] as List<FriendTimetable>;
    final sched = results[3] as NightSchedule;
    final status = results[4] as NativeStatus;

    final nowMs = DateTime.now().millisecondsSinceEpoch;
    if (mounted) {
      setState(() {
        _classes = items;
        _weekdayCounts = _computeWeekdayCounts(items);
        _friends = friends;
        _schedule = sched;
        _isExamsProfile = isExams;
        _mutedToday = status.muteClassesUntilMillis > nowMs;
        _loading = false;
      });
      if (autoCleared) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Last exam wrapped up — previous exam schedule was automatically cleared.',
            ),
          ),
        );
      }
    }
  }

  Future<void> _save(List<ClassReminder> updated) async {
    updated.sort((a, b) {
      final aMin = a.hour * 60 + a.minute;
      final bMin = b.hour * 60 + b.minute;
      return aMin.compareTo(bMin);
    });
    setState(() {
      _classes = updated;
      _weekdayCounts = _computeWeekdayCounts(updated);
    });
    await NightModeBridge.saveAndSyncClasses(updated);
  }

  Future<void> _toggleMuteToday() async {
    if (_mutedToday) {
      await NightModeBridge.unmuteClassesToday();
    } else {
      await NightModeBridge.muteClassesToday();
    }
    if (mounted) {
      setState(() => _mutedToday = !_mutedToday);
    }
  }

  Future<void> _openEditor({
    ClassReminder? existing,
    bool initialMakeup = false,
  }) async {
    final result = await showModalBottomSheet<_EditorResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (_) => _ClassEditorSheet(
        existing: existing,
        initialMakeup: initialMakeup,
      ),
    );

    if (result == null) return;

    final list = List<ClassReminder>.from(_classes);
    if (result.deleted && existing != null) {
      list.removeWhere((c) => c.id == existing.id);
    } else if (result.item != null) {
      final idx = list.indexWhere((c) => c.id == result.item!.id);
      if (idx >= 0) {
        list[idx] = result.item!;
      } else {
        list.add(result.item!);
      }
    }
    await _save(list);
  }

  Future<void> _openTodayOverrideSheet(ClassReminder item) async {
    final todayKey = ClassReminder.todayKey();
    final isCancelled = item.isCancelledOn(todayKey);
    final isMoved = item.isMovedOn(todayKey);

    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Today Override — ${item.title}',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Temporary change for today only. Your weekly timetable stays unchanged.',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 14),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                isCancelled ? Icons.restore : Icons.event_busy_outlined,
                color: isCancelled ? AppColors.accent : AppColors.danger,
              ),
              title: Text(
                isCancelled ? 'Restore for Today' : 'Cancel for Today Only',
                style: const TextStyle(
                  fontSize: 14.5,
                  color: AppColors.textPrimary,
                ),
              ),
              onTap: () => Navigator.pop(ctx, 'toggle_cancel'),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(
                Icons.schedule_outlined,
                color: AppColors.accentBlue,
              ),
              title: const Text(
                'Move Time / Room for Today Only',
                style: TextStyle(fontSize: 14.5, color: AppColors.textPrimary),
              ),
              onTap: () => Navigator.pop(ctx, 'move'),
            ),
            if (isMoved)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(
                  Icons.undo,
                  color: AppColors.textSecondary,
                ),
                title: const Text(
                  'Clear Today\'s Move',
                  style: TextStyle(
                    fontSize: 14.5,
                    color: AppColors.textSecondary,
                  ),
                ),
                onTap: () => Navigator.pop(ctx, 'clear_move'),
              ),
          ],
        ),
      ),
    );

    if (action == null) return;
    final list = List<ClassReminder>.from(_classes);
    final idx = list.indexWhere((c) => c.id == item.id);
    if (idx < 0) return;

    if (action == 'toggle_cancel') {
      list[idx] = isCancelled
          ? item.copyWith(clearCancelledDate: true)
          : item.copyWith(cancelledDate: todayKey);
      await _save(list);
    } else if (action == 'clear_move') {
      list[idx] = item.copyWith(clearOverride: true);
      await _save(list);
    } else if (action == 'move') {
      final moved = await _openMoveTodayDialog(item, todayKey);
      if (moved != null) {
        list[idx] = moved;
        await _save(list);
      }
    }
  }

  Future<ClassReminder?> _openMoveTodayDialog(
    ClassReminder item,
    String todayKey,
  ) async {
    int startH = item.effectiveHour(todayKey);
    int startM = item.effectiveMinute(todayKey);
    int endH = item.effectiveEndHour(todayKey);
    int endM = item.effectiveEndMinute(todayKey);
    final roomCtrl = TextEditingController(text: item.effectiveRoom(todayKey));

    final result = await showModalBottomSheet<ClassReminder>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Move Today Only — ${item.title}',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: TactilePress(
                      onTap: () async {
                        final p = await showSleekTimePicker(
                          context: ctx,
                          initialTime: TimeOfDay(hour: startH, minute: startM),
                          title: 'Today Start',
                        );
                        if (p != null) {
                          setS(() {
                            startH = p.hour;
                            startM = p.minute;
                            final sMin = startH * 60 + startM;
                            if (endH * 60 + endM <= sMin) {
                              endH = ((sMin + 60) ~/ 60) % 24;
                              endM = (sMin + 60) % 60;
                            }
                          });
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.background,
                          borderRadius: BorderRadius.circular(AppColors.radiusPill),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'START',
                              style: TextStyle(
                                fontSize: 10,
                                color: AppColors.textMuted,
                              ),
                            ),
                            Text(
                              NightSchedule.formatTime(startH, startM),
                              style: const TextStyle(
                                fontSize: 20,
                                color: AppColors.accent,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TactilePress(
                      onTap: () async {
                        final p = await showSleekTimePicker(
                          context: ctx,
                          initialTime: TimeOfDay(hour: endH, minute: endM),
                          title: 'Today End',
                        );
                        if (p != null) {
                          setS(() {
                            endH = p.hour;
                            endM = p.minute;
                          });
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.background,
                          borderRadius: BorderRadius.circular(AppColors.radiusPill),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'END',
                              style: TextStyle(
                                fontSize: 10,
                                color: AppColors.textMuted,
                              ),
                            ),
                            Text(
                              NightSchedule.formatTime(endH, endM),
                              style: const TextStyle(
                                fontSize: 20,
                                color: AppColors.accentBlue,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: roomCtrl,
                style: const TextStyle(
                  fontSize: 14,
                  color: AppColors.textPrimary,
                ),
                decoration: InputDecoration(
                  labelText: 'Room for Today',
                  labelStyle: const TextStyle(color: AppColors.textSecondary),
                  filled: true,
                  fillColor: AppColors.background,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppColors.radiusPill),
                    borderSide: const BorderSide(color: AppColors.border),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              TactilePress(
                onTap: () {
                  Navigator.pop(
                    ctx,
                    item.copyWith(
                      clearCancelledDate: true,
                      overrideDate: todayKey,
                      overrideHour: startH,
                      overrideMinute: startM,
                      overrideEndHour: endH,
                      overrideEndMinute: endM,
                      overrideRoom: roomCtrl.text.trim().isEmpty
                          ? item.room
                          : roomCtrl.text.trim(),
                    ),
                  );
                },
                child: Container(
                  height: 46,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.accent,
                    borderRadius: BorderRadius.circular(AppColors.radiusPill),
                  ),
                  child: const Text(
                    'Apply for Today Only',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.onAccent,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    roomCtrl.dispose();
    return result;
  }

  Future<void> _toggleExamWeekPause() async {
    final updated = _schedule.copyWith(examWeekPause: !_schedule.examWeekPause);
    setState(() => _schedule = updated);
    await NightModeBridge.saveAndSyncSchedule(updated);
  }

  Future<void> _openQrMenu() async {
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Offline QR Timetable Share',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w500,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Share your timetable with classmates or import theirs offline via QR code.',
              style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: TactilePress(
                    onTap: _classes.isEmpty
                        ? null
                        : () => Navigator.pop(ctx, 'share'),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      decoration: BoxDecoration(
                        color: _classes.isEmpty
                            ? AppColors.background
                            : AppColors.accentBlueDim,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: _classes.isEmpty
                              ? AppColors.border
                              : AppColors.accentBlue.withValues(alpha: 0.45),
                        ),
                      ),
                      child: Column(
                        children: [
                          Icon(
                            Icons.qr_code_2,
                            color: _classes.isEmpty
                                ? AppColors.textMuted
                                : AppColors.accentBlue,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Share QR',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: _classes.isEmpty
                                  ? AppColors.textMuted
                                  : AppColors.accentBlue,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TactilePress(
                    onTap: () => Navigator.pop(ctx, 'scan'),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      decoration: BoxDecoration(
                        color: AppColors.background,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: const Column(
                        children: [
                          Icon(
                            Icons.qr_code_scanner,
                            color: AppColors.accent,
                          ),
                          SizedBox(height: 6),
                          Text(
                            'Scan QR',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );

    if (action == 'share') {
      await _showShareQrDialog();
    } else if (action == 'scan') {
      await _scanQrTimetable();
    }
  }

  Future<void> _showShareQrDialog() async {
    if (_classes.isEmpty) return;
    final payload = TimetableQrService.encodeClasses(_classes);
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text(
          'Share Timetable (${_classes.length} classes)',
          style: const TextStyle(fontSize: 16, color: AppColors.textPrimary),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
              ),
              child: QrImageView(
                data: payload,
                version: QrVersions.auto,
                size: 220,
                backgroundColor: Colors.white,
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Have a classmate tap QR → Scan QR in Hypnos to import this schedule offline.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text(
              'Done',
              style: TextStyle(color: AppColors.accent),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _scanQrTimetable() async {
    if (_scanning) return;
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Scan Classmate QR',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w500,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: TactilePress(
                    onTap: () => Navigator.pop(ctx, ImageSource.camera),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      decoration: BoxDecoration(
                        color: AppColors.accentBlueDim,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppColors.accentBlue.withValues(alpha: 0.45),
                        ),
                      ),
                      child: const Column(
                        children: [
                          Icon(Icons.camera_alt_outlined,
                              color: AppColors.accentBlue),
                          SizedBox(height: 6),
                          Text(
                            'Camera',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.accentBlue,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TactilePress(
                    onTap: () => Navigator.pop(ctx, ImageSource.gallery),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      decoration: BoxDecoration(
                        color: AppColors.background,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: const Column(
                        children: [
                          Icon(Icons.photo_library_outlined,
                              color: AppColors.textPrimary),
                          SizedBox(height: 6),
                          Text(
                            'Gallery',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    if (source == null) return;

    final picked = await ImagePicker().pickImage(source: source);
    if (picked == null) return;

    setState(() => _scanning = true);
    try {
      final scanned = await TimetableQrService.scanQrImage(picked.path);
      if (!mounted) return;
      setState(() => _scanning = false);

      if (scanned == null || scanned.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No valid Hypnos timetable QR found in that image.'),
          ),
        );
        return;
      }

      final review = await showModalBottomSheet<_ScanImportResult>(
        context: context,
        isScrollControlled: true,
        backgroundColor: AppColors.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
        ),
        builder: (_) => _ScanReviewSheet(
          scanned: scanned,
          existingClasses: _classes,
        ),
      );
      if (review == null || review.selected.isEmpty) return;

      final updated = review.replaceExisting
          ? List<ClassReminder>.from(review.selected)
          : [..._classes, ...review.selected];
      await _save(updated);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Imported ${review.selected.length} class${review.selected.length == 1 ? '' : 'es'} via QR.',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _scanning = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('QR scan failed: $e')),
        );
      }
    }
  }

  Future<void> _confirmSemesterEnd() async {
    bool verified = false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          backgroundColor: AppColors.surface,
          title: const Text(
            'Semester End — Clear Schedule?',
            style: TextStyle(fontSize: 16, color: AppColors.textPrimary),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Wrapping up the semester will delete your entire classes schedule so you can start fresh next term.',
                style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 12),
              InkWell(
                onTap: () => setD(() => verified = !verified),
                borderRadius: BorderRadius.circular(8),
                child: Row(
                  children: [
                    Checkbox(
                      value: verified,
                      activeColor: AppColors.danger,
                      onChanged: (v) => setD(() => verified = v ?? false),
                    ),
                    const Expanded(
                      child: Text(
                        'I confirm my semester has ended and want to delete all classes.',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text(
                'Cancel',
                style: TextStyle(color: AppColors.textSecondary),
              ),
            ),
            TextButton(
              onPressed: verified ? () => Navigator.pop(ctx, true) : null,
              child: Text(
                'End Semester & Delete',
                style: TextStyle(
                  color: verified ? AppColors.danger : AppColors.textMuted,
                ),
              ),
            ),
          ],
        ),
      ),
    );
    if (ok == true) {
      await _save([]);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Semester ended — classes schedule cleared.'),
          ),
        );
      }
    }
  }

  Future<void> _openExamsHub() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const ExamsHubScreen()),
    );
    await _load();
  }

  Future<void> _openFreeTogether() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const FreeTogetherScreen()),
    );
    await _load();
  }

  List<String> _friendsFreeDuring(int isoDay, int gapStartMin, int gapEndMin) {
    final freeNames = <String>[];
    for (final f in _friends) {
      bool busy = false;
      for (final c in f.classes) {
        if (!c.enabled || c.isMakeup || c.isExam) continue;
        if (!c.days.contains(isoDay)) continue;
        if (c.startTotalMinutes < gapEndMin && c.endTotalMinutes > gapStartMin) {
          busy = true;
          break;
        }
      }
      if (!busy) freeNames.add(f.name);
    }
    return freeNames;
  }

  String _formatGapDuration(int mins) {
    final h = mins ~/ 60;
    final m = mins % 60;
    if (h > 0 && m > 0) return '${h}h ${m}m';
    if (h > 0) return '${h}h';
    return '${m}m';
  }

  Future<void> _openFreeGapSheet({
    required int isoDay,
    required int gapStartMin,
    required int gapEndMin,
    required ClassReminder nextClass,
  }) async {
    final gapDuration = gapEndMin - gapStartMin;
    final maxSafeNap = (gapDuration - 15).clamp(0, 90);
    final freeFriends = _friendsFreeDuring(isoDay, gapStartMin, gapEndMin);
    final startStr = NightSchedule.formatTime(gapStartMin ~/ 60, gapStartMin % 60);
    final endStr = NightSchedule.formatTime(gapEndMin ~/ 60, gapEndMin % 60);

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.bolt_rounded, size: 18, color: AppColors.accent),
                const SizedBox(width: 8),
                Text(
                  '${_formatGapDuration(gapDuration)} Free Gap',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                const Spacer(),
                Text(
                  '$startStr – $endStr',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.accentBlue,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Before ${nextClass.title}${nextClass.room.isNotEmpty ? ' (Room ${nextClass.room})' : ''}',
              style: const TextStyle(
                fontSize: 12.5,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.groups_outlined,
                    size: 18,
                    color: AppColors.accentBlue,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _friends.isEmpty
                          ? 'Add friends in Free Together to see who is free with you.'
                          : (freeFriends.isEmpty
                              ? 'None of your saved friends are free during this gap.'
                              : 'Free with you: ${freeFriends.join(', ')}'),
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _openFreeTogether();
                    },
                    child: const Text(
                      'Match',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.accentBlue,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'QUICK ACTIONS FOR THIS GAP',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.2,
                color: AppColors.textMuted,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (maxSafeNap >= 15)
                  _gapActionChip(
                    icon: Icons.airline_seat_flat_outlined,
                    label: maxSafeNap >= 20 ? '20m Power Nap' : '${maxSafeNap}m Nap',
                    accent: AppColors.accent,
                    onTap: () async {
                      final dur = maxSafeNap >= 20 ? 20 : maxSafeNap;
                      Navigator.pop(ctx);
                      await NightModeBridge.startPowerNap(dur);
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'Started ${dur}m Power Nap with DND (ends safely before ${nextClass.title}).',
                            ),
                          ),
                        );
                      }
                    },
                  ),
                if (maxSafeNap >= 45)
                  _gapActionChip(
                    icon: Icons.bedtime_outlined,
                    label: '45m Recharge Nap',
                    accent: AppColors.accent,
                    onTap: () async {
                      Navigator.pop(ctx);
                      await NightModeBridge.startPowerNap(45);
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'Started 45m Recharge Nap with DND (ends safely before ${nextClass.title}).',
                            ),
                          ),
                        );
                      }
                    },
                  ),
                _gapActionChip(
                  icon: Icons.do_not_disturb_on_outlined,
                  label: 'Deep Study DND',
                  accent: AppColors.accentBlue,
                  onTap: () async {
                    Navigator.pop(ctx);
                    await NightModeBridge.enableDndNow();
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Deep Study DND enabled for your free gap.'),
                        ),
                      );
                    }
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _gapActionChip({
    required IconData icon,
    required String label,
    required Color accent,
    required VoidCallback onTap,
  }) {
    return TactilePress(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: accent.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(AppColors.radiusPill),
          border: Border.all(color: accent.withValues(alpha: 0.45)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: accent),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: accent,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFreeGapPill({
    required int isoDay,
    required int gapStartMin,
    required int gapEndMin,
    required ClassReminder nextClass,
  }) {
    final dur = gapEndMin - gapStartMin;
    final freeFriends = _friendsFreeDuring(isoDay, gapStartMin, gapEndMin);
    final friendHint = freeFriends.isEmpty
        ? 'Tap for Nap / Study DND'
        : '${freeFriends.take(2).join(', ')}${freeFriends.length > 2 ? ' +${freeFriends.length - 2}' : ''} free';

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TactilePress(
        onTap: () => _openFreeGapSheet(
          isoDay: isoDay,
          gapStartMin: gapStartMin,
          gapEndMin: gapEndMin,
          nextClass: nextClass,
        ),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: AppColors.glassFill,
            borderRadius: BorderRadius.circular(AppColors.radiusPill),
            border: Border.all(
              color: AppColors.accent.withValues(alpha: 0.4),
            ),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.bolt_rounded,
                size: 15,
                color: AppColors.accent,
              ),
              const SizedBox(width: 7),
              Text(
                '${_formatGapDuration(dur)} Free',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.accent,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  friendHint,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              const Icon(
                Icons.chevron_right,
                size: 16,
                color: AppColors.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _confirmClearAll() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text(
          'Clear all classes?',
          style: TextStyle(fontSize: 16, color: AppColors.textPrimary),
        ),
        content: const Text(
          'This removes every class from your schedule. You can re-scan or add classes again anytime.',
          style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text(
              'Cancel',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Clear All',
              style: TextStyle(color: AppColors.danger),
            ),
          ),
        ],
      ),
    );
    if (ok == true) {
      await _save([]);
    }
  }

  Future<void> _startScanFlow() async {
    if (_scanning) return;
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Scan Timetable (Offline)',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w500,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Pick a timetable image to automatically extract classes, days, timings, and room numbers.',
              style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: TactilePress(
                    onTap: () => Navigator.pop(ctx, ImageSource.gallery),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      decoration: BoxDecoration(
                        color: AppColors.accentBlueDim,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppColors.accentBlue.withValues(alpha: 0.45),
                        ),
                      ),
                      child: const Column(
                        children: [
                          Icon(Icons.photo_library_outlined,
                              color: AppColors.accentBlue),
                          SizedBox(height: 6),
                          Text(
                            'Gallery',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.accentBlue,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TactilePress(
                    onTap: () => Navigator.pop(ctx, ImageSource.camera),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      decoration: BoxDecoration(
                        color: AppColors.background,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: const Column(
                        children: [
                          Icon(Icons.camera_alt_outlined,
                              color: AppColors.textPrimary),
                          SizedBox(height: 6),
                          Text(
                            'Camera',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );

    if (source == null) return;

    final picker = ImagePicker();
    final picked = await picker.pickImage(source: source);
    if (picked == null) return;

    setState(() => _scanning = true);
    try {
      // If currently in Exams profile, scan directly as an Exam Date Sheet
      if (_isExamsProfile) {
        final examRes = await ExamOcrService.scanImage(picked.path);
        if (!mounted) return;
        setState(() => _scanning = false);

        if (examRes.exams.isEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                examRes.warning ??
                    'No exams found. Try a clearer, uncropped date sheet image.',
              ),
            ),
          );
          return;
        }

        await NightModeBridge.addExamsToExamsProfile(examRes.exams);
        await _load();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Added ${examRes.exams.length} exam${examRes.exams.length == 1 ? '' : 's'} (Title, Date, Time, Room, Seat No) to Exams profile.',
              ),
            ),
          );
        }
        return;
      }

      final result = await TimetableOcrService.scanImage(picked.path);
      if (!mounted) return;
      setState(() => _scanning = false);

      // Auto-route if user accidentally uploaded an Exam Date Sheet in normal Classes
      if (result.detectedExamSheet && result.detectedExams.isNotEmpty) {
        final examsProfile =
            await NightModeBridge.addExamsToExamsProfile(result.detectedExams);
        if (!mounted) return;
        final openExams = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: AppColors.surface,
            title: const Text(
              'Exam Admit Card Detected',
              style: TextStyle(fontSize: 16, color: AppColors.textPrimary),
            ),
            content: Text(
              'This image looks like an exam admit card, so Hypnos automatically extracted ${result.detectedExams.length} exam${result.detectedExams.length == 1 ? '' : 's'} (Title, Date, Time, Room, and Seat No) and added them to your "${examsProfile.name}" profile.',
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text(
                  'Stay Here',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text(
                  'View Exams Hub',
                  style: TextStyle(color: AppColors.accent),
                ),
              ),
            ],
          ),
        );
        if (openExams == true && mounted) {
          await _openExamsHub();
        }
        return;
      }

      if (result.classes.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              result.warning ??
                  'No classes found. Try a clearer, uncropped timetable image.',
            ),
          ),
        );
        return;
      }

      // If user already has classes, show Automatic Visual Diff (v2/v3 sheet scanner)
      if (_classes.isNotEmpty) {
        final diff = TimetableDiffService.computeDiff(
          existing: _classes,
          scanned: result.classes,
        );
        if (!diff.hasChanges) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'No timetable changes detected — your schedule is already up to date.',
                ),
              ),
            );
          }
          return;
        }
        final updatedList = await showModalBottomSheet<List<ClassReminder>>(
          context: context,
          isScrollControlled: true,
          backgroundColor: AppColors.surface,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
          ),
          builder: (_) => _TimetableDiffSheet(
            existing: _classes,
            diff: diff,
          ),
        );
        if (updatedList != null) {
          await _save(updatedList);
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Timetable diff applied cleanly.'),
              ),
            );
          }
        }
        return;
      }

      final review = await showModalBottomSheet<_ScanImportResult>(
        context: context,
        isScrollControlled: true,
        backgroundColor: AppColors.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
        ),
        builder: (_) => _ScanReviewSheet(
          scanned: result.classes,
          existingClasses: _classes,
        ),
      );

      if (review == null || review.selected.isEmpty) return;

      final updated = review.replaceExisting
          ? List<ClassReminder>.from(review.selected)
          : [..._classes, ...review.selected];
      await _save(updated);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Added ${review.selected.length} class${review.selected.length == 1 ? '' : 'es'} to schedule.',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _scanning = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Scan failed: $e')),
        );
      }
    }
  }

  String _formatDays(List<int> days) {
    if (days.length == 7) return 'Every day';
    if (days.length == 5 &&
        days.contains(1) &&
        days.contains(2) &&
        days.contains(3) &&
        days.contains(4) &&
        days.contains(5)) {
      return 'Weekdays';
    }
    return days.map((d) => _dayLabels[d - 1]).join(' ');
  }

  String? _conflictLabel(ClassReminder item) {
    if (!item.enabled) return null;
    final itemStart = item.startTotalMinutes;
    final itemEnd = item.endTotalMinutes;

    // Exact interval overlap with other enabled classes on shared days
    for (final other in _classes) {
      if (other.id == item.id || !other.enabled) continue;
      final sharesDay = item.days.any((d) => other.days.contains(d));
      if (!sharesDay) continue;
      final otherStart = other.startTotalMinutes;
      final otherEnd = other.endTotalMinutes;
      if (itemStart < otherEnd && otherStart < itemEnd) {
        return 'Overlaps ${other.title}';
      }
    }

    // Check if inside active bedtime window
    if (_schedule.enabled) {
      final bedMin = _schedule.bedHour * 60 + _schedule.bedMinute;
      final wakeMin = _schedule.wakeHour * 60 + _schedule.wakeMinute;
      final inBedtime = bedMin < wakeMin
          ? (itemStart >= bedMin && itemStart < wakeMin)
          : (itemStart >= bedMin || itemStart < wakeMin);
      if (inBedtime) {
        return 'During bedtime';
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final todayIso = now.weekday;
    final todayKey = ClassReminder.dateKey(now);
    final nowMinutes = now.hour * 60 + now.minute;
    final isTimelineView = _dayFilter == -1 || _dayFilter > 0;
    final filterDay = _dayFilter == -1 ? todayIso : _dayFilter;

    final displayed = _dayFilter == 0
        ? _classes
        : _dayFilter == -1
            ? _classes.where((c) => c.occursOnDate(now)).toList()
            : _classes.where((c) => c.days.contains(filterDay)).toList();

    String? nextClassId;
    for (final c in displayed) {
      if (c.enabled &&
          !c.isCancelledOn(todayKey) &&
          c.occursOnDate(now) &&
          c.effectiveStartMinutes(todayKey) > nowMinutes) {
        nextClassId = c.id;
        break;
      }
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(_isExamsProfile ? 'Exams' : 'Classes'),
        actions: [
          if (!_isExamsProfile)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: TactilePress(
                onTap: _openQrMenu,
                child: FrostedGlass(
                  borderRadius: AppColors.radiusPill,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  child: const Icon(
                    Icons.qr_code_2,
                    size: 16,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: TactilePress(
              onTap: _scanning ? null : _startScanFlow,
              child: FrostedGlass(
                borderRadius: AppColors.radiusPill,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_scanning)
                      const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.accentBlue,
                        ),
                      )
                    else
                      const Icon(
                        Icons.document_scanner_outlined,
                        size: 16,
                        color: AppColors.accentBlue,
                      ),
                    const SizedBox(width: 5),
                    const Text(
                      'Scan',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.accentBlue,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: TactilePress(
              onTap: () => _openEditor(),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(
                  color: AppColors.accent,
                  borderRadius: BorderRadius.circular(AppColors.radiusPill),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.add, size: 16, color: AppColors.onAccent),
                    SizedBox(width: 4),
                    Text(
                      'Add',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.onAccent,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.accent,
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 114),
              children: [
                if (_schedule.examWeekPause) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.accentBlueDim,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppColors.accentBlue.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.school_outlined,
                          size: 18,
                          color: AppColors.accentBlue,
                        ),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Text(
                            'Exam Week Mode — Class notifications paused.',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: _toggleExamWeekPause,
                          child: const Text(
                            'Resume',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppColors.accent,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                if (_classes.isNotEmpty) ...[
                  if (!_gridView) ...[
                    UCalWeekRibbon(
                      selectedFilter: _dayFilter,
                      classCountsByWeekday: _weekdayCounts,
                      onSelect: (f) => setState(() => _dayFilter = f),
                    ),
                    const SizedBox(height: 12),
                  ],
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        TactilePress(
                          onTap: () => setState(() => _gridView = !_gridView),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: _gridView
                                  ? AppColors.accent
                                  : AppColors.surface,
                              borderRadius: BorderRadius.circular(AppColors.radiusPill),
                              border: Border.all(
                                color: _gridView
                                    ? AppColors.accent
                                    : AppColors.border,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  _gridView
                                      ? Icons.view_list_rounded
                                      : Icons.grid_view_rounded,
                                  size: 14,
                                  color: _gridView
                                      ? AppColors.onAccent
                                      : AppColors.textSecondary,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  _gridView ? 'List View' : 'Weekly Grid',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: _gridView
                                        ? AppColors.onAccent
                                        : AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (!_isExamsProfile) ...[
                          const SizedBox(width: 8),
                          TactilePress(
                            onTap: () => _openEditor(initialMakeup: true),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 11,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.accentBlueDim,
                                borderRadius: BorderRadius.circular(AppColors.radiusPill),
                                border: Border.all(
                                  color: AppColors.accentBlue
                                      .withValues(alpha: 0.5),
                                ),
                              ),
                              child: const Text(
                                '+ Makeup',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.accentBlue,
                                ),
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(width: 8),
                        TactilePress(
                          onTap: _toggleExamWeekPause,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: _schedule.examWeekPause
                                  ? AppColors.accentBlueDim
                                  : AppColors.surface,
                              borderRadius: BorderRadius.circular(AppColors.radiusPill),
                              border: Border.all(
                                color: _schedule.examWeekPause
                                    ? AppColors.accentBlue
                                    : AppColors.border,
                              ),
                            ),
                            child: Text(
                              _schedule.examWeekPause
                                  ? 'Exam Pause: ON'
                                  : 'Exam Pause',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: _schedule.examWeekPause
                                    ? AppColors.accentBlue
                                    : AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        TactilePress(
                          onTap: _toggleMuteToday,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: _mutedToday
                                  ? AppColors.accentBlueDim
                                  : AppColors.surface,
                              borderRadius: BorderRadius.circular(AppColors.radiusPill),
                              border: Border.all(
                                color: _mutedToday
                                    ? AppColors.accentBlue
                                    : AppColors.border,
                              ),
                            ),
                            child: Text(
                              _mutedToday ? 'Muted Today' : 'Mute Today',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: _mutedToday
                                    ? AppColors.accentBlue
                                    : AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        TactilePress(
                          onTap: _openFreeTogether,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.accentDim,
                              borderRadius: BorderRadius.circular(AppColors.radiusPill),
                              border: Border.all(
                                color: AppColors.accent.withValues(alpha: 0.45),
                              ),
                            ),
                            child: const Text(
                              'Free Together',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppColors.accent,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        TactilePress(
                          onTap: _openExamsHub,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.accentBlueDim,
                              borderRadius: BorderRadius.circular(AppColors.radiusPill),
                              border: Border.all(
                                color: AppColors.accentBlue
                                    .withValues(alpha: 0.45),
                              ),
                            ),
                            child: const Text(
                              'Exams Hub',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppColors.accentBlue,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        TactilePress(
                          onTap: _confirmSemesterEnd,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: BorderRadius.circular(AppColors.radiusPill),
                              border: Border.all(
                                color: AppColors.danger.withValues(alpha: 0.45),
                              ),
                            ),
                            child: const Text(
                              'Semester End',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppColors.danger,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        TactilePress(
                          onTap: _confirmClearAll,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: BorderRadius.circular(AppColors.radiusPill),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: const Text(
                              'Clear All',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: AppColors.danger,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                if (_gridView && _classes.isNotEmpty)
                  _buildWeeklyGridView()
                else if (displayed.isEmpty)
                  StaggeredEntrance(
                    index: 0,
                    child: FrostedGlass(
                      borderRadius: AppColors.radiusCard,
                      padding: const EdgeInsets.all(28),
                      child: Column(
                        children: [
                          Text(
                            _dayFilter == -1
                                ? 'No classes scheduled for today.'
                                : _dayFilter > 0
                                    ? 'No classes scheduled for ${_dayShort[_dayFilter - 1]}.'
                                    : 'No class reminders yet.',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w500,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Add your class time and room number to get notified 15 mins prior and at start time.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 18),
                          Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            alignment: WrapAlignment.center,
                            children: [
                              TactilePress(
                                onTap: _scanning ? null : _startScanFlow,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 11,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.accentBlueDim,
                                    borderRadius: BorderRadius.circular(AppColors.radiusPill),
                                    border: Border.all(
                                      color: AppColors.accentBlue
                                          .withValues(alpha: 0.45),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.document_scanner_outlined,
                                        size: 16,
                                        color: AppColors.accentBlue,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        _isExamsProfile
                                            ? 'Scan Date Sheet'
                                            : 'Scan Timetable',
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.accentBlue,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              if (!_isExamsProfile)
                                TactilePress(
                                  onTap: _scanning ? null : _scanQrTimetable,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 11,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.background,
                                      borderRadius: BorderRadius.circular(AppColors.radiusPill),
                                      border: Border.all(
                                        color: AppColors.border,
                                      ),
                                    ),
                                    child: const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.qr_code_scanner,
                                          size: 16,
                                          color: AppColors.textPrimary,
                                        ),
                                        SizedBox(width: 6),
                                        Text(
                                          'Receive QR',
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.textPrimary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              TactilePress(
                                onTap: () => _isExamsProfile
                                    ? _openExamsHub()
                                    : _openEditor(),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 20,
                                    vertical: 11,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.accent,
                                    borderRadius: BorderRadius.circular(AppColors.radiusPill),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.add,
                                        size: 16,
                                        color: AppColors.onAccent,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        _isExamsProfile
                                            ? 'Open Exams Hub'
                                            : 'Add Class',
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.onAccent,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  ...List.generate(displayed.length, (index) {
                    final item = displayed[index];
                    final isNext = item.id == nextClassId;
                    final conflict = _conflictLabel(item);
                    final card = _buildClassCard(item, isNext, conflict);

                    // Compute clickable Free-Gap pill between consecutive classes on single-day / Today views
                    Widget? gapWidget;
                    final activeSingleDay =
                        _dayFilter == -1 ? now.weekday : _dayFilter;
                    if ((_dayFilter == -1 || _dayFilter > 0) &&
                        index + 1 < displayed.length) {
                      final nextItem = displayed[index + 1];
                      final curEnd = _dayFilter == -1
                          ? item.effectiveEndMinutes(todayKey)
                          : item.endTotalMinutes;
                      final nextStart = _dayFilter == -1
                          ? nextItem.effectiveStartMinutes(todayKey)
                          : nextItem.startTotalMinutes;
                      if (nextStart - curEnd >= 25) {
                        gapWidget = _buildFreeGapPill(
                          isoDay: activeSingleDay,
                          gapStartMin: curEnd,
                          gapEndMin: nextStart,
                          nextClass: nextItem,
                        );
                      }
                    }

                    if (isTimelineView) {
                      final isLast = index == displayed.length - 1;
                      return Column(
                        children: [
                          StaggeredEntrance(
                            index: index,
                            child: IntrinsicHeight(
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  SizedBox(
                                    width: 22,
                                    child: Column(
                                      children: [
                                        const SizedBox(height: 22),
                                        Container(
                                          width: 10,
                                          height: 10,
                                          decoration: BoxDecoration(
                                            color: isNext
                                                ? AppColors.accent
                                                : AppColors.accentBlue,
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                        if (!isLast)
                                          Expanded(
                                            child: Container(
                                              width: 1.5,
                                              margin: const EdgeInsets.symmetric(
                                                vertical: 4,
                                              ),
                                              color: AppColors.border,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(child: card),
                                ],
                              ),
                            ),
                          ),
                          if (gapWidget != null)
                            Padding(
                              padding: const EdgeInsets.only(left: 30),
                              child: gapWidget,
                            ),
                        ],
                      );
                    }

                    return Column(
                      children: [
                        StaggeredEntrance(index: index, child: card),
                        if (gapWidget != null) gapWidget,
                      ],
                    );
                  }),
                const SizedBox(height: 10),
                Text(
                  'Notifications fire ${_schedule.classLeadMinutes} mins before class and at class time with your room number.${_schedule.autoClassDnd ? ' Auto-DND silences phone during class hours.' : ' No alarm rings.'}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textMuted,
                    height: 1.4,
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildWeeklyGridView() {
    final hasWeekend =
        _classes.any((c) => c.days.contains(6) || c.days.contains(7));
    final daysToShow = hasWeekend ? [1, 2, 3, 4, 5, 6, 7] : [1, 2, 3, 4, 5];

    const startHour = 8;
    const endHour = 17;
    const hourHeight = 58.0;
    const totalHeight = (endHour - startHour) * hourHeight;
    const dayColWidth = 108.0;
    const timeColWidth = 44.0;

    final palette = [
      AppColors.accent,
      AppColors.accentBlue,
      const Color(0xFF9B8CFF),
      const Color(0xFF4CD995),
      const Color(0xFFFFB86C),
      const Color(0xFFFF79C6),
    ];

    Color colorForTitle(String title) {
      var hash = 0;
      for (final unit in title.toLowerCase().codeUnits) {
        hash = (hash * 31 + unit) & 0x7fffffff;
      }
      return palette[hash % palette.length];
    }

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      padding: const EdgeInsets.all(10),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header row
            Row(
              children: [
                const SizedBox(width: timeColWidth),
                for (final d in daysToShow)
                  SizedBox(
                    width: dayColWidth,
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          _dayShort[d - 1].toUpperCase(),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.0,
                            color: d == DateTime.now().weekday
                                ? AppColors.accent
                                : AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            SizedBox(
              height: totalHeight,
              width: timeColWidth + daysToShow.length * dayColWidth,
              child: Stack(
                children: [
                  // Horizontal hour lines + labels
                  for (int h = startHour; h < endHour; h++)
                    Positioned(
                      top: (h - startHour) * hourHeight,
                      left: 0,
                      right: 0,
                      child: Row(
                        children: [
                          SizedBox(
                            width: timeColWidth,
                            child: Text(
                              '${h.toString().padLeft(2, '0')}:00',
                              style: const TextStyle(
                                fontSize: 10,
                                color: AppColors.textMuted,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ),
                          Expanded(
                            child: Container(
                              height: 1,
                              color: AppColors.border.withValues(alpha: 0.6),
                            ),
                          ),
                        ],
                      ),
                    ),
                  // Class blocks per day
                  for (int col = 0; col < daysToShow.length; col++)
                    ..._classes
                        .where((c) => c.days.contains(daysToShow[col]))
                        .map((item) {
                      final topMin =
                          (item.startTotalMinutes - startHour * 60).clamp(0, (endHour - startHour) * 60);
                      final durMin =
                          (item.endTotalMinutes - item.startTotalMinutes).clamp(30, 360);
                      final topPx = (topMin / 60.0) * hourHeight;
                      final heightPx = (durMin / 60.0) * hourHeight - 3;
                      final accent = colorForTitle(item.title);
                      return Positioned(
                        top: topPx + 1,
                        left: timeColWidth + col * dayColWidth + 3,
                        width: dayColWidth - 6,
                        height: heightPx < 28 ? 28 : heightPx,
                        child: GestureDetector(
                          onTap: () => _openEditor(existing: item),
                          child: Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: accent.withValues(
                                alpha: item.enabled ? 0.16 : 0.06,
                              ),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: accent.withValues(
                                  alpha: item.enabled ? 0.65 : 0.25,
                                ),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.title,
                                  maxLines: heightPx > 54 ? 2 : 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: item.enabled
                                        ? AppColors.textPrimary
                                        : AppColors.textMuted,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${NightSchedule.formatTime(item.hour, item.minute)} • ${item.room}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 9.5,
                                    color: accent,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildClassCard(
    ClassReminder item,
    bool isNext,
    String? conflict,
  ) {
    final todayKey = ClassReminder.todayKey();
    final isCancelledToday = item.isCancelledOn(todayKey);
    final isMovedToday = item.isMovedOn(todayKey);
    final startStr = NightSchedule.formatTime(
      item.effectiveHour(todayKey),
      item.effectiveMinute(todayKey),
    );
    final endStr = NightSchedule.formatTime(
      item.effectiveEndHour(todayKey),
      item.effectiveEndMinute(todayKey),
    );
    final roomDisplay = item.effectiveRoom(todayKey);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: GestureDetector(
        onLongPress: (item.isMakeup || item.isExam)
            ? null
            : () => _openTodayOverrideSheet(item),
        child: TactilePress(
          onTap: () => _openEditor(existing: item),
          child: FrostedGlass(
            borderRadius: 22,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            borderColor: isNext
                ? AppColors.accent.withValues(alpha: 0.7)
                : isCancelledToday
                    ? AppColors.danger.withValues(alpha: 0.55)
                    : AppColors.glassBorderSoft,
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(
                            startStr,
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w400,
                              decoration: isCancelledToday
                                  ? TextDecoration.lineThrough
                                  : null,
                              color: item.enabled && !isCancelledToday
                                  ? AppColors.textPrimary
                                  : AppColors.textMuted,
                              fontFeatures: const [
                                FontFeature.tabularFigures()
                              ],
                            ),
                          ),
                          Text(
                            '–$endStr',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w400,
                              decoration: isCancelledToday
                                  ? TextDecoration.lineThrough
                                  : null,
                              color: item.enabled && !isCancelledToday
                                  ? AppColors.textSecondary
                                  : AppColors.textMuted,
                              fontFeatures: const [
                                FontFeature.tabularFigures()
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              item.title.isEmpty ? 'Class' : item.title,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                decoration: isCancelledToday
                                    ? TextDecoration.lineThrough
                                    : null,
                                color: item.enabled && !isCancelledToday
                                    ? AppColors.textPrimary
                                    : AppColors.textMuted,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 3.5,
                            ),
                            decoration: BoxDecoration(
                              color: item.enabled && !isCancelledToday
                                  ? AppColors.accentBlueDim
                                  : AppColors.surfaceElevated
                                      .withValues(alpha: 0.7),
                              borderRadius:
                                  BorderRadius.circular(AppColors.radiusPill),
                              border: Border.all(
                                color: item.enabled && !isCancelledToday
                                    ? AppColors.accentBlue
                                        .withValues(alpha: 0.45)
                                    : AppColors.glassBorderSoft,
                              ),
                            ),
                            child: Text(
                              'Room $roomDisplay',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: item.enabled && !isCancelledToday
                                    ? AppColors.accentBlue
                                    : AppColors.textMuted,
                              ),
                            ),
                          ),
                          if (item.isExam)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 3.5,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.accentBlueDim,
                                borderRadius:
                                    BorderRadius.circular(AppColors.radiusPill),
                                border: Border.all(
                                  color: AppColors.accentBlue
                                      .withValues(alpha: 0.45),
                                ),
                              ),
                              child: Text(
                                'Exam • ${item.specificDate ?? ''}',
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.accentBlue,
                                ),
                              ),
                            )
                          else if (item.isMakeup)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.accentDim,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color:
                                      AppColors.accent.withValues(alpha: 0.45),
                                ),
                              ),
                              child: Text(
                                'Makeup • ${item.specificDate}',
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.accent,
                                ),
                              ),
                            ),
                          if (isCancelledToday)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.danger.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Text(
                                'Cancelled Today',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.danger,
                                ),
                              ),
                            ),
                          if (isMovedToday && !isCancelledToday)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.accentBlueDim,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Text(
                                'Moved Today',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.accentBlue,
                                ),
                              ),
                            ),
                          if (isNext)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.accent,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Text(
                                'NEXT',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.8,
                                  color: AppColors.onAccent,
                                ),
                              ),
                            ),
                          if (conflict != null && !isCancelledToday)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.danger.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                conflict,
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppColors.danger,
                                ),
                              ),
                            ),
                          if (!item.isMakeup && !item.isExam)
                            Text(
                              _formatDays(item.days),
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (!item.isMakeup && !item.isExam)
                  IconButton(
                    icon: const Icon(
                      Icons.more_vert,
                      size: 18,
                      color: AppColors.textSecondary,
                    ),
                    tooltip: 'Today override',
                    onPressed: () => _openTodayOverrideSheet(item),
                  ),
                Switch(
                  value: item.enabled,
                  onChanged: (val) async {
                    final list = _classes
                        .map((c) =>
                            c.id == item.id ? c.copyWith(enabled: val) : c)
                        .toList();
                    await _save(list);
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return TactilePress(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? AppColors.accent : AppColors.glassFill,
          borderRadius: BorderRadius.circular(AppColors.radiusPill),
          border: Border.all(
            color: selected ? AppColors.accent : AppColors.glassBorderSoft,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: AppColors.accent.withValues(alpha: 0.25),
                    blurRadius: 10,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? AppColors.onAccent : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _EditorResult {
  final ClassReminder? item;
  final bool deleted;

  const _EditorResult({this.item, this.deleted = false});
}

class _ClassEditorSheet extends StatefulWidget {
  final ClassReminder? existing;
  final bool initialMakeup;

  const _ClassEditorSheet({this.existing, this.initialMakeup = false});

  @override
  State<_ClassEditorSheet> createState() => _ClassEditorSheetState();
}

class _ClassEditorSheetState extends State<_ClassEditorSheet> {
  late TextEditingController _titleController;
  late TextEditingController _roomController;
  late int _hour;
  late int _minute;
  late int _endHour;
  late int _endMinute;
  late List<int> _days;
  late bool _isMakeup;
  late DateTime _makeupDate;
  String? _error;

  static const _dayLabels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _titleController = TextEditingController(text: e?.title ?? '');
    _roomController = TextEditingController(text: e?.room ?? '');
    _hour = e?.hour ?? 9;
    _minute = e?.minute ?? 0;
    _endHour = e?.endHour ?? ((_hour * 60 + _minute + 60) ~/ 60) % 24;
    _endMinute = e?.endMinute ?? (_hour * 60 + _minute + 60) % 60;
    _days = List<int>.from(e?.days ?? [1, 2, 3, 4, 5]);
    _isMakeup = e?.isMakeup ?? widget.initialMakeup;
    _makeupDate = (e?.specificDate != null)
        ? (DateTime.tryParse(e!.specificDate!) ?? DateTime.now())
        : DateTime.now();
  }

  Future<void> _pickMakeupDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _makeupDate.isBefore(DateTime(now.year, now.month, now.day))
          ? now
          : _makeupDate,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 180)),
    );
    if (picked != null) {
      setState(() => _makeupDate = picked);
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _roomController.dispose();
    super.dispose();
  }

  Future<void> _pickStartTime() async {
    final picked = await showSleekTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: _hour, minute: _minute),
      title: 'Start Time',
    );
    if (picked != null) {
      setState(() {
        _hour = picked.hour;
        _minute = picked.minute;
        final startM = _hour * 60 + _minute;
        final endM = _endHour * 60 + _endMinute;
        if (endM <= startM) {
          final nextEnd = startM + 60;
          _endHour = (nextEnd ~/ 60) % 24;
          _endMinute = nextEnd % 60;
        }
      });
    }
  }

  Future<void> _pickEndTime() async {
    final picked = await showSleekTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: _endHour, minute: _endMinute),
      title: 'End Time',
    );
    if (picked != null) {
      setState(() {
        _endHour = picked.hour;
        _endMinute = picked.minute;
      });
    }
  }

  void _toggleDay(int day) {
    setState(() {
      if (_days.contains(day)) {
        if (_days.length == 1) return;
        _days.remove(day);
      } else {
        _days.add(day);
        _days.sort();
      }
    });
  }

  void _save() {
    final room = _roomController.text.trim();
    if (room.isEmpty) {
      setState(() => _error = 'Please enter a room number');
      return;
    }
    final title = _titleController.text.trim();
    final item = ClassReminder(
      id: widget.existing?.id ??
          DateTime.now().millisecondsSinceEpoch.toString(),
      title: title.isEmpty ? 'Class' : title,
      room: room,
      hour: _hour,
      minute: _minute,
      endHour: _endHour,
      endMinute: _endMinute,
      days: _isMakeup ? [_makeupDate.weekday] : _days,
      enabled: widget.existing?.enabled ?? true,
      specificDate: _isMakeup ? ClassReminder.dateKey(_makeupDate) : null,
      cancelledDate: _isMakeup ? null : widget.existing?.cancelledDate,
      overrideDate: _isMakeup ? null : widget.existing?.overrideDate,
      overrideHour: _isMakeup ? null : widget.existing?.overrideHour,
      overrideMinute: _isMakeup ? null : widget.existing?.overrideMinute,
      overrideEndHour: _isMakeup ? null : widget.existing?.overrideEndHour,
      overrideEndMinute: _isMakeup ? null : widget.existing?.overrideEndMinute,
      overrideRoom: _isMakeup ? null : widget.existing?.overrideRoom,
    );
    Navigator.of(context).pop(_EditorResult(item: item));
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + bottomInset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                widget.existing == null ? 'Add Class' : 'Edit Class',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              if (widget.existing != null)
                TextButton(
                  onPressed: () => Navigator.of(context)
                      .pop(const _EditorResult(deleted: true)),
                  child: const Text(
                    'Delete',
                    style: TextStyle(color: AppColors.danger, fontSize: 13),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: TactilePress(
                  onTap: _pickStartTime,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      borderRadius: BorderRadius.circular(AppColors.radiusPill),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'START',
                          style: TextStyle(
                            fontSize: 10,
                            letterSpacing: 1.4,
                            color: AppColors.textMuted,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          NightSchedule.formatTime(_hour, _minute),
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w300,
                            color: AppColors.accent,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TactilePress(
                  onTap: _pickEndTime,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      borderRadius: BorderRadius.circular(AppColors.radiusPill),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'END',
                          style: TextStyle(
                            fontSize: 10,
                            letterSpacing: 1.4,
                            color: AppColors.textMuted,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          NightSchedule.formatTime(_endHour, _endMinute),
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w300,
                            color: AppColors.accentBlue,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _roomController,
            style: const TextStyle(fontSize: 14, color: AppColors.textPrimary),
            decoration: InputDecoration(
              labelText: 'Room Number',
              labelStyle: const TextStyle(color: AppColors.textSecondary),
              hintText: 'e.g. 302 or B-14',
              hintStyle: const TextStyle(color: AppColors.textMuted),
              filled: true,
              fillColor: AppColors.background,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppColors.radiusPill),
                borderSide: const BorderSide(color: AppColors.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppColors.radiusPill),
                borderSide: const BorderSide(color: AppColors.border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppColors.radiusPill),
                borderSide: const BorderSide(color: AppColors.accent),
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _titleController,
            style: const TextStyle(fontSize: 14, color: AppColors.textPrimary),
            decoration: InputDecoration(
              labelText: 'Class Name (optional)',
              labelStyle: const TextStyle(color: AppColors.textSecondary),
              hintText: 'e.g. Algorithms',
              hintStyle: const TextStyle(color: AppColors.textMuted),
              filled: true,
              fillColor: AppColors.background,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppColors.radiusPill),
                borderSide: const BorderSide(color: AppColors.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppColors.radiusPill),
                borderSide: const BorderSide(color: AppColors.border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppColors.radiusPill),
                borderSide: const BorderSide(color: AppColors.accent),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Container(
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(AppColors.radiusPill),
              border: Border.all(color: AppColors.border),
            ),
            child: SwitchListTile(
              dense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 12),
              title: const Text(
                'One-time Makeup Class',
                style: TextStyle(fontSize: 13.5, color: AppColors.textPrimary),
              ),
              subtitle: const Text(
                'Only for a single chosen date (today or future)',
                style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
              ),
              value: _isMakeup,
              onChanged: (v) => setState(() => _isMakeup = v),
            ),
          ),
          const SizedBox(height: 12),
          if (_isMakeup)
            TactilePress(
              onTap: _pickMakeupDate,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(AppColors.radiusPill),
                  border: Border.all(
                    color: AppColors.accentBlue.withValues(alpha: 0.5),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'MAKEUP DATE',
                      style: TextStyle(
                        fontSize: 11,
                        letterSpacing: 1.3,
                        color: AppColors.textMuted,
                      ),
                    ),
                    Row(
                      children: [
                        const Icon(
                          Icons.calendar_today_outlined,
                          size: 15,
                          color: AppColors.accentBlue,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          ClassReminder.dateKey(_makeupDate),
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: AppColors.accentBlue,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            )
          else
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: List.generate(7, (index) {
                final day = index + 1;
                final selected = _days.contains(day);
                return TactilePress(
                  onTap: () => _toggleDay(day),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    width: 38,
                    height: 38,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: selected ? AppColors.accent : AppColors.background,
                      borderRadius: BorderRadius.circular(AppColors.radiusPill),
                      border: Border.all(
                        color: selected ? AppColors.accent : AppColors.border,
                      ),
                    ),
                    child: Text(
                      _dayLabels[index],
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color:
                            selected ? AppColors.onAccent : AppColors.textMuted,
                      ),
                    ),
                  ),
                );
              }),
            ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(
              _error!,
              style: const TextStyle(fontSize: 12, color: AppColors.danger),
            ),
          ],
          const SizedBox(height: 18),
          TactilePress(
            onTap: _save,
            child: Container(
              height: 48,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.accent,
                borderRadius: BorderRadius.circular(AppColors.radiusPill),
              ),
              child: const Text(
                'Save Class',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.onAccent,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ScanImportResult {
  final List<ClassReminder> selected;
  final bool replaceExisting;

  const _ScanImportResult({
    required this.selected,
    required this.replaceExisting,
  });
}

class _ScanReviewSheet extends StatefulWidget {
  final List<ClassReminder> scanned;
  final List<ClassReminder> existingClasses;

  const _ScanReviewSheet({
    required this.scanned,
    required this.existingClasses,
  });

  @override
  State<_ScanReviewSheet> createState() => _ScanReviewSheetState();
}

class _ScanReviewSheetState extends State<_ScanReviewSheet> {
  late List<ClassReminder> _items;
  late List<bool> _selected;
  late List<bool> _isDuplicate;
  bool _replaceExisting = false;

  static const _dayShort = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  bool _matchesExisting(ClassReminder item) {
    final normTitle = item.title.trim().toLowerCase();
    return widget.existingClasses.any((e) =>
        e.hour == item.hour &&
        e.minute == item.minute &&
        e.title.trim().toLowerCase() == normTitle &&
        item.days.any((d) => e.days.contains(d)));
  }

  @override
  void initState() {
    super.initState();
    _items = List<ClassReminder>.from(widget.scanned);
    _isDuplicate = _items.map(_matchesExisting).toList();
    // Auto-uncheck duplicates when appending to prevent duplicate entries
    _selected = _isDuplicate.map((dup) => !dup).toList();
  }

  Future<void> _editScannedItem(int index) async {
    final result = await showModalBottomSheet<_EditorResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (_) => _ClassEditorSheet(existing: _items[index]),
    );
    if (result == null) return;
    setState(() {
      if (result.deleted) {
        _items.removeAt(index);
        _selected.removeAt(index);
        _isDuplicate.removeAt(index);
      } else if (result.item != null) {
        _items[index] = result.item!;
        _isDuplicate[index] = _matchesExisting(result.item!);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final selectedCount = _selected.where((s) => s).length;
    final maxH = MediaQuery.of(context).size.height * 0.82;

    return Container(
      constraints: BoxConstraints(maxHeight: maxH),
      padding: EdgeInsets.fromLTRB(
        20,
        18,
        20,
        MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Scanned ${_items.length} Classes',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              TextButton(
                onPressed: () {
                  final allSelected = selectedCount == _items.length;
                  setState(() {
                    for (int i = 0; i < _selected.length; i++) {
                      _selected[i] = !allSelected;
                    }
                  });
                },
                child: Text(
                  selectedCount == _items.length ? 'Deselect All' : 'Select All',
                  style: const TextStyle(color: AppColors.accentBlue),
                ),
              ),
            ],
          ),
          const Text(
            'Tap any class to edit or remove before importing.',
            style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 12),
          Flexible(
            child: ListView.separated(
              shrinkWrap: true,
              itemCount: _items.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (_, index) {
                final item = _items[index];
                final isDup = _isDuplicate[index] && !_replaceExisting;
                final dayText =
                    item.days.map((d) => _dayShort[d - 1]).join(', ');
                final timeText =
                    '${NightSchedule.formatTime(item.hour, item.minute)}–${NightSchedule.formatTime(item.endHour, item.endMinute)}';
                return InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => _editScannedItem(index),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: _selected[index]
                            ? AppColors.accentBlue.withValues(alpha: 0.45)
                            : AppColors.border,
                      ),
                    ),
                    child: Row(
                      children: [
                        Checkbox(
                          value: _selected[index],
                          activeColor: AppColors.accent,
                          checkColor: AppColors.onAccent,
                          onChanged: (v) =>
                              setState(() => _selected[index] = v ?? false),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      item.title,
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w500,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                  ),
                                  if (isDup)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.surface,
                                        borderRadius: BorderRadius.circular(5),
                                        border:
                                            Border.all(color: AppColors.border),
                                      ),
                                      child: const Text(
                                        'Exists',
                                        style: TextStyle(
                                          fontSize: 10,
                                          color: AppColors.textMuted,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '$dayText  •  $timeText  •  Room ${item.room}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(
                          Icons.edit_outlined,
                          size: 16,
                          color: AppColors.textMuted,
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          if (widget.existingClasses.isNotEmpty) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Checkbox(
                  value: _replaceExisting,
                  activeColor: AppColors.accent,
                  checkColor: AppColors.onAccent,
                  onChanged: (v) {
                    final rep = v ?? false;
                    setState(() {
                      _replaceExisting = rep;
                      if (rep) {
                        for (int i = 0; i < _selected.length; i++) {
                          _selected[i] = true;
                        }
                      }
                    });
                  },
                ),
                const Expanded(
                  child: Text(
                    'Replace existing classes',
                    style: TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          TactilePress(
            onTap: selectedCount == 0
                ? null
                : () {
                    final chosen = <ClassReminder>[];
                    for (int i = 0; i < _items.length; i++) {
                      if (_selected[i]) chosen.add(_items[i]);
                    }
                    Navigator.pop(
                      context,
                      _ScanImportResult(
                        selected: chosen,
                        replaceExisting: _replaceExisting,
                      ),
                    );
                  },
            child: Container(
              height: 48,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selectedCount == 0 ? AppColors.border : AppColors.accent,
                borderRadius: BorderRadius.circular(AppColors.radiusPill),
              ),
              child: Text(
                'Import $selectedCount Class${selectedCount == 1 ? '' : 'es'}',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: selectedCount == 0
                      ? AppColors.textMuted
                      : AppColors.onAccent,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}


class _TimetableDiffSheet extends StatefulWidget {
  final List<ClassReminder> existing;
  final TimetableDiffResult diff;

  const _TimetableDiffSheet({
    required this.existing,
    required this.diff,
  });

  @override
  State<_TimetableDiffSheet> createState() => _TimetableDiffSheetState();
}

class _TimetableDiffSheetState extends State<_TimetableDiffSheet> {
  late final Set<String> _acceptMoves;
  late final Set<String> _acceptAdds;
  late final Set<String> _acceptRemoves;

  @override
  void initState() {
    super.initState();
    _acceptMoves = widget.diff.moved.map((m) => m.oldItem.id).toSet();
    _acceptAdds = widget.diff.added.map((a) => a.id).toSet();
    _acceptRemoves = widget.diff.removed.map((r) => r.id).toSet();
  }

  @override
  Widget build(BuildContext context) {
    final totalSelected =
        _acceptMoves.length + _acceptAdds.length + _acceptRemoves.length;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.84,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Timetable Changes Detected',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${widget.diff.moved.length} moved  •  ${widget.diff.added.length} added  •  ${widget.diff.removed.length} removed  •  ${widget.diff.unchanged.length} unchanged',
                style: const TextStyle(
                  fontSize: 12.5,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 14),
              Expanded(
                child: ListView(
                  children: [
                    if (widget.diff.moved.isNotEmpty) ...[
                      const Text(
                        'MOVED / UPDATED',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.2,
                          color: AppColors.accentBlue,
                        ),
                      ),
                      const SizedBox(height: 6),
                      ...widget.diff.moved.map((m) {
                        final id = m.oldItem.id;
                        return _diffTile(
                          checked: _acceptMoves.contains(id),
                          badge: 'MOVED',
                          badgeColor: AppColors.accentBlue,
                          title: m.newItem.title,
                          subtitle: m.summaryChange(),
                          onChanged: (v) => setState(() {
                            if (v) {
                              _acceptMoves.add(id);
                            } else {
                              _acceptMoves.remove(id);
                            }
                          }),
                        );
                      }),
                      const SizedBox(height: 12),
                    ],
                    if (widget.diff.added.isNotEmpty) ...[
                      const Text(
                        'NEW CLASSES',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.2,
                          color: AppColors.accent,
                        ),
                      ),
                      const SizedBox(height: 6),
                      ...widget.diff.added.map((a) {
                        final time = NightSchedule.formatTime(a.hour, a.minute);
                        return _diffTile(
                          checked: _acceptAdds.contains(a.id),
                          badge: 'ADDED',
                          badgeColor: AppColors.accent,
                          title: a.title,
                          subtitle: '$time${a.room.isNotEmpty ? '  •  Room ${a.room}' : ''}',
                          onChanged: (v) => setState(() {
                            if (v) {
                              _acceptAdds.add(a.id);
                            } else {
                              _acceptAdds.remove(a.id);
                            }
                          }),
                        );
                      }),
                      const SizedBox(height: 12),
                    ],
                    if (widget.diff.removed.isNotEmpty) ...[
                      const Text(
                        'NOT IN NEW SHEET',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.2,
                          color: AppColors.danger,
                        ),
                      ),
                      const SizedBox(height: 6),
                      ...widget.diff.removed.map((r) {
                        final time = NightSchedule.formatTime(r.hour, r.minute);
                        return _diffTile(
                          checked: _acceptRemoves.contains(r.id),
                          badge: 'REMOVE',
                          badgeColor: AppColors.danger,
                          title: r.title,
                          subtitle: '$time${r.room.isNotEmpty ? '  •  Room ${r.room}' : ''}',
                          onChanged: (v) => setState(() {
                            if (v) {
                              _acceptRemoves.add(r.id);
                            } else {
                              _acceptRemoves.remove(r.id);
                            }
                          }),
                        );
                      }),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),
              ShimmerGlowButton(
                height: 46,
                onTap: totalSelected == 0
                    ? null
                    : () {
                        final merged = TimetableDiffService.applyDiff(
                          existing: widget.existing,
                          diff: widget.diff,
                          acceptedMoveIds: _acceptMoves,
                          acceptedAddIds: _acceptAdds,
                          acceptedRemoveIds: _acceptRemoves,
                        );
                        Navigator.pop(context, merged);
                      },
                child: Text(
                  'Apply $totalSelected Change${totalSelected == 1 ? '' : 's'}',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: totalSelected == 0
                        ? AppColors.textMuted
                        : AppColors.onAccent,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _diffTile({
    required bool checked,
    required String badge,
    required Color badgeColor,
    required String title,
    required String subtitle,
    required ValueChanged<bool> onChanged,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: checked
              ? badgeColor.withValues(alpha: 0.45)
              : AppColors.border,
        ),
      ),
      child: Row(
        children: [
          Checkbox(
            value: checked,
            activeColor: badgeColor,
            checkColor: AppColors.onAccent,
            onChanged: (v) => onChanged(v ?? false),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: badgeColor.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Text(
                        badge,
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          color: badgeColor,
                        ),
                      ),
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        title,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
