import 'package:flutter/material.dart';
import '../models/night_schedule.dart';
import '../services/night_mode_bridge.dart';
import '../theme/app_theme.dart';
import '../widgets/animated_components.dart';
import '../widgets/time_picker_sheet.dart';

class OnboardingScreen extends StatefulWidget {
  final VoidCallback onFinished;

  const OnboardingScreen({super.key, required this.onFinished});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen>
    with WidgetsBindingObserver {
  final PageController _pageController = PageController();
  int _step = 0;

  NativeStatus? _status;
  NightSchedule _schedule = NightSchedule.defaults();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadState();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pageController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshStatus();
    }
  }

  Future<void> _loadState() async {
    final sched = await NightModeBridge.loadSchedule();
    final st = await NightModeBridge.getStatus();
    if (mounted) {
      setState(() {
        _schedule = sched;
        _status = st;
      });
    }
  }

  Future<void> _refreshStatus() async {
    final st = await NightModeBridge.getStatus();
    if (mounted) {
      setState(() => _status = st);
    }
  }

  Future<void> _finish() async {
    await NightModeBridge.saveAndSyncSchedule(_schedule.copyWith(enabled: true));
    await NightModeBridge.setOnboardingCompleted(true);
    widget.onFinished();
  }

  void _next() {
    if (_step < 3) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
    } else {
      _finish();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
              child: Row(
                children: [
                  const Text(
                    'HYPNOS',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.8,
                      color: AppColors.accent,
                    ),
                  ),
                  const Spacer(),
                  if (_step < 3)
                    TextButton(
                      onPressed: _finish,
                      child: const Text(
                        'Skip',
                        style: TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: List.generate(4, (i) {
                  final active = i <= _step;
                  return Expanded(
                    child: Container(
                      height: 3.5,
                      margin: EdgeInsets.only(right: i == 3 ? 0 : 6),
                      decoration: BoxDecoration(
                        color: active ? AppColors.accent : AppColors.border,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  );
                }),
              ),
            ),
            Expanded(
              child: PageView(
                controller: _pageController,
                onPageChanged: (i) => setState(() => _step = i),
                children: [
                  _buildWelcomePage(),
                  _buildPermissionsPage(),
                  _buildSchedulePage(),
                  _buildReadyPage(),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: Row(
                children: [
                  if (_step > 0) ...[
                    Expanded(
                      flex: 1,
                      child: TactilePress(
                        onTap: () => _pageController.previousPage(
                          duration: const Duration(milliseconds: 240),
                          curve: Curves.easeOutCubic,
                        ),
                        child: Container(
                          height: 48,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: const Text(
                            'Back',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    flex: 2,
                    child: TactilePress(
                      onTap: _next,
                      child: Container(
                        height: 48,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: AppColors.accent,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          _step == 3 ? 'Enter Hypnos' : 'Continue',
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.onAccent,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWelcomePage() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 32, 24, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: AppColors.accentDim,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.accent.withValues(alpha: 0.4)),
            ),
            child: const Icon(
              Icons.bedtime_rounded,
              color: AppColors.accent,
              size: 28,
            ),
          ),
          const SizedBox(height: 22),
          const Text(
            'Protect your sleep.\nNever miss a lecture.',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w700,
              height: 1.2,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Hypnos runs 100% offline on Android — automating Bedtime DND, anti-snooze math alarms, university timetable OCR, and exam date sheets.',
            style: TextStyle(
              fontSize: 14,
              height: 1.5,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 28),
          _featureRow(
            Icons.notifications_paused_outlined,
            'Automated Bedtime DND',
            'Silences distractions while allowing emergency callers.',
          ),
          const SizedBox(height: 14),
          _featureRow(
            Icons.calculate_outlined,
            'No-Snooze Wake-Up + Morning Brief',
            'Solve math puzzles to silence, then view your day at a glance.',
          ),
          const SizedBox(height: 14),
          _featureRow(
            Icons.document_scanner_outlined,
            'Offline Timetable & Exam OCR',
            'Scan class schedules or exam date sheets in seconds.',
          ),
        ],
      ),
    );
  }

  Widget _buildPermissionsPage() {
    final hasDnd = _status?.hasDndPermission ?? false;
    final hasAlarm = _status?.canExactAlarm ?? true;
    final hasBattery = _status?.ignoringBatteryOptimizations ?? false;

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Enable Reliable Alarms',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Grant these Android permissions so Hypnos can toggle Do Not Disturb and fire wake-up alarms accurately on time.',
            style: TextStyle(
              fontSize: 13.5,
              height: 1.45,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 22),
          _permTile(
            title: 'Do Not Disturb Access',
            subtitle: 'Required to enable/disable Bedtime & Class DND',
            granted: hasDnd,
            onTap: () async {
              await NightModeBridge.requestDndPermission();
              await _refreshStatus();
            },
          ),
          const SizedBox(height: 10),
          _permTile(
            title: 'Exact Alarms',
            subtitle: 'Ensures wake-up alarms and class alerts fire on the minute',
            granted: hasAlarm,
            onTap: () async {
              await NightModeBridge.requestExactAlarmPermission();
              await _refreshStatus();
            },
          ),
          const SizedBox(height: 10),
          _permTile(
            title: 'Ignore Battery Optimization',
            subtitle: 'Prevents Android from killing alarms overnight',
            granted: hasBattery,
            onTap: () async {
              await NightModeBridge.requestIgnoreBatteryOptimizations();
              await _refreshStatus();
            },
          ),
        ],
      ),
    );
  }

  Widget _buildSchedulePage() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
      children: [
        const Text(
          'Your Sleep Window',
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Set your default bedtime, wake-up alarm, and puzzle difficulty. You can adjust weekend schedules anytime.',
          style: TextStyle(
            fontSize: 13.5,
            height: 1.45,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 22),
        Row(
          children: [
            Expanded(
              child: TactilePress(
                onTap: () async {
                  final picked = await showSleekTimePicker(
                    context: context,
                    initialTime: TimeOfDay(
                      hour: _schedule.bedHour,
                      minute: _schedule.bedMinute,
                    ),
                    title: 'Bedtime',
                  );
                  if (picked != null) {
                    setState(() {
                      _schedule = _schedule.copyWith(
                        bedHour: picked.hour,
                        bedMinute: picked.minute,
                      );
                    });
                  }
                },
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'BEDTIME',
                        style: TextStyle(
                          fontSize: 10,
                          letterSpacing: 1.2,
                          color: AppColors.textMuted,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        NightSchedule.formatTime(
                          _schedule.bedHour,
                          _schedule.bedMinute,
                        ),
                        style: const TextStyle(
                          fontSize: 26,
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
                onTap: () async {
                  final picked = await showSleekTimePicker(
                    context: context,
                    initialTime: TimeOfDay(
                      hour: _schedule.wakeHour,
                      minute: _schedule.wakeMinute,
                    ),
                    title: 'Wake-Up',
                  );
                  if (picked != null) {
                    setState(() {
                      _schedule = _schedule.copyWith(
                        wakeHour: picked.hour,
                        wakeMinute: picked.minute,
                      );
                    });
                  }
                },
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'WAKE-UP',
                        style: TextStyle(
                          fontSize: 10,
                          letterSpacing: 1.2,
                          color: AppColors.textMuted,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        NightSchedule.formatTime(
                          _schedule.wakeHour,
                          _schedule.wakeMinute,
                        ),
                        style: const TextStyle(
                          fontSize: 26,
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
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Wake-Up Puzzle Difficulty',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: PuzzleDifficulty.values.map((diff) {
                  final sel = _schedule.puzzleDifficulty == diff;
                  final label = diff.name[0].toUpperCase() +
                      diff.name.substring(1);
                  return Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(
                        right: diff == PuzzleDifficulty.hard ? 0 : 8,
                      ),
                      child: TactilePress(
                        onTap: () => setState(() {
                          _schedule =
                              _schedule.copyWith(puzzleDifficulty: diff);
                        }),
                        child: Container(
                          height: 38,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: sel ? AppColors.accent : AppColors.background,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: sel ? AppColors.accent : AppColors.border,
                            ),
                          ),
                          child: Text(
                            label,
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
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border),
          ),
          child: SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text(
              'Auto-Link Wake-Up to First Class',
              style: TextStyle(fontSize: 14, color: AppColors.textPrimary),
            ),
            subtitle: const Text(
              'Automatically wakes you 60 mins before your first lecture',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
            value: _schedule.autoLinkFirstClass,
            onChanged: (v) => setState(
              () => _schedule = _schedule.copyWith(autoLinkFirstClass: v),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildReadyPage() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 32, 24, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: AppColors.accentBlueDim,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: AppColors.accentBlue.withValues(alpha: 0.45),
              ),
            ),
            child: const Icon(
              Icons.check_rounded,
              color: AppColors.accentBlue,
              size: 30,
            ),
          ),
          const SizedBox(height: 22),
          const Text(
            'You\'re all set.',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'Head to the Classes tab to scan your timetable, receive a classmate\'s QR code, or upload your Exam Date Sheet.',
            style: TextStyle(
              fontSize: 14,
              height: 1.5,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'PRO TIP: HOME SCREEN WIDGETS',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                    color: AppColors.accent,
                  ),
                ),
                SizedBox(height: 8),
                Text(
                  'Long-press your Android home screen to add Hypnos widgets in 3 sizes:\n'
                  '• 4×1 Smart Schedule\n'
                  '• 2×2 Compact Next Class / Exam\n'
                  '• 4×2 Today Timeline',
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.55,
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

  Widget _featureRow(IconData icon, String title, String desc) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.border),
          ),
          child: Icon(icon, size: 18, color: AppColors.accentBlue),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                desc,
                style: const TextStyle(
                  fontSize: 12.5,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _permTile({
    required String title,
    required String subtitle,
    required bool granted,
    required VoidCallback onTap,
  }) {
    return TactilePress(
      onTap: granted ? null : onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: granted
                ? AppColors.accent.withValues(alpha: 0.45)
                : AppColors.border,
          ),
        ),
        child: Row(
          children: [
            Icon(
              granted ? Icons.check_circle : Icons.radio_button_unchecked,
              size: 20,
              color: granted ? AppColors.accent : AppColors.textMuted,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              granted ? 'Granted' : 'Grant',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: granted ? AppColors.accent : AppColors.accentBlue,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
