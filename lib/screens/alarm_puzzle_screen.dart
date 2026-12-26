import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/class_reminder.dart';
import '../models/exam_item.dart';
import '../models/night_schedule.dart';
import '../services/night_mode_bridge.dart';
import '../theme/app_theme.dart';
import '../widgets/animated_components.dart';

class _MorningBriefing {
  final String? headlineTitle;
  final String? headlineMeta;
  final bool isExamHeadline;
  final int totalClassesToday;
  final int deadlinesDueToday;
  final int nightPickups;
  final int nightPickupMinutes;
  final String preferredLaunchAction;

  const _MorningBriefing({
    this.headlineTitle,
    this.headlineMeta,
    this.isExamHeadline = false,
    this.totalClassesToday = 0,
    this.deadlinesDueToday = 0,
    this.nightPickups = 0,
    this.nightPickupMinutes = 0,
    this.preferredLaunchAction = 'none',
  });
}

class _MathQuestion {
  final String prompt;
  final int answer;

  const _MathQuestion(this.prompt, this.answer);
}

class AlarmPuzzleScreen extends StatefulWidget {
  final PuzzleType puzzleType;
  final PuzzleDifficulty difficulty;
  final VoidCallback onSolved;
  final bool isPreview;

  const AlarmPuzzleScreen({
    super.key,
    this.puzzleType = PuzzleType.math,
    this.difficulty = PuzzleDifficulty.medium,
    required this.onSolved,
    this.isPreview = false,
  });

  @override
  State<AlarmPuzzleScreen> createState() => _AlarmPuzzleScreenState();
}

class _AlarmPuzzleScreenState extends State<AlarmPuzzleScreen>
    with SingleTickerProviderStateMixin {
  final _random = Random();
  late Timer _clockTimer;
  DateTime _now = DateTime.now();

  late AnimationController _shakeController;
  late List<_MathQuestion> _mathQuestions;
  int _mathIndex = 0;

  String _input = '';
  String? _errorText;
  bool _solvedState = false;
  _MorningBriefing? _briefing;
  late String _wakeRoast;
  late String _solvedRoast;

  static const _wakeRoasts = [
    'Time to prove you have functioning brain cells.',
    'Scrolling at 2 AM felt great, did it not?',
    'No snooze. Just basic competence.',
    'Your bed is a trap. Solve this and move.',
  ];

  static const _solvedRoasts = [
    'Congratulations, you survived basic thinking.',
    'Bare minimum achieved. Have a decent day.',
    'Alarm silenced. Try not to fall back asleep.',
  ];

  @override
  void initState() {
    super.initState();
    _wakeRoast = _wakeRoasts[_random.nextInt(_wakeRoasts.length)];
    _solvedRoast = _solvedRoasts[_random.nextInt(_solvedRoasts.length)];
    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 360),
    );
    _clockTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
    _mathQuestions = List.generate(3, (_) => _generateMath());
  }

  @override
  void dispose() {
    _clockTimer.cancel();
    _shakeController.dispose();
    super.dispose();
  }

  void _triggerWrongFeedback(String message) {
    HapticFeedback.heavyImpact();
    _shakeController.forward(from: 0);
    setState(() {
      _errorText = message;
      _input = '';
    });
  }

  _MathQuestion _generateMath() {
    switch (widget.difficulty) {
      case PuzzleDifficulty.easy:
        final a = 6 + _random.nextInt(15);
        final b = 4 + _random.nextInt(12);
        return _MathQuestion('$a + $b', a + b);
      case PuzzleDifficulty.medium:
        final type = _random.nextInt(3);
        if (type == 0) {
          final a = 12 + _random.nextInt(38);
          final b = 11 + _random.nextInt(35);
          return _MathQuestion('$a + $b', a + b);
        } else if (type == 1) {
          final a = 30 + _random.nextInt(50);
          final b = 10 + _random.nextInt(25);
          return _MathQuestion('$a - $b', a - b);
        } else {
          final a = 4 + _random.nextInt(9);
          final b = 3 + _random.nextInt(9);
          return _MathQuestion('$a × $b', a * b);
        }
      case PuzzleDifficulty.hard:
        final a = 6 + _random.nextInt(12);
        final b = 4 + _random.nextInt(10);
        final c = 7 + _random.nextInt(25);
        return _MathQuestion('$a × $b + $c', a * b + c);
    }
  }

  void _onDigit(String digit) {
    if (_solvedState || _input.length >= 6) return;
    HapticFeedback.lightImpact();
    if (!widget.isPreview) {
      NightModeBridge.notifyPuzzleInteraction();
    }
    setState(() {
      _input += digit;
      _errorText = null;
    });
  }

  void _onBackspace() {
    if (_solvedState || _input.isEmpty) return;
    HapticFeedback.selectionClick();
    setState(() {
      _input = _input.substring(0, _input.length - 1);
      _errorText = null;
    });
  }

  Future<void> _onSubmit() async {
    if (_solvedState) return;
    final parsed = int.tryParse(_input);
    if (parsed == null) {
      _triggerWrongFeedback('Enter your answer');
      return;
    }

    if (parsed == _mathQuestions[_mathIndex].answer) {
      HapticFeedback.selectionClick();
      if (_mathIndex + 1 < _mathQuestions.length) {
        setState(() {
          _mathIndex++;
          _input = '';
          _errorText = null;
        });
      } else {
        await _completePuzzle();
      }
    } else {
      _triggerWrongFeedback('Wrong answer. Try again.');
    }
  }

  Future<void> _completePuzzle() async {
    if (!widget.isPreview) {
      await NightModeBridge.stopAlarm();
    }
    if (!mounted) return;
    HapticFeedback.mediumImpact();

    final briefing = await _loadMorningBriefing();
    if (!mounted) return;
    setState(() {
      _solvedState = true;
      _briefing = briefing;
    });
  }

  Future<_MorningBriefing> _loadMorningBriefing() async {
    try {
      final now = DateTime.now();
      final todayKey = ClassReminder.dateKey(now);
      final nowMin = now.hour * 60 + now.minute;

      final classes = await NightModeBridge.loadClasses();
      final exams = await NightModeBridge.loadExams();
      final deadlines = await NightModeBridge.loadDeadlines();
      final sched = await NightModeBridge.loadSchedule();
      final status = await NightModeBridge.getStatus();

      final todayExams = exams
          .where((e) => e.date == todayKey && !e.isFinishedAt(now))
          .toList();

      final todayClasses = classes
          .where((c) =>
              c.enabled &&
              !c.isCancelledOn(todayKey) &&
              c.occursOnDate(now))
          .toList()
        ..sort((a, b) => a
            .effectiveStartMinutes(todayKey)
            .compareTo(b.effectiveStartMinutes(todayKey)));

      final upcomingClasses = todayClasses
          .where((c) => c.effectiveEndMinutes(todayKey) > nowMin)
          .toList();

      String? headlineTitle;
      String? headlineMeta;
      bool isExam = false;

      if (todayExams.isNotEmpty) {
        final ex = todayExams.first;
        isExam = true;
        headlineTitle = ex.title;
        final venue = ex.venueLabel;
        headlineMeta =
            'Exam at ${ex.formattedTime()}  •  $venue  •  ${ex.countdownLabel(now)}';
      } else if (upcomingClasses.isNotEmpty) {
        final c = upcomingClasses.first;
        headlineTitle = c.title;
        final start = NightSchedule.formatTime(
          c.effectiveHour(todayKey),
          c.effectiveMinute(todayKey),
        );
        final room = c.effectiveRoom(todayKey);
        headlineMeta = room.isNotEmpty ? '$start  •  Room $room' : start;
      }

      final dueToday = deadlines
          .where((d) => !d.completed && d.isDueOnDate(todayKey))
          .length;

      return _MorningBriefing(
        headlineTitle: headlineTitle,
        headlineMeta: headlineMeta,
        isExamHeadline: isExam,
        totalClassesToday: todayClasses.length,
        deadlinesDueToday: dueToday,
        nightPickups: status.tonightPickups,
        nightPickupMinutes: status.tonightPickupMinutes,
        preferredLaunchAction: sched.morningLaunchAction,
      );
    } catch (_) {
      return const _MorningBriefing();
    }
  }

  Widget _buildSegmentedProgress() {
    final filled = _solvedState ? _mathQuestions.length : _mathIndex;
    return Row(
      children: List.generate(_mathQuestions.length, (i) {
        final active = i < filled;
        final current = i == filled && !_solvedState;
        return Expanded(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            height: 4,
            margin: EdgeInsets.only(
              right: i == _mathQuestions.length - 1 ? 0 : 6,
            ),
            decoration: BoxDecoration(
              color: active
                  ? AppColors.accent
                  : (current ? AppColors.accentBlue : AppColors.border),
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        );
      }),
    );
  }

  Widget _shakeWrap(Widget child) {
    return AnimatedBuilder(
      animation: _shakeController,
      builder: (context, c) {
        final offset =
            sin(_shakeController.value * pi * 4) *
            10 *
            (1 - _shakeController.value);
        return Transform.translate(offset: Offset(offset, 0), child: c);
      },
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final timeStr = NightSchedule.formatTime(_now.hour, _now.minute);
    final subtitle = 'MATH  •  QUESTION ${_mathIndex + 1} OF ${_mathQuestions.length}';

    return PopScope(
      canPop: widget.isPreview,
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: AmbientGlassBackground(
          child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (widget.isPreview) ...[
                  Row(
                    children: [
                      const Text(
                        'PUZZLE PREVIEW',
                        style: TextStyle(
                          fontSize: 11,
                          letterSpacing: 1.4,
                          fontWeight: FontWeight.w600,
                          color: AppColors.accentBlue,
                        ),
                      ),
                      const Spacer(),
                      TextButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text(
                          'Close',
                          style: TextStyle(color: AppColors.textSecondary),
                        ),
                      ),
                    ],
                  ),
                ],
                _buildSegmentedProgress(),
                const SizedBox(height: 18),
                Text(
                  timeStr,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 52,
                    fontWeight: FontWeight.w200,
                    letterSpacing: -1.5,
                    color: AppColors.textPrimary,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _solvedState ? 'ALARM DISMISSED' : subtitle,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11,
                    letterSpacing: 1.6,
                    fontWeight: FontWeight.w600,
                    color:
                        _solvedState ? AppColors.accent : AppColors.textMuted,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _solvedState ? _solvedRoast : _wakeRoast,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppColors.textSecondary,
                  ),
                ),
                const Spacer(),
                if (_solvedState)
                  _buildMorningBriefingCard()
                else
                  _buildMathCard(),
                const Spacer(),
                if (_solvedState)
                  ShimmerGlowButton(
                    onTap: () async {
                      final action =
                          _briefing?.preferredLaunchAction ?? 'none';
                      widget.onSolved();
                      if (action != 'none') {
                        await NightModeBridge.launchMorningApp(action);
                      }
                    },
                    child: Text(
                      (_briefing?.preferredLaunchAction ?? 'none') == 'whatsapp'
                          ? 'Start My Day & Open WhatsApp'
                          : (_briefing?.preferredLaunchAction ?? 'none') ==
                                  'music'
                              ? 'Start My Day & Open Music'
                              : 'Start My Day',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.onAccent,
                      ),
                    ),
                  )
                else
                  _buildKeypad(),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
        ),
      ),
    );
  }

  Widget _buildMorningBriefingCard() {
    final b = _briefing ?? const _MorningBriefing();
    final sleepSummary = b.nightPickups == 0
        ? 'Clean Night — 0 phone pickups'
        : '${b.nightPickups} pickup${b.nightPickups == 1 ? '' : 's'} (${b.nightPickupMinutes}m awake)';

    return Tilt3DCard(
      glowColor: AppColors.accent,
      borderRadius: const BorderRadius.all(Radius.circular(AppColors.radiusCard)),
      child: FrostedGlass(
        borderRadius: AppColors.radiusCard,
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: const BoxDecoration(
                    color: AppColors.accent,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.wb_sunny_outlined,
                    size: 18,
                    color: AppColors.onAccent,
                  ),
                ),
                const SizedBox(width: 10),
                const Text(
                  'MORNING BRIEFING',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.4,
                    color: AppColors.accent,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              b.isExamHeadline
                  ? 'EXAM TODAY'
                  : (b.headlineTitle != null
                      ? 'FIRST UP TODAY'
                      : 'TODAY\'S SCHEDULE'),
              style: const TextStyle(
                fontSize: 10,
                letterSpacing: 1.2,
                color: AppColors.textMuted,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              b.headlineTitle ?? 'No classes scheduled today',
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            if (b.headlineMeta != null) ...[
              const SizedBox(height: 3),
              Text(
                b.headlineMeta!,
                style: TextStyle(
                  fontSize: 13,
                  color: b.isExamHeadline
                      ? AppColors.accent
                      : AppColors.accentBlue,
                ),
              ),
            ],
            const SizedBox(height: 14),
            const Divider(height: 1, color: AppColors.border),
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(
                  Icons.nights_stay_outlined,
                  size: 16,
                  color: AppColors.accentBlue,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    sleepSummary,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
            if (b.totalClassesToday > 0) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(
                    Icons.schedule_outlined,
                    size: 16,
                    color: AppColors.textSecondary,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${b.totalClassesToday} class${b.totalClassesToday == 1 ? '' : 'es'} scheduled today',
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ],
            if (b.deadlinesDueToday > 0) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(
                    Icons.assignment_late_outlined,
                    size: 16,
                    color: AppColors.danger,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${b.deadlinesDueToday} deadline${b.deadlinesDueToday == 1 ? '' : 's'} due today',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.danger,
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 14),
            const Divider(height: 1, color: AppColors.border),
            const SizedBox(height: 12),
            const Text(
              'MORNING LAUNCHPAD',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.2,
                color: AppColors.textMuted,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _launchpadChip(
                    icon: Icons.chat_bubble_outline,
                    label: 'WhatsApp',
                    onTap: () async {
                      widget.onSolved();
                      await NightModeBridge.launchMorningApp('whatsapp');
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _launchpadChip(
                    icon: Icons.music_note_outlined,
                    label: 'Music',
                    onTap: () async {
                      widget.onSolved();
                      await NightModeBridge.launchMorningApp('music');
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _launchpadChip(
                    icon: Icons.calendar_today_outlined,
                    label: 'Hypnos',
                    onTap: widget.onSolved,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _launchpadChip({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return TactilePress(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          color: AppColors.glassFill,
          borderRadius: BorderRadius.circular(AppColors.radiusPill),
          border: Border.all(color: AppColors.glassBorderSoft),
        ),
        child: Column(
          children: [
            Icon(icon, size: 16, color: AppColors.accentBlue),
            const SizedBox(height: 4),
            Text(
              label,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMathCard() {
    final q = _mathQuestions[_mathIndex];
    return _shakeWrap(
      FrostedGlass(
        borderRadius: AppColors.radiusCard,
        padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 20),
        borderColor: _errorText != null
            ? AppColors.danger
            : AppColors.glassBorderSoft,
        child: Column(
          children: [
            Text(
              '${q.prompt} =',
              style: const TextStyle(
                fontSize: 34,
                fontWeight: FontWeight.w400,
                color: AppColors.textPrimary,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 18),
            Container(
              height: 56,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.surfaceElevated.withValues(alpha: 0.72),
                borderRadius: BorderRadius.circular(AppColors.radiusPill),
                border: Border.all(
                  color: _errorText != null
                      ? AppColors.danger
                      : AppColors.accent.withValues(alpha: 0.45),
                ),
              ),
              child: Text(
                _input.isEmpty ? '—' : _input,
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w600,
                  color: _input.isEmpty
                      ? AppColors.textMuted
                      : AppColors.accent,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            if (_errorText != null) ...[
              const SizedBox(height: 10),
              Text(
                _errorText!,
                style: const TextStyle(fontSize: 12, color: AppColors.danger),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildKeypad() {
    const rows = [
      ['1', '2', '3'],
      ['4', '5', '6'],
      ['7', '8', '9'],
      ['DEL', '0', 'OK'],
    ];

    return Column(
      children: rows.map((row) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(
            children: row.map((key) {
              final isOk = key == 'OK';
              final isDel = key == 'DEL';
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  child: TactilePress(
                    onTap: () {
                      if (isOk) {
                        _onSubmit();
                      } else if (isDel) {
                        _onBackspace();
                      } else {
                        _onDigit(key);
                      }
                    },
                    child: Container(
                      height: 56,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        gradient: isOk
                            ? LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  AppColors.accent,
                                  AppColors.accent.withValues(alpha: 0.88),
                                ],
                              )
                            : null,
                        color: isOk
                            ? null
                            : AppColors.glassFillLight.withValues(alpha: 0.82),
                        borderRadius:
                            BorderRadius.circular(AppColors.radiusPill),
                        border: Border.all(
                          color: isOk
                              ? AppColors.accent
                              : AppColors.glassBorderSoft,
                        ),
                        boxShadow: isOk
                            ? [
                                BoxShadow(
                                  color:
                                      AppColors.accent.withValues(alpha: 0.35),
                                  blurRadius: 16,
                                  offset: const Offset(0, 4),
                                ),
                              ]
                            : null,
                      ),
                      child: isDel
                          ? const Icon(
                              Icons.backspace_outlined,
                              size: 20,
                              color: AppColors.textSecondary,
                            )
                          : Text(
                              key,
                              style: TextStyle(
                                fontSize: isOk ? 15 : 22,
                                fontWeight:
                                    isOk ? FontWeight.w700 : FontWeight.w500,
                                color: isOk
                                    ? AppColors.onAccent
                                    : AppColors.textPrimary,
                              ),
                            ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        );
      }).toList(),
    );
  }
}
