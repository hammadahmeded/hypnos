import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'animated_components.dart';

/// Bevel-inspired 3-ring daily readiness strip (`21ar/open-ui` Bevel ref 2774863327).
/// Displays Sleep Goal %, Guardian Shield status, and Today's Schedule Load
/// with spring-overshoot animated arcs and ambient radial aura glow.
class BevelReadinessRow extends StatelessWidget {
  final double sleepProgress; // 0..1 (e.g. planned hours / 8h)
  final String sleepValue; // e.g. "8h 0m"
  final double guardianProgress; // 0..1 (active days / 7 or 1.0 if DND live)
  final String guardianValue; // e.g. "5/7 d" or "LIVE"
  final double loadProgress; // 0..1 (today's classes/exams load)
  final String loadValue; // e.g. "4 cls" or "Free"
  final String loadLabel; // e.g. "TODAY" or "EXAMS"
  final VoidCallback? onSleepTap;
  final VoidCallback? onLoadTap;

  const BevelReadinessRow({
    super.key,
    required this.sleepProgress,
    required this.sleepValue,
    required this.guardianProgress,
    required this.guardianValue,
    required this.loadProgress,
    required this.loadValue,
    this.loadLabel = 'TODAY',
    this.onSleepTap,
    this.onLoadTap,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _BevelMetricTile(
            label: 'SLEEP GOAL',
            value: sleepValue,
            progress: sleepProgress.clamp(0.0, 1.0),
            ringColor: AppColors.accent,
            onTap: onSleepTap,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _BevelMetricTile(
            label: 'GUARDIAN',
            value: guardianValue,
            progress: guardianProgress.clamp(0.0, 1.0),
            ringColor: AppColors.accentBlue,
            onTap: onSleepTap,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _BevelMetricTile(
            label: loadLabel,
            value: loadValue,
            progress: loadProgress.clamp(0.0, 1.0),
            ringColor: const Color(0xFF2EE59D),
            onTap: onLoadTap,
          ),
        ),
      ],
    );
  }
}

class _BevelMetricTile extends StatelessWidget {
  final String label;
  final String value;
  final double progress;
  final Color ringColor;
  final VoidCallback? onTap;

  const _BevelMetricTile({
    required this.label,
    required this.value,
    required this.progress,
    required this.ringColor,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return TactilePress(
      onTap: onTap,
      child: FrostedGlass(
        borderRadius: 22,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        borderColor: ringColor.withValues(alpha: 0.28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 54,
              height: 54,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  // Bevel ambient radial aura behind the ring
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          ringColor.withValues(alpha: 0.24),
                          ringColor.withValues(alpha: 0.0),
                        ],
                      ),
                    ),
                  ),
                  TweenAnimationBuilder<double>(
                    tween: Tween<double>(begin: 0, end: progress),
                    duration: const Duration(milliseconds: 900),
                    curve: Curves.easeOutBack,
                    builder: (_, val, _) {
                      return CustomPaint(
                        size: const Size(54, 54),
                        painter: _BevelRingPainter(
                          progress: val.clamp(0.0, 1.05),
                          color: ringColor,
                        ),
                      );
                    },
                  ),
                  Text(
                    '${(progress * 100).round()}%',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: ringColor,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.0,
                color: AppColors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BevelRingPainter extends CustomPainter {
  final double progress;
  final Color color;

  _BevelRingPainter({required this.progress, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width / 2) - 4.5;

    final trackPaint = Paint()
      ..color = AppColors.glassBorderSoft
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.5
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, trackPaint);

    final sweep = (progress.clamp(0.0, 1.0)) * math.pi * 2;
    if (sweep <= 0.01) return;

    final arcPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.5
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      sweep,
      false,
      arcPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _BevelRingPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}

/// Lumy-inspired Celestial Circadian Horizon Card (`21ar/open-ui` Lumy ref 2405959917).
/// Shows the user's current position along the 24-hour celestial arc relative
/// to Bedtime and Wake-Up, with a glowing sun/moon orb and atmospheric gradient.
class LumySkyRhythmBanner extends StatelessWidget {
  final int bedHour;
  final int bedMinute;
  final int wakeHour;
  final int wakeMinute;
  final bool dndActive;
  final VoidCallback? onTap;

  const LumySkyRhythmBanner({
    super.key,
    required this.bedHour,
    required this.bedMinute,
    required this.wakeHour,
    required this.wakeMinute,
    required this.dndActive,
    this.onTap,
  });

  String _phaseTitle(int nowMinutes) {
    if (dndActive) return 'Deep Sleep Window';
    if (nowMinutes >= 300 && nowMinutes < 540) return 'Morning Dawn';
    if (nowMinutes >= 540 && nowMinutes < 960) return 'Daylight Focus';
    if (nowMinutes >= 960 && nowMinutes < 1140) return 'Golden Hour';
    if (nowMinutes >= 1140 && nowMinutes < 1320) return 'Twilight Wind-Down';
    return 'Nocturnal Quiet';
  }

  String _countdownSubtitle(int nowMinutes) {
    final bedMins = bedHour * 60 + bedMinute;
    final wakeMins = wakeHour * 60 + wakeMinute;
    if (dndActive) {
      var diff = wakeMins - nowMinutes;
      if (diff <= 0) diff += 1440;
      final h = diff ~/ 60;
      final m = diff % 60;
      return h > 0 ? 'Wake-up in ${h}h ${m}m' : 'Wake-up in ${m}m';
    }
    var diff = bedMins - nowMinutes;
    if (diff <= 0) diff += 1440;
    final h = diff ~/ 60;
    final m = diff % 60;
    return h > 0 ? 'Bedtime in ${h}h ${m}m' : 'Bedtime in ${m}m';
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final nowMins = now.hour * 60 + now.minute;
    final dayFrac = (nowMins / 1440.0).clamp(0.0, 1.0);
    final isNight = now.hour < 6 || now.hour >= 19 || dndActive;

    return TactilePress(
      onTap: onTap,
      child: FrostedGlass(
        borderRadius: AppColors.radiusCard,
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        borderColor: isNight
            ? AppColors.accentBlue.withValues(alpha: 0.42)
            : AppColors.accent.withValues(alpha: 0.35),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: (isNight ? AppColors.accentBlue : AppColors.accent)
                        .withValues(alpha: 0.16),
                  ),
                  child: Icon(
                    isNight
                        ? Icons.nights_stay_rounded
                        : Icons.wb_twilight_rounded,
                    size: 16,
                    color: isNight ? AppColors.accentBlue : AppColors.accent,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _phaseTitle(nowMins),
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      Text(
                        _countdownSubtitle(nowMins),
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.textSecondary,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceElevated.withValues(alpha: 0.72),
                    borderRadius: BorderRadius.circular(AppColors.radiusPill),
                    border: Border.all(color: AppColors.glassBorderSoft),
                  ),
                  child: Text(
                    '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 44,
              width: double.infinity,
              child: CustomPaint(
                painter: _LumyHorizonPainter(
                  dayFraction: dayFrac,
                  isNight: isNight,
                  orbColor: isNight ? AppColors.accentBlue : AppColors.accent,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LumyHorizonPainter extends CustomPainter {
  final double dayFraction;
  final bool isNight;
  final Color orbColor;

  _LumyHorizonPainter({
    required this.dayFraction,
    required this.isNight,
    required this.orbColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final horizonY = size.height * 0.62;

    // Horizon hairline
    final horizonPaint = Paint()
      ..color = AppColors.glassBorderSoft
      ..strokeWidth = 1.0;
    canvas.drawLine(
      Offset(0, horizonY),
      Offset(size.width, horizonY),
      horizonPaint,
    );

    // Sinusoidal celestial curve (midnight at left/right troughs, noon at center peak)
    final path = Path();
    const steps = 60;
    for (int i = 0; i <= steps; i++) {
      final t = i / steps;
      final x = t * size.width;
      final angle = t * math.pi * 2 - math.pi / 2;
      final y = horizonY - math.sin(angle) * (size.height * 0.36);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }

    final curvePaint = Paint()
      ..shader = LinearGradient(
        colors: [
          AppColors.accentBlue.withValues(alpha: 0.45),
          AppColors.accent.withValues(alpha: 0.85),
          AppColors.accentBlue.withValues(alpha: 0.45),
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;

    canvas.drawPath(path, curvePaint);

    // Current time orb on the curve
    final orbX = dayFraction * size.width;
    final orbAngle = dayFraction * math.pi * 2 - math.pi / 2;
    final orbY = horizonY - math.sin(orbAngle) * (size.height * 0.36);

    final glowPaint = Paint()
      ..color = orbColor.withValues(alpha: 0.32)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10);
    canvas.drawCircle(Offset(orbX, orbY), 10, glowPaint);

    final corePaint = Paint()..color = orbColor;
    canvas.drawCircle(Offset(orbX, orbY), 5.2, corePaint);

    final ringPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    canvas.drawCircle(Offset(orbX, orbY), 5.2, ringPaint);
  }

  @override
  bool shouldRepaint(covariant _LumyHorizonPainter oldDelegate) =>
      oldDelegate.dayFraction != dayFraction ||
      oldDelegate.isNight != isNight ||
      oldDelegate.orbColor != orbColor;
}

/// uCal-inspired interactive Weekly Date Ribbon (`21ar/open-ui` uCal ref 9328e1bfcb7549a0).
/// Shows an "All" capsule alongside the 7 days of the current week with real
/// calendar dates, class-count indicator dots, and spring-animated selection.
class UCalWeekRibbon extends StatelessWidget {
  /// 0 = All, -1 = Today, 1..7 = Mon..Sun
  final int selectedFilter;
  final Map<int, int> classCountsByWeekday; // 1..7 -> count
  final ValueChanged<int> onSelect;

  const UCalWeekRibbon({
    super.key,
    required this.selectedFilter,
    required this.classCountsByWeekday,
    required this.onSelect,
  });

  static const _letters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final monday = now.subtract(Duration(days: now.weekday - 1));
    final todayWeekday = now.weekday;

    return FrostedGlass(
      borderRadius: 22,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      child: Row(
        children: [
          // "All" pill
          TactilePress(
            onTap: () => onSelect(0),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutBack,
              width: 40,
              height: 54,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selectedFilter == 0
                    ? AppColors.accent
                    : AppColors.surfaceElevated.withValues(alpha: 0.65),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: selectedFilter == 0
                      ? AppColors.accent
                      : AppColors.glassBorderSoft,
                ),
              ),
              child: Text(
                'ALL',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                  color: selectedFilter == 0
                      ? AppColors.onAccent
                      : AppColors.textSecondary,
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          // Mon..Sun date cells
          ...List.generate(7, (i) {
            final weekday = i + 1;
            final date = monday.add(Duration(days: i));
            final isToday = weekday == todayWeekday;
            final isSelected = selectedFilter == weekday ||
                (selectedFilter == -1 && isToday);
            final count = classCountsByWeekday[weekday] ?? 0;

            return Expanded(
              child: Padding(
                padding: EdgeInsets.only(left: i == 0 ? 0 : 4),
                child: TactilePress(
                  onTap: () => onSelect(isToday ? -1 : weekday),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutBack,
                    height: 54,
                    decoration: BoxDecoration(
                      color: isSelected
                          ? AppColors.accent
                          : (isToday
                              ? AppColors.accentBlueDim
                              : Colors.transparent),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isSelected
                            ? AppColors.accent
                            : (isToday
                                ? AppColors.accentBlue.withValues(alpha: 0.55)
                                : Colors.transparent),
                      ),
                      boxShadow: isSelected
                          ? [
                              BoxShadow(
                                color: AppColors.accent.withValues(alpha: 0.34),
                                blurRadius: 12,
                                offset: const Offset(0, 2),
                              ),
                            ]
                          : null,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          _letters[i],
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: isSelected
                                ? AppColors.onAccent.withValues(alpha: 0.75)
                                : (isToday
                                    ? AppColors.accentBlue
                                    : AppColors.textMuted),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${date.day}',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: isSelected
                                ? AppColors.onAccent
                                : AppColors.textPrimary,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        const SizedBox(height: 3),
                        // uCal density dots (0..3 dots)
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: List.generate(
                            count.clamp(0, 3),
                            (_) => Container(
                              width: 3.5,
                              height: 3.5,
                              margin:
                                  const EdgeInsets.symmetric(horizontal: 1.0),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: isSelected
                                    ? AppColors.onAccent
                                    : AppColors.accentBlue,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}
