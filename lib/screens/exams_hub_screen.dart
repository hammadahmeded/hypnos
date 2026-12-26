import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../models/class_reminder.dart';
import '../models/exam_item.dart';
import '../models/night_schedule.dart';
import '../services/exam_ocr_service.dart';
import '../services/night_mode_bridge.dart';
import '../theme/app_theme.dart';
import '../widgets/animated_components.dart';
import '../widgets/time_picker_sheet.dart';

class ExamsHubScreen extends StatefulWidget {
  final int initialTab; // 0 = Exams, 1 = Deadlines
  final bool isTab;

  const ExamsHubScreen({
    super.key,
    this.initialTab = 0,
    this.isTab = false,
  });

  @override
  State<ExamsHubScreen> createState() => _ExamsHubScreenState();
}

class _ExamsHubScreenState extends State<ExamsHubScreen> {
  int _tab = 0;
  List<ExamItem> _exams = [];
  List<DeadlineItem> _deadlines = [];
  bool _loading = true;
  bool _scanning = false;

  @override
  void initState() {
    super.initState();
    _tab = widget.initialTab;
    NightModeBridge.dataVersionNotifier.addListener(_onExternalDataChanged);
    _load();
  }

  @override
  void dispose() {
    NightModeBridge.dataVersionNotifier.removeListener(_onExternalDataChanged);
    super.dispose();
  }

  void _onExternalDataChanged() {
    if (mounted) _load(checkCleanup: false);
  }

  Future<void> _load({bool checkCleanup = true}) async {
    final autoCleared = checkCleanup
        ? await NightModeBridge.cleanupExpiredExamsIfFinished()
        : false;
    final results = await Future.wait<dynamic>([
      NightModeBridge.loadExams(),
      NightModeBridge.loadDeadlines(),
    ]);
    final exams = results[0] as List<ExamItem>;
    final deadlines = results[1] as List<DeadlineItem>;
    if (!mounted) return;
    setState(() {
      _exams = exams;
      _deadlines = deadlines;
      _loading = false;
    });
    if (autoCleared && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Last exam wrapped up — previous exam schedule was automatically cleared.',
          ),
        ),
      );
    }
  }

  Future<void> _saveExams(List<ExamItem> updated) async {
    await NightModeBridge.saveAndSyncExams(updated);
    final reloaded = await NightModeBridge.loadExams();
    if (mounted) {
      setState(() => _exams = reloaded);
    }
  }

  Future<void> _saveDeadlines(List<DeadlineItem> updated) async {
    await NightModeBridge.saveDeadlines(updated);
    final reloaded = await NightModeBridge.loadDeadlines();
    if (mounted) {
      setState(() => _deadlines = reloaded);
    }
  }

  Future<void> _scanExamDateSheet() async {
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
              'Scan Exam Admit Card (Offline)',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w500,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Extracts Title, Date, Time, Room, and Seat No directly into your Exams profile.',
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
                          Icon(
                            Icons.photo_library_outlined,
                            color: AppColors.accentBlue,
                          ),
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
                          Icon(
                            Icons.camera_alt_outlined,
                            color: AppColors.textPrimary,
                          ),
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
    final picked = await ImagePicker().pickImage(source: source);
    if (picked == null) return;

    setState(() => _scanning = true);
    try {
      final result = await ExamOcrService.scanImage(picked.path);
      if (!mounted) return;
      setState(() => _scanning = false);

      if (result.exams.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              result.warning ??
                  'No exams found. Try a clearer, uncropped date sheet image.',
            ),
          ),
        );
        return;
      }

      final review = await showModalBottomSheet<_ExamScanImportResult>(
        context: context,
        isScrollControlled: true,
        backgroundColor: AppColors.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
        ),
        builder: (_) => _ExamScanReviewSheet(scanned: result.exams),
      );

      if (review == null || review.selected.isEmpty) return;
      await NightModeBridge.addExamsToExamsProfile(
        review.selected,
        replace: review.replaceExisting,
      );
      await _load();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Added ${review.selected.length} exam${review.selected.length == 1 ? '' : 's'} to Exams profile.',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _scanning = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Exam OCR scan failed: $e')),
        );
      }
    }
  }

  Future<void> _openExamEditor({ExamItem? existing}) async {
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final roomCtrl = TextEditingController(text: existing?.room ?? '');
    final seatCtrl = TextEditingController(text: existing?.seatNo ?? '');
    DateTime pickedDate = existing?.startDateTime ?? DateTime.now();
    int hour = existing?.hour ?? 9;
    int minute = existing?.minute ?? 0;

    final res = await showModalBottomSheet<ExamItem>(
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
                existing == null ? 'Add Exam' : 'Edit Exam',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: titleCtrl,
                style: const TextStyle(fontSize: 14, color: AppColors.textPrimary),
                decoration: InputDecoration(
                  labelText: 'Exam Title',
                  hintText: 'e.g. Data Structures',
                  labelStyle: const TextStyle(color: AppColors.textSecondary),
                  hintStyle: const TextStyle(color: AppColors.textMuted),
                  filled: true,
                  fillColor: AppColors.background,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: AppColors.border),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TactilePress(
                      onTap: () async {
                        final d = await showDatePicker(
                          context: ctx,
                          initialDate: pickedDate,
                          firstDate: DateTime(2024),
                          lastDate: DateTime(2035),
                        );
                        if (d != null) setS(() => pickedDate = d);
                      },
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.background,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'DATE',
                              style: TextStyle(
                                fontSize: 10,
                                color: AppColors.textMuted,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              ClassReminder.dateKey(pickedDate),
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimary,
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
                        final t = await showSleekTimePicker(
                          context: ctx,
                          initialTime: TimeOfDay(hour: hour, minute: minute),
                          title: 'Exam Time',
                        );
                        if (t != null) {
                          setS(() {
                            hour = t.hour;
                            minute = t.minute;
                          });
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.background,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'TIME',
                              style: TextStyle(
                                fontSize: 10,
                                color: AppColors.textMuted,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              NightSchedule.formatTime(hour, minute),
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: AppColors.accent,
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
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: roomCtrl,
                      style: const TextStyle(
                        fontSize: 14,
                        color: AppColors.textPrimary,
                      ),
                      decoration: InputDecoration(
                        labelText: 'Room',
                        hintText: 'e.g. G10, F01',
                        labelStyle:
                            const TextStyle(color: AppColors.textSecondary),
                        hintStyle: const TextStyle(color: AppColors.textMuted),
                        filled: true,
                        fillColor: AppColors.background,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(color: AppColors.border),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: seatCtrl,
                      style: const TextStyle(
                        fontSize: 14,
                        color: AppColors.textPrimary,
                      ),
                      decoration: InputDecoration(
                        labelText: 'Seat No',
                        hintText: 'e.g. C-1, F-5',
                        labelStyle:
                            const TextStyle(color: AppColors.textSecondary),
                        hintStyle: const TextStyle(color: AppColors.textMuted),
                        filled: true,
                        fillColor: AppColors.background,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(color: AppColors.border),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TactilePress(
                onTap: () {
                  final title = titleCtrl.text.trim();
                  if (title.isEmpty) return;
                  Navigator.pop(
                    ctx,
                    ExamItem(
                      id: existing?.id ??
                          DateTime.now().millisecondsSinceEpoch.toString(),
                      title: title,
                      date: ClassReminder.dateKey(pickedDate),
                      hour: hour,
                      minute: minute,
                      room: roomCtrl.text.trim(),
                      seatNo: seatCtrl.text.trim(),
                    ),
                  );
                },
                child: Container(
                  height: 46,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.accent,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Text(
                    'Save Exam',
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

    titleCtrl.dispose();
    roomCtrl.dispose();
    seatCtrl.dispose();
    if (res == null) return;

    final updated = List<ExamItem>.from(_exams);
    final idx = updated.indexWhere((e) => e.id == res.id);
    if (idx >= 0) {
      updated[idx] = res;
    } else {
      updated.add(res);
    }
    await _saveExams(updated);
  }

  Future<void> _openDeadlineEditor({DeadlineItem? existing}) async {
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final courseCtrl = TextEditingController(text: existing?.course ?? '');
    DateTime pickedDate = existing?.dueDateTime ??
        DateTime.now().add(const Duration(days: 1));
    int hour = existing?.dueHour ?? 23;
    int minute = existing?.dueMinute ?? 59;

    final res = await showModalBottomSheet<DeadlineItem>(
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
                existing == null ? 'Add Deadline' : 'Edit Deadline',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: titleCtrl,
                style: const TextStyle(fontSize: 14, color: AppColors.textPrimary),
                decoration: InputDecoration(
                  labelText: 'Assignment / Quiz Title',
                  hintText: 'e.g. Lab 4 Submission',
                  labelStyle: const TextStyle(color: AppColors.textSecondary),
                  hintStyle: const TextStyle(color: AppColors.textMuted),
                  filled: true,
                  fillColor: AppColors.background,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: AppColors.border),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: courseCtrl,
                style: const TextStyle(fontSize: 14, color: AppColors.textPrimary),
                decoration: InputDecoration(
                  labelText: 'Course (optional)',
                  hintText: 'e.g. Web Technologies',
                  labelStyle: const TextStyle(color: AppColors.textSecondary),
                  hintStyle: const TextStyle(color: AppColors.textMuted),
                  filled: true,
                  fillColor: AppColors.background,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: AppColors.border),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TactilePress(
                      onTap: () async {
                        final d = await showDatePicker(
                          context: ctx,
                          initialDate: pickedDate,
                          firstDate: DateTime(2024),
                          lastDate: DateTime(2035),
                        );
                        if (d != null) setS(() => pickedDate = d);
                      },
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.background,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'DUE DATE',
                              style: TextStyle(
                                fontSize: 10,
                                color: AppColors.textMuted,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              ClassReminder.dateKey(pickedDate),
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimary,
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
                        final t = await showSleekTimePicker(
                          context: ctx,
                          initialTime: TimeOfDay(hour: hour, minute: minute),
                          title: 'Due Time',
                        );
                        if (t != null) {
                          setS(() {
                            hour = t.hour;
                            minute = t.minute;
                          });
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.background,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'DUE TIME',
                              style: TextStyle(
                                fontSize: 10,
                                color: AppColors.textMuted,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              NightSchedule.formatTime(hour, minute),
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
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
              const SizedBox(height: 16),
              TactilePress(
                onTap: () {
                  final title = titleCtrl.text.trim();
                  if (title.isEmpty) return;
                  Navigator.pop(
                    ctx,
                    DeadlineItem(
                      id: existing?.id ??
                          DateTime.now().millisecondsSinceEpoch.toString(),
                      title: title,
                      course: courseCtrl.text.trim(),
                      dueDate: ClassReminder.dateKey(pickedDate),
                      dueHour: hour,
                      dueMinute: minute,
                      completed: existing?.completed ?? false,
                    ),
                  );
                },
                child: Container(
                  height: 46,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.accent,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Text(
                    'Save Deadline',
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

    titleCtrl.dispose();
    courseCtrl.dispose();
    if (res == null) return;

    final updated = List<DeadlineItem>.from(_deadlines);
    final idx = updated.indexWhere((d) => d.id == res.id);
    if (idx >= 0) {
      updated[idx] = res;
    } else {
      updated.add(res);
    }
    await _saveDeadlines(updated);
  }

  Future<void> _confirmClearExams() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text(
          'Clear Exam Schedule?',
          style: TextStyle(fontSize: 16, color: AppColors.textPrimary),
        ),
        content: const Text(
          'Removes all exams from your Exams profile. Note: Hypnos also auto-clears exams once your last exam finishes.',
          style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel',
                style: TextStyle(color: AppColors.textSecondary)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Clear Exams',
                style: TextStyle(color: AppColors.danger)),
          ),
        ],
      ),
    );
    if (ok == true) {
      await _saveExams([]);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor:
          widget.isTab ? Colors.transparent : AppColors.background,
      appBar: AppBar(
        automaticallyImplyLeading: !widget.isTab,
        title: Text(widget.isTab ? 'Exams' : 'Exams & Deadlines'),
        actions: [
          if (_tab == 0)
            IconButton(
              tooltip: 'Scan Date Sheet (OCR)',
              icon: _scanning
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.accent,
                      ),
                    )
                  : const Icon(Icons.document_scanner_outlined, size: 20),
              onPressed: _scanning ? null : _scanExamDateSheet,
            ),
          IconButton(
            tooltip: _tab == 0 ? 'Add Exam' : 'Add Deadline',
            icon: const Icon(Icons.add, size: 22),
            onPressed: () =>
                _tab == 0 ? _openExamEditor() : _openDeadlineEditor(),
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
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: _SegmentButton(
                          label: 'Exams (${_exams.length})',
                          selected: _tab == 0,
                          onTap: () => setState(() => _tab = 0),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _SegmentButton(
                          label:
                              'Deadlines (${_deadlines.where((d) => !d.completed).length})',
                          selected: _tab == 1,
                          onTap: () => setState(() => _tab = 1),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: _tab == 0 ? _buildExamsBody() : _buildDeadlinesBody(),
                ),
              ],
            ),
    );
  }

  Widget _buildExamsBody() {
    if (_exams.isEmpty) {
      return ListView(
        padding: EdgeInsets.fromLTRB(16, 8, 16, widget.isTab ? 114 : 32),
        children: [
          FrostedGlass(
            borderRadius: AppColors.radiusCard,
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                const Icon(
                  Icons.school_outlined,
                  size: 36,
                  color: AppColors.accentBlue,
                ),
                const SizedBox(height: 12),
                const Text(
                  'No exam admit card loaded',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Scan your exam admit card offline — Hypnos extracts Title, Date, Time, Room, and Seat No, syncs alarms, and auto-clears after your final exam ends.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 18),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  alignment: WrapAlignment.center,
                  children: [
                    TactilePress(
                      onTap: _scanning ? null : _scanExamDateSheet,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 11,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.accentBlueDim,
                          borderRadius:
                              BorderRadius.circular(AppColors.radiusPill),
                          border: Border.all(
                            color: AppColors.accentBlue.withValues(alpha: 0.45),
                          ),
                        ),
                        child: const Text(
                          'Scan Admit Card (OCR)',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.accentBlue,
                          ),
                        ),
                      ),
                    ),
                    TactilePress(
                      onTap: () => _openExamEditor(),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 11,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.accent,
                          borderRadius:
                              BorderRadius.circular(AppColors.radiusPill),
                        ),
                        child: const Text(
                          'Add Exam',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.onAccent,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      );
    }

    final now = DateTime.now();
    return ListView(
      padding: EdgeInsets.fromLTRB(16, 0, 16, widget.isTab ? 114 : 32),
      children: [
        FrostedGlass(
          borderRadius: 18,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          tintColor: AppColors.accentBlueDim.withValues(alpha: 0.72),
          borderColor: AppColors.accentBlue.withValues(alpha: 0.4),
          child: Row(
            children: [
              const Icon(
                Icons.auto_delete_outlined,
                size: 16,
                color: AppColors.accentBlue,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Exams auto-delete once your final exam finishes.',
                  style: TextStyle(fontSize: 12, color: AppColors.textPrimary),
                ),
              ),
              GestureDetector(
                onTap: _confirmClearExams,
                child: const Text(
                  'Clear',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.danger,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        ...List.generate(_exams.length, (i) {
          final exam = _exams[i];
          final finished = exam.isFinishedAt(now);
          final ongoing = exam.isOngoingAt(now);
          final venueBadge =
              (exam.room.trim().isNotEmpty || exam.seatNo.trim().isNotEmpty)
                  ? exam.venueLabel
                  : null;

          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: TactilePress(
              onTap: () => _openExamEditor(existing: exam),
              child: FrostedGlass(
                borderRadius: 22,
                padding: const EdgeInsets.all(14),
                borderColor: ongoing
                    ? AppColors.accent.withValues(alpha: 0.65)
                    : AppColors.glassBorderSoft,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            exam.title,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: finished
                                  ? AppColors.textMuted
                                  : AppColors.textPrimary,
                              decoration: finished
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                '${exam.formattedDateShort()}  •  ${exam.formattedTime()}',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: AppColors.textSecondary,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                              if (venueBadge != null)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.accentBlueDim,
                                    borderRadius: BorderRadius.circular(
                                        AppColors.radiusPill),
                                  ),
                                  child: Text(
                                    venueBadge,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.accentBlue,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: finished
                                ? AppColors.surfaceElevated
                                    .withValues(alpha: 0.7)
                                : (ongoing
                                    ? AppColors.accent
                                    : AppColors.accentDim),
                            borderRadius:
                                BorderRadius.circular(AppColors.radiusPill),
                          ),
                          child: Text(
                            exam.countdownLabel(now),
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: finished
                                  ? AppColors.textMuted
                                  : (ongoing
                                      ? AppColors.onAccent
                                      : AppColors.accent),
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        GestureDetector(
                          onTap: () {
                            final next = List<ExamItem>.from(_exams)
                              ..removeWhere((e) => e.id == exam.id);
                            _saveExams(next);
                          },
                          child: const Icon(
                            Icons.delete_outline,
                            size: 18,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildDeadlinesBody() {
    if (_deadlines.isEmpty) {
      return ListView(
        padding: EdgeInsets.fromLTRB(16, 8, 16, widget.isTab ? 114 : 32),
        children: [
          FrostedGlass(
            borderRadius: AppColors.radiusCard,
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                const Icon(
                  Icons.assignment_turned_in_outlined,
                  size: 36,
                  color: AppColors.accent,
                ),
                const SizedBox(height: 12),
                const Text(
                  'No upcoming deadlines',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Track assignments, labs, and project submissions here. Today\'s due items also appear in your Morning Briefing.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 18),
                TactilePress(
                  onTap: () => _openDeadlineEditor(),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 22,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.accent,
                      borderRadius:
                          BorderRadius.circular(AppColors.radiusPill),
                    ),
                    child: const Text(
                      'Add Deadline',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.onAccent,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }

    final now = DateTime.now();
    return ListView.separated(
      padding: EdgeInsets.fromLTRB(16, 0, 16, widget.isTab ? 114 : 32),
      itemCount: _deadlines.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (_, i) {
        final item = _deadlines[i];
        final overdue = item.isOverdueAt(now);
        return TactilePress(
          onTap: () => _openDeadlineEditor(existing: item),
          child: FrostedGlass(
            borderRadius: 22,
            padding: const EdgeInsets.all(14),
            borderColor: overdue
                ? AppColors.danger.withValues(alpha: 0.55)
                : AppColors.glassBorderSoft,
            child: Row(
              children: [
                Checkbox(
                  value: item.completed,
                  activeColor: AppColors.accent,
                  checkColor: AppColors.onAccent,
                  onChanged: (val) {
                    final next = List<DeadlineItem>.from(_deadlines);
                    next[i] = item.copyWith(completed: val ?? false);
                    _saveDeadlines(next);
                  },
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          color: item.completed
                              ? AppColors.textMuted
                              : AppColors.textPrimary,
                          decoration: item.completed
                              ? TextDecoration.lineThrough
                              : null,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${item.course.isNotEmpty ? '${item.course}  •  ' : ''}${item.dueDate} at ${item.formattedTime()}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: item.completed
                        ? AppColors.background
                        : (overdue
                            ? AppColors.danger.withValues(alpha: 0.16)
                            : AppColors.accentBlueDim),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    item.countdownLabel(now),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: item.completed
                          ? AppColors.textMuted
                          : (overdue
                              ? AppColors.danger
                              : AppColors.accentBlue),
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(
                    Icons.delete_outline,
                    size: 18,
                    color: AppColors.textMuted,
                  ),
                  onPressed: () {
                    final next = List<DeadlineItem>.from(_deadlines)
                      ..removeWhere((d) => d.id == item.id);
                    _saveDeadlines(next);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SegmentButton extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _SegmentButton({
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
        height: 42,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? AppColors.accent : AppColors.glassFill,
          borderRadius: BorderRadius.circular(AppColors.radiusPill),
          border: Border.all(
            color: selected ? AppColors.accent : AppColors.glassBorderSoft,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: AppColors.accent.withValues(alpha: 0.28),
                    blurRadius: 12,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: selected ? AppColors.onAccent : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _ExamScanImportResult {
  final List<ExamItem> selected;
  final bool replaceExisting;

  const _ExamScanImportResult({
    required this.selected,
    required this.replaceExisting,
  });
}

class _ExamScanReviewSheet extends StatefulWidget {
  final List<ExamItem> scanned;

  const _ExamScanReviewSheet({required this.scanned});

  @override
  State<_ExamScanReviewSheet> createState() => _ExamScanReviewSheetState();
}

class _ExamScanReviewSheetState extends State<_ExamScanReviewSheet> {
  late List<ExamItem> _items;
  late List<bool> _checked;
  bool _replaceExisting = false;

  @override
  void initState() {
    super.initState();
    _items = List<ExamItem>.from(widget.scanned);
    _checked = List<bool>.filled(_items.length, true);
  }

  @override
  Widget build(BuildContext context) {
    final selectedCount = _checked.where((v) => v).length;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.82,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Detected ${_items.length} Exam${_items.length == 1 ? '' : 's'}',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Extracted Title, Date, Time, Room, and Seat No. Review before adding to Exams profile.',
                style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Checkbox(
                    value: _replaceExisting,
                    activeColor: AppColors.accent,
                    checkColor: AppColors.onAccent,
                    onChanged: (v) =>
                        setState(() => _replaceExisting = v ?? false),
                  ),
                  const Expanded(
                    child: Text(
                      'Replace existing exams schedule',
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Expanded(
                child: ListView.separated(
                  itemCount: _items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (_, i) {
                    final e = _items[i];
                    final venueText = (e.room.trim().isNotEmpty ||
                            e.seatNo.trim().isNotEmpty)
                        ? '  •  ${e.venueLabel}'
                        : '';
                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.background,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        children: [
                          Checkbox(
                            value: _checked[i],
                            activeColor: AppColors.accent,
                            checkColor: AppColors.onAccent,
                            onChanged: (v) =>
                                setState(() => _checked[i] = v ?? false),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  e.title,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  '${e.formattedDateShort()}  •  ${e.formattedTime()}$venueText',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 14),
              TactilePress(
                onTap: selectedCount == 0
                    ? null
                    : () {
                        final picked = <ExamItem>[];
                        for (int i = 0; i < _items.length; i++) {
                          if (_checked[i]) picked.add(_items[i]);
                        }
                        Navigator.pop(
                          context,
                          _ExamScanImportResult(
                            selected: picked,
                            replaceExisting: _replaceExisting,
                          ),
                        );
                      },
                child: Container(
                  height: 46,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: selectedCount == 0
                        ? AppColors.border
                        : AppColors.accent,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Text(
                    'Add $selectedCount Exam${selectedCount == 1 ? '' : 's'} to Exams Profile',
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
        ),
      ),
    );
  }
}
