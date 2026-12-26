import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/night_schedule.dart';
import '../services/ics_export_service.dart';
import '../services/night_mode_bridge.dart';
import '../services/update_check_service.dart';
import '../theme/app_theme.dart';
import '../widgets/animated_components.dart';
import '../widgets/time_picker_sheet.dart';
import 'alarm_puzzle_screen.dart';
import 'exams_hub_screen.dart';
import 'history_screen.dart';
import 'onboarding_screen.dart';
import 'permissions_screen.dart';

class SettingsScreen extends StatefulWidget {
  final NightSchedule? initialSchedule;
  final bool isTab;

  const SettingsScreen({
    super.key,
    this.initialSchedule,
    this.isTab = false,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  NightSchedule _schedule = NightSchedule.defaults();
  bool _loading = true;
  bool _checkingUpdate = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialSchedule != null) {
      _schedule = widget.initialSchedule!;
      _loading = false;
    } else {
      _load();
    }
  }

  Future<void> _load() async {
    final loaded = await NightModeBridge.loadSchedule();
    if (mounted) {
      setState(() {
        _schedule = loaded;
        _loading = false;
      });
    }
  }

  Future<void> _update(NightSchedule updated) async {
    setState(() => _schedule = updated);
    await NightModeBridge.saveAndSyncSchedule(updated);
  }

  Future<void> _pickTone() async {
    final picked = await NightModeBridge.pickAlarmTone();
    if (picked == null) return;
    await _update(
      _schedule.copyWith(
        alarmToneUri: picked.uri,
        clearAlarmToneUri: picked.uri == null,
        alarmToneTitle: picked.title,
      ),
    );
  }

  Future<void> _checkForUpdates() async {
    if (_checkingUpdate) return;
    setState(() => _checkingUpdate = true);
    try {
      final res = await UpdateCheckService.checkForUpdates();
      if (!mounted) return;
      setState(() => _checkingUpdate = false);

      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: AppColors.surface,
          title: Text(
            res.hasUpdate
                ? 'Update Available: v${res.latestVersion}'
                : 'You\'re Up to Date',
            style: const TextStyle(fontSize: 16, color: AppColors.textPrimary),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  res.hasUpdate
                      ? 'Current: v${res.currentVersion}  →  Latest: v${res.latestVersion}'
                      : 'Hypnos v${res.currentVersion} is the latest release on GitHub.',
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
                if (res.hasUpdate && res.releaseNotes.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    res.releaseNotes,
                    style: const TextStyle(
                      fontSize: 12,
                      height: 1.45,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text(
                'Close',
                style: TextStyle(color: AppColors.textSecondary),
              ),
            ),
            if (res.hasUpdate)
              TextButton(
                onPressed: () async {
                  Navigator.pop(ctx);
                  final url = res.arm64ApkUrl ??
                      res.universalApkUrl ??
                      res.releasePageUrl;
                  await NightModeBridge.openExternalUrl(url);
                },
                child: const Text(
                  'Download APK',
                  style: TextStyle(color: AppColors.accent),
                ),
              ),
          ],
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(() => _checkingUpdate = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not check for updates: $e'),
            backgroundColor: AppColors.surface,
          ),
        );
      }
    }
  }

  Future<void> _exportBackup() async {
    final json = await NightModeBridge.exportBackupJson();
    await Clipboard.setData(ClipboardData(text: json));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Schedule, exams, and classes backup copied to clipboard.'),
          backgroundColor: AppColors.surface,
        ),
      );
    }
  }

  Future<void> _exportIcsCalendar() async {
    final classes = await NightModeBridge.loadClasses();
    final exams = await NightModeBridge.loadExams();
    final deadlines = await NightModeBridge.loadDeadlines();

    if (classes.isEmpty && exams.isEmpty && deadlines.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Nothing to export — add classes, exams, or deadlines first.'),
            backgroundColor: AppColors.surface,
          ),
        );
      }
      return;
    }

    final ics = IcsExportService.generateIcs(
      classes: classes,
      exams: exams,
      deadlines: deadlines,
    );
    await Clipboard.setData(ClipboardData(text: ics));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Calendar (.ics) copied to clipboard — paste into a .ics file to import into Google Calendar or Outlook.',
          ),
          backgroundColor: AppColors.surface,
        ),
      );
    }
  }

  Future<void> _importBackup() async {
    final controller = TextEditingController();
    final raw = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text(
          'Import Backup JSON',
          style: TextStyle(fontSize: 16, color: AppColors.textPrimary),
        ),
        content: TextField(
          controller: controller,
          maxLines: 6,
          style: const TextStyle(fontSize: 12, color: AppColors.textPrimary),
          decoration: InputDecoration(
            hintText: 'Paste exported JSON here',
            hintStyle: const TextStyle(color: AppColors.textMuted),
            filled: true,
            fillColor: AppColors.background,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: AppColors.border),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(null),
            child: const Text(
              'Cancel',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
            child: const Text(
              'Import',
              style: TextStyle(color: AppColors.accent),
            ),
          ),
        ],
      ),
    );
    controller.dispose();
    if (raw == null || raw.isEmpty) return;

    final ok = await NightModeBridge.importBackupJson(raw);
    if (ok) {
      await _load();
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ok ? 'Backup imported successfully.' : 'Invalid backup JSON.',
          ),
          backgroundColor: AppColors.surface,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final body = _loading
        ? const Center(
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: AppColors.accent,
            ),
          )
        : ListView(
            padding: EdgeInsets.fromLTRB(
              16,
              8,
              16,
              widget.isTab ? 112 : 36,
            ),
            children: [
              const _SectionHeader('APPEARANCE'),
              const SizedBox(height: 10),
              StaggeredEntrance(
                index: 0,
                child: _Card(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Theme Mode',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Choose uCal Obsidian, Lumy Twilight, AMOLED, or Bevel Daylight (Light Mode)',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          _ChoicePill(
                            label: 'uCal Obsidian',
                            selected: _schedule.themeMode == 'obsidianLime',
                            onTap: () => _update(
                              _schedule.copyWith(themeMode: 'obsidianLime'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          _ChoicePill(
                            label: 'Lumy Twilight',
                            selected: _schedule.themeMode == 'lumyTwilight',
                            onTap: () => _update(
                              _schedule.copyWith(themeMode: 'lumyTwilight'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          _ChoicePill(
                            label: 'AMOLED',
                            selected: _schedule.themeMode == 'amoledBlack',
                            onTap: () => _update(
                              _schedule.copyWith(themeMode: 'amoledBlack'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          _ChoicePill(
                            label: 'Bevel Daylight',
                            selected: _schedule.themeMode == 'bevelDaylight',
                            onTap: () => _update(
                              _schedule.copyWith(themeMode: 'bevelDaylight'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Accent Palette',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: AppAccentTheme.values.map((palette) {
                          final sel = _schedule.accentTheme == palette.name;
                          return TactilePress(
                            onTap: () => _update(
                              _schedule.copyWith(accentTheme: palette.name),
                            ),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 11,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: sel
                                    ? AppColors.accentDim
                                    : AppColors.background,
                                borderRadius: BorderRadius.circular(
                                  AppColors.radiusPill,
                                ),
                                border: Border.all(
                                  color: sel
                                      ? AppColors.accent
                                      : AppColors.border,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 11,
                                    height: 11,
                                    decoration: BoxDecoration(
                                      color: palette.swatch,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 7),
                                  Text(
                                    palette.label,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: sel
                                          ? AppColors.accent
                                          : AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Morning Launchpad (After Alarm)',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Auto-open an app when you tap Start My Day on your Morning Briefing',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          _ChoicePill(
                            label: 'None',
                            selected: _schedule.morningLaunchAction == 'none',
                            onTap: () => _update(
                              _schedule.copyWith(morningLaunchAction: 'none'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          _ChoicePill(
                            label: 'WhatsApp',
                            selected:
                                _schedule.morningLaunchAction == 'whatsapp',
                            onTap: () => _update(
                              _schedule.copyWith(
                                morningLaunchAction: 'whatsapp',
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          _ChoicePill(
                            label: 'Music',
                            selected: _schedule.morningLaunchAction == 'music',
                            onTap: () => _update(
                              _schedule.copyWith(morningLaunchAction: 'music'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 22),
              const _SectionHeader('HOSTEL / ROOMMATE-SAFE ALARM'),
              const SizedBox(height: 10),
              StaggeredEntrance(
                index: 1,
                child: _Card(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'Vibration-First Escalation (Optional)',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        subtitle: const Text(
                          'Starts with silent escalating vibration so you don\'t wake roommates; ramps in audio only if unsolved.',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        value: _schedule.roommateSafeAlarm,
                        onChanged: (v) => _update(
                          _schedule.copyWith(roommateSafeAlarm: v),
                        ),
                      ),
                      if (_schedule.roommateSafeAlarm) ...[
                        const SizedBox(height: 10),
                        const Text(
                          'Silent Vibration Grace Window',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [30, 45, 60].map((sec) {
                            final sel =
                                _schedule.roommateSafeGraceSeconds == sec;
                            return Expanded(
                              child: Padding(
                                padding: EdgeInsets.only(
                                  right: sec == 60 ? 0 : 8,
                                ),
                                child: TactilePress(
                                  onTap: () => _update(
                                    _schedule.copyWith(
                                      roommateSafeGraceSeconds: sec,
                                    ),
                                  ),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 180),
                                    height: 36,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: sel
                                          ? AppColors.accent
                                          : AppColors.background,
                                      borderRadius: BorderRadius.circular(
                                  AppColors.radiusPill,
                                ),
                                      border: Border.all(
                                        color: sel
                                            ? AppColors.accent
                                            : AppColors.border,
                                      ),
                                    ),
                                    child: Text(
                                      '${sec}s',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: sel
                                            ? AppColors.onAccent
                                            : AppColors.textSecondary,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 22),
              const _SectionHeader('EXAM BEDTIME'),
              const SizedBox(height: 10),
              StaggeredEntrance(
                index: 1,
                child: _Card(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'Use Different Bedtime for Exams',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        subtitle: const Text(
                          'When off, your Exams profile uses your normal bedtime.',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        value: _schedule.useExamBedtime,
                        onChanged: (v) async {
                          final isExams =
                              await NightModeBridge.isActiveProfileExams();
                          var next = _schedule.copyWith(useExamBedtime: v);
                          if (isExams && v) {
                            next = next.copyWith(
                              bedHour: next.examBedHour,
                              bedMinute: next.examBedMinute,
                              wakeHour: next.examWakeHour,
                              wakeMinute: next.examWakeMinute,
                            );
                          }
                          await _update(next);
                        },
                      ),
                      if (_schedule.useExamBedtime) ...[
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: TactilePress(
                                onTap: () async {
                                  final picked = await showSleekTimePicker(
                                    context: context,
                                    initialTime: TimeOfDay(
                                      hour: _schedule.examBedHour,
                                      minute: _schedule.examBedMinute,
                                    ),
                                    title: 'Exam Bedtime',
                                  );
                                  if (picked != null) {
                                    final isExams = await NightModeBridge
                                        .isActiveProfileExams();
                                    var next = _schedule.copyWith(
                                      examBedHour: picked.hour,
                                      examBedMinute: picked.minute,
                                    );
                                    if (isExams) {
                                      next = next.copyWith(
                                        bedHour: picked.hour,
                                        bedMinute: picked.minute,
                                      );
                                    }
                                    await _update(next);
                                  }
                                },
                                child: Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: AppColors.background,
                                    borderRadius: BorderRadius.circular(
                                  AppColors.radiusPill,
                                ),
                                    border: Border.all(color: AppColors.border),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'EXAM BEDTIME',
                                        style: TextStyle(
                                          fontSize: 10,
                                          color: AppColors.textMuted,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        NightSchedule.formatTime(
                                          _schedule.examBedHour,
                                          _schedule.examBedMinute,
                                        ),
                                        style: const TextStyle(
                                          fontSize: 20,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.accentBlue,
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
                                  final picked = await showSleekTimePicker(
                                    context: context,
                                    initialTime: TimeOfDay(
                                      hour: _schedule.examWakeHour,
                                      minute: _schedule.examWakeMinute,
                                    ),
                                    title: 'Exam Wake-Up',
                                  );
                                  if (picked != null) {
                                    final isExams = await NightModeBridge
                                        .isActiveProfileExams();
                                    var next = _schedule.copyWith(
                                      examWakeHour: picked.hour,
                                      examWakeMinute: picked.minute,
                                    );
                                    if (isExams) {
                                      next = next.copyWith(
                                        wakeHour: picked.hour,
                                        wakeMinute: picked.minute,
                                      );
                                    }
                                    await _update(next);
                                  }
                                },
                                child: Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: AppColors.background,
                                    borderRadius: BorderRadius.circular(
                                  AppColors.radiusPill,
                                ),
                                    border: Border.all(color: AppColors.border),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'EXAM WAKE-UP',
                                        style: TextStyle(
                                          fontSize: 10,
                                          color: AppColors.textMuted,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        NightSchedule.formatTime(
                                          _schedule.examWakeHour,
                                          _schedule.examWakeMinute,
                                        ),
                                        style: const TextStyle(
                                          fontSize: 20,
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
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 22),
              const _SectionHeader('MATH PUZZLE'),
              const SizedBox(height: 10),
              StaggeredEntrance(
                index: 1,
                child: _Card(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Difficulty',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          _ChoicePill(
                            label: 'Easy',
                            selected: _schedule.puzzleDifficulty ==
                                PuzzleDifficulty.easy,
                            onTap: () => _update(
                              _schedule.copyWith(
                                puzzleDifficulty: PuzzleDifficulty.easy,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          _ChoicePill(
                            label: 'Medium',
                            selected: _schedule.puzzleDifficulty ==
                                PuzzleDifficulty.medium,
                            onTap: () => _update(
                              _schedule.copyWith(
                                puzzleDifficulty: PuzzleDifficulty.medium,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          _ChoicePill(
                            label: 'Hard',
                            selected: _schedule.puzzleDifficulty ==
                                PuzzleDifficulty.hard,
                            onTap: () => _update(
                              _schedule.copyWith(
                                puzzleDifficulty: PuzzleDifficulty.hard,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 22),
              const _SectionHeader('ALARM AUDIO & RELIABILITY'),
              const SizedBox(height: 10),
              StaggeredEntrance(
                index: 1,
                child: _Card(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 4,
                        ),
                        title: const Text(
                          'Alarm Tone',
                          style: TextStyle(
                            fontSize: 15,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        subtitle: Text(
                          _schedule.alarmToneTitle,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        trailing: const Icon(
                          Icons.chevron_right,
                          size: 18,
                          color: AppColors.textSecondary,
                        ),
                        onTap: _pickTone,
                      ),
                      const Divider(height: 1, color: AppColors.border),
                      SwitchListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 2,
                        ),
                        title: const Text(
                          'Alarm Sound',
                          style: TextStyle(
                            fontSize: 15,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        value: _schedule.alarmSoundEnabled,
                        onChanged: (v) => _update(
                          _schedule.copyWith(alarmSoundEnabled: v),
                        ),
                      ),
                      const Divider(height: 1, color: AppColors.border),
                      SwitchListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 2,
                        ),
                        title: const Text(
                          'Gradual Volume Ramp',
                          style: TextStyle(
                            fontSize: 15,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        subtitle: const Text(
                          'Starts soft and increases over 45 seconds',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        value: _schedule.volumeRampEnabled,
                        onChanged: _schedule.alarmSoundEnabled
                            ? (v) => _update(
                                  _schedule.copyWith(volumeRampEnabled: v),
                                )
                            : null,
                      ),
                      const Divider(height: 1, color: AppColors.border),
                      SwitchListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 2,
                        ),
                        title: const Text(
                          'Volume Anti-Cheat',
                          style: TextStyle(
                            fontSize: 15,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        subtitle: const Text(
                          'Prevents muting alarm volume before solving puzzle',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        value: _schedule.alarmAntiCheat,
                        onChanged: (v) => _update(
                          _schedule.copyWith(alarmAntiCheat: v),
                        ),
                      ),
                      const Divider(height: 1, color: AppColors.border),
                      SwitchListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 2,
                        ),
                        title: const Text(
                          'Vibration',
                          style: TextStyle(
                            fontSize: 15,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        value: _schedule.alarmVibrationEnabled,
                        onChanged: (v) => _update(
                          _schedule.copyWith(alarmVibrationEnabled: v),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 22),
              const _SectionHeader('CLASS INTEGRATION & DND'),
              const SizedBox(height: 10),
              StaggeredEntrance(
                index: 2,
                child: _Card(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      SwitchListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 4,
                        ),
                        title: const Text(
                          'Auto-Link First Class',
                          style: TextStyle(
                            fontSize: 15,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        subtitle: Text(
                          'Wake up ${_schedule.wakeLeadMinutes} mins before first class if earlier',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        value: _schedule.autoLinkFirstClass,
                        onChanged: (v) => _update(
                          _schedule.copyWith(autoLinkFirstClass: v),
                        ),
                      ),
                      if (_schedule.autoLinkFirstClass)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(18, 0, 18, 14),
                          child: Row(
                            children: [30, 45, 60].map((mins) {
                              final selected = _schedule.wakeLeadMinutes == mins;
                              return Expanded(
                                child: Padding(
                                  padding: EdgeInsets.only(
                                    right: mins == 60 ? 0 : 8,
                                  ),
                                  child: TactilePress(
                                    onTap: () => _update(
                                      _schedule.copyWith(wakeLeadMinutes: mins),
                                    ),
                                    child: Container(
                                      height: 34,
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: selected
                                            ? AppColors.accentBlue
                                            : AppColors.background,
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(
                                          color: selected
                                              ? AppColors.accentBlue
                                              : AppColors.border,
                                        ),
                                      ),
                                      child: Text(
                                        '${mins}m before',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: selected
                                              ? AppColors.onAccent
                                              : AppColors.textSecondary,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      const Divider(height: 1, color: AppColors.border),
                      SwitchListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 4,
                        ),
                        title: const Text(
                          'Emergency Repeat Callers',
                          style: TextStyle(
                            fontSize: 15,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        subtitle: const Text(
                          'Allow a call if the same number calls twice within 3 minutes',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        value: _schedule.allowRepeatCallers,
                        onChanged: (v) => _update(
                          _schedule.copyWith(allowRepeatCallers: v),
                        ),
                      ),
                      const Divider(height: 1, color: AppColors.border),
                      SwitchListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 4,
                        ),
                        title: const Text(
                          'Priority Conversations',
                          style: TextStyle(
                            fontSize: 15,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        subtitle: const Text(
                          'Allow Android priority messaging conversations during DND',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        value: _schedule.allowPriorityConversations,
                        onChanged: (v) => _update(
                          _schedule.copyWith(allowPriorityConversations: v),
                        ),
                      ),
                      const Divider(height: 1, color: AppColors.border),
                      SwitchListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 4,
                        ),
                        title: const Text(
                          '5-Minute Wake-Up Check',
                          style: TextStyle(
                            fontSize: 15,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        subtitle: const Text(
                          'Prompts 5 mins after dismissing alarm; restarts if unconfirmed in 60s',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        value: _schedule.wakeUpCheckEnabled,
                        onChanged: (v) => _update(
                          _schedule.copyWith(wakeUpCheckEnabled: v),
                        ),
                      ),
                      const Divider(height: 1, color: AppColors.border),
                      SwitchListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 4,
                        ),
                        title: const Text(
                          'Wind-Down Media Automation',
                          style: TextStyle(
                            fontSize: 15,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        subtitle: const Text(
                          'Optional: pause playing media & mute media volume at bedtime, restore at wake-up',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        value: _schedule.windDownMediaPause,
                        onChanged: (v) => _update(
                          _schedule.copyWith(windDownMediaPause: v),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 22),
              const _SectionHeader('CLASS SCHEDULE'),
              const SizedBox(height: 10),
              StaggeredEntrance(
                index: 3,
                child: _Card(
                  padding: EdgeInsets.zero,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SwitchListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 4,
                        ),
                        title: const Text(
                          'Exam Week Pause',
                          style: TextStyle(
                            fontSize: 15,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        subtitle: const Text(
                          'Pause all class notifications and class auto-DND during exams',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        value: _schedule.examWeekPause,
                        onChanged: (v) => _update(
                          _schedule.copyWith(examWeekPause: v),
                        ),
                      ),
                      const Divider(height: 1, color: AppColors.border),
                      SwitchListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 4,
                        ),
                        title: const Text(
                          'Auto-DND during classes',
                          style: TextStyle(
                            fontSize: 15,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        subtitle: const Text(
                          'Automatically silence phone from class start to end time',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        value: _schedule.autoClassDnd,
                        onChanged: (v) => _update(
                          _schedule.copyWith(autoClassDnd: v),
                        ),
                      ),
                      const Divider(height: 1, color: AppColors.border),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Reminder lead time',
                              style: TextStyle(
                                fontSize: 14,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'How early to notify before each class starts',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [5, 10, 15, 20, 30].map((mins) {
                                final isLast = mins == 30;
                                return Expanded(
                                  child: Padding(
                                    padding: EdgeInsets.only(
                                      right: isLast ? 0 : 6,
                                    ),
                                    child: TactilePress(
                                      onTap: () => _update(
                                        _schedule.copyWith(
                                          classLeadMinutes: mins,
                                        ),
                                      ),
                                      child: AnimatedContainer(
                                        duration:
                                            const Duration(milliseconds: 180),
                                        height: 36,
                                        alignment: Alignment.center,
                                        decoration: BoxDecoration(
                                          color: _schedule.classLeadMinutes ==
                                                  mins
                                              ? AppColors.accent
                                              : AppColors.background,
                                          borderRadius:
                                              BorderRadius.circular(10),
                                          border: Border.all(
                                            color: _schedule.classLeadMinutes ==
                                                    mins
                                                ? AppColors.accent
                                                : AppColors.border,
                                          ),
                                        ),
                                        child: Text(
                                          '${mins}m',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: _schedule.classLeadMinutes ==
                                                    mins
                                                ? AppColors.onAccent
                                                : AppColors.textSecondary,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 22),
              const _SectionHeader('TEST & PREVIEW'),
              const SizedBox(height: 10),
              StaggeredEntrance(
                index: 4,
                child: _Card(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 4,
                        ),
                        title: const Text(
                          'Preview Wake-Up Puzzle',
                          style: TextStyle(
                            fontSize: 15,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        subtitle: Text(
                          'Try Math (${_schedule.puzzleDifficulty.name}) without ringing',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        trailing: const Icon(
                          Icons.extension_outlined,
                          size: 18,
                          color: AppColors.accentBlue,
                        ),
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (ctx) => AlarmPuzzleScreen(
                                puzzleType: _schedule.puzzleType,
                                difficulty: _schedule.puzzleDifficulty,
                                isPreview: true,
                                onSolved: () => Navigator.of(ctx).pop(),
                              ),
                            ),
                          );
                        },
                      ),
                      const Divider(height: 1, color: AppColors.border),
                      ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 4,
                        ),
                        title: const Text(
                          'Test Alarm Now',
                          style: TextStyle(
                            fontSize: 15,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        subtitle: const Text(
                          'Triggers full wake-up alarm and puzzle screen',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        trailing: const Icon(
                          Icons.alarm_on_outlined,
                          size: 18,
                          color: AppColors.accent,
                        ),
                        onTap: () async {
                          await NightModeBridge.triggerTestAlarm();
                        },
                      ),
                    ],
                  ),
                ),
              ),
              if (widget.isTab) ...[
                const SizedBox(height: 22),
                const _SectionHeader('SYSTEM & BACKUP'),
                const SizedBox(height: 10),
                StaggeredEntrance(
                  index: 3,
                  child: _Card(
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 4,
                          ),
                          title: const Text(
                            'Sleep History',
                            style: TextStyle(
                              fontSize: 15,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          trailing: const Icon(
                            Icons.chevron_right,
                            size: 18,
                            color: AppColors.textSecondary,
                          ),
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const HistoryScreen(),
                              ),
                            );
                          },
                        ),
                        const Divider(height: 1, color: AppColors.border),
                        ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 4,
                          ),
                          title: const Text(
                            'Permissions and Diagnostics',
                            style: TextStyle(
                              fontSize: 15,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          trailing: const Icon(
                            Icons.chevron_right,
                            size: 18,
                            color: AppColors.textSecondary,
                          ),
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const PermissionsScreen(),
                              ),
                            );
                          },
                        ),
                        const Divider(height: 1, color: AppColors.border),
                        ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 4,
                          ),
                          title: const Text(
                            'Export Schedule Backup',
                            style: TextStyle(
                              fontSize: 15,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          subtitle: const Text(
                            'Copies bedtime, contacts, and classes as JSON',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          trailing: const Icon(
                            Icons.copy,
                            size: 17,
                            color: AppColors.accentBlue,
                          ),
                          onTap: _exportBackup,
                        ),
                        const Divider(height: 1, color: AppColors.border),
                        ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 4,
                          ),
                          title: const Text(
                            'Export Calendar (.ics)',
                            style: TextStyle(
                              fontSize: 15,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          subtitle: const Text(
                            'Copies iCalendar (.ics) for Google Calendar & Outlook',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          trailing: const Icon(
                            Icons.calendar_month_outlined,
                            size: 18,
                            color: AppColors.accentBlue,
                          ),
                          onTap: _exportIcsCalendar,
                        ),
                        const Divider(height: 1, color: AppColors.border),
                        ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 4,
                          ),
                          title: const Text(
                            'Exams & Deadlines Hub',
                            style: TextStyle(
                              fontSize: 15,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          subtitle: const Text(
                            'Scan exam date sheets & manage deadlines',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          trailing: const Icon(
                            Icons.school_outlined,
                            size: 18,
                            color: AppColors.accent,
                          ),
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const ExamsHubScreen(),
                              ),
                            );
                          },
                        ),
                        const Divider(height: 1, color: AppColors.border),
                        ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 4,
                          ),
                          title: const Text(
                            'Check for Updates (GitHub)',
                            style: TextStyle(
                              fontSize: 15,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          subtitle: const Text(
                            'Checks latest Hypnos release only when tapped',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          trailing: _checkingUpdate
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: AppColors.accent,
                                  ),
                                )
                              : const Icon(
                                  Icons.system_update_outlined,
                                  size: 18,
                                  color: AppColors.accent,
                                ),
                          onTap: _checkingUpdate ? null : _checkForUpdates,
                        ),
                        const Divider(height: 1, color: AppColors.border),
                        ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 4,
                          ),
                          title: const Text(
                            'Replay Setup Wizard',
                            style: TextStyle(
                              fontSize: 15,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          trailing: const Icon(
                            Icons.auto_fix_high_outlined,
                            size: 18,
                            color: AppColors.textSecondary,
                          ),
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => OnboardingScreen(
                                  onFinished: () => Navigator.of(context).pop(),
                                ),
                              ),
                            );
                          },
                        ),
                        const Divider(height: 1, color: AppColors.border),
                        ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 4,
                          ),
                          title: const Text(
                            'Import Schedule Backup',
                            style: TextStyle(
                              fontSize: 15,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          trailing: const Icon(
                            Icons.download_outlined,
                            size: 18,
                            color: AppColors.accent,
                          ),
                          onTap: _importBackup,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 32),
              const Center(
                child: Column(
                  children: [
                    Text(
                      'Hypnos v1.0.2.0',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Made by Hammad and Jabbar',
                      style: TextStyle(
                        fontSize: 12,
                        letterSpacing: 0.4,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );

    if (widget.isTab) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(title: const Text('Settings')),
        body: body,
      );
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          Navigator.of(context).pop(_schedule);
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Alarm and DND Settings'),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back, size: 20),
            onPressed: () => Navigator.of(context).pop(_schedule),
          ),
        ),
        body: body,
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String text;
  const _SectionHeader(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 11,
        letterSpacing: 1.4,
        color: AppColors.textMuted,
      ),
    );
  }
}

class _Card extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;

  const _Card({
    required this.child,
    this.padding = const EdgeInsets.all(18),
  });

  @override
  Widget build(BuildContext context) {
    return FrostedGlass(
      borderRadius: AppColors.radiusCard,
      padding: padding,
      child: child,
    );
  }
}

class _ChoicePill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ChoicePill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: TactilePress(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          height: 40,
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
      ),
    );
  }
}
