import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/night_schedule.dart';
import '../services/night_mode_bridge.dart';
import '../theme/app_theme.dart';
import '../widgets/animated_components.dart';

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
    setState(() => _solvedState = true);
    await Future.delayed(const Duration(milliseconds: 900));
    if (mounted) {
      widget.onSolved();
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
        body: SafeArea(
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
                  Center(
                    child: Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        color: AppColors.accent,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.accent.withValues(alpha: 0.3),
                            blurRadius: 24,
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.check,
                        size: 38,
                        color: AppColors.onAccent,
                      ),
                    ),
                  )
                else
                  _buildMathCard(),
                const Spacer(),
                if (!_solvedState) _buildKeypad(),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMathCard() {
    final q = _mathQuestions[_mathIndex];
    return _shakeWrap(
      Container(
        padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 20),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: _errorText != null ? AppColors.danger : AppColors.border,
          ),
        ),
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
              height: 52,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: _errorText != null
                      ? AppColors.danger
                      : AppColors.accent.withValues(alpha: 0.4),
                ),
              ),
              child: Text(
                _input.isEmpty ? '—' : _input,
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w500,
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
                      height: 54,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: isOk ? AppColors.accent : AppColors.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isOk ? AppColors.accent : AppColors.border,
                        ),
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
                                    isOk ? FontWeight.w700 : FontWeight.w400,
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
