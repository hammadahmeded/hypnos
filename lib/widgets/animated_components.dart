import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_theme.dart';

class TactilePress extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final BorderRadius? borderRadius;
  final bool haptic;

  const TactilePress({
    super.key,
    required this.child,
    this.onTap,
    this.borderRadius,
    this.haptic = true,
  });

  @override
  State<TactilePress> createState() => _TactilePressState();
}

class _TactilePressState extends State<TactilePress> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown:
          widget.onTap == null ? null : (_) => setState(() => _pressed = true),
      onTapUp: widget.onTap == null
          ? null
          : (_) => setState(() => _pressed = false),
      onTapCancel:
          widget.onTap == null ? null : () => setState(() => _pressed = false),
      onTap: widget.onTap == null
          ? null
          : () {
              if (widget.haptic) {
                HapticFeedback.selectionClick();
              }
              widget.onTap!();
            },
      child: AnimatedScale(
        scale: _pressed ? 0.97 : 1.0,
        duration: Duration(milliseconds: _pressed ? 90 : 160),
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}

class PulseDot extends StatefulWidget {
  final Color color;
  final bool active;
  final double size;

  const PulseDot({
    super.key,
    required this.color,
    this.active = true,
    this.size = 8,
  });

  @override
  State<PulseDot> createState() => _PulseDotState();
}

class _PulseDotState extends State<PulseDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    if (widget.active) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(covariant PulseDot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !_controller.isAnimating) {
      _controller.repeat(reverse: true);
    } else if (!widget.active && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.active) {
      return Container(
        width: widget.size,
        height: widget.size,
        decoration: const BoxDecoration(
          color: AppColors.textMuted,
          shape: BoxShape.circle,
        ),
      );
    }

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final v = _controller.value;
        return Container(
          width: widget.size,
          height: widget.size,
          decoration: BoxDecoration(
            color: widget.color.withValues(alpha: 0.45 + 0.55 * v),
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: widget.color.withValues(alpha: 0.35 * v),
                blurRadius: 6 * v + 2,
                spreadRadius: 1 * v,
              ),
            ],
          ),
        );
      },
    );
  }
}

class StaggeredEntrance extends StatelessWidget {
  final Widget child;
  final int index;

  const StaggeredEntrance({
    super.key,
    required this.child,
    this.index = 0,
  });

  @override
  Widget build(BuildContext context) {
    final delayMs = (index * 45).clamp(0, 270);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: Duration(milliseconds: 260 + delayMs),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) {
        return Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(0, 10 * (1.0 - value)),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}

class SleepWindowBar extends StatelessWidget {
  final int bedHour;
  final int bedMinute;
  final int wakeHour;
  final int wakeMinute;
  final bool enabled;

  const SleepWindowBar({
    super.key,
    required this.bedHour,
    required this.bedMinute,
    required this.wakeHour,
    required this.wakeMinute,
    required this.enabled,
  });

  @override
  Widget build(BuildContext context) {
    final startFrac = (bedHour * 60 + bedMinute) / (24 * 60);
    final endFrac = (wakeHour * 60 + wakeMinute) / (24 * 60);

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutCubic,
      builder: (context, anim, _) {
        return SizedBox(
          height: 6,
          width: double.infinity,
          child: CustomPaint(
            painter: _SleepBarPainter(
              startFrac: startFrac,
              endFrac: endFrac,
              enabled: enabled,
              progress: anim,
            ),
          ),
        );
      },
    );
  }
}

class _SleepBarPainter extends CustomPainter {
  final double startFrac;
  final double endFrac;
  final bool enabled;
  final double progress;

  _SleepBarPainter({
    required this.startFrac,
    required this.endFrac,
    required this.enabled,
    required this.progress,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final trackPaint = Paint()
      ..color = AppColors.background
      ..style = PaintingStyle.fill;

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Offset.zero & size,
        const Radius.circular(3),
      ),
      trackPaint,
    );

    final activePaint = Paint()
      ..color = enabled ? AppColors.accent : AppColors.textMuted
      ..style = PaintingStyle.fill;

    if (endFrac > startFrac) {
      final left = startFrac * size.width;
      final width = (endFrac - startFrac) * size.width * progress;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(left, 0, width, size.height),
          const Radius.circular(3),
        ),
        activePaint,
      );
    } else {
      final rightLeft = startFrac * size.width;
      final rightWidth = (1.0 - startFrac) * size.width * progress;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(rightLeft, 0, rightWidth, size.height),
          const Radius.circular(3),
        ),
        activePaint,
      );

      final leftWidth = endFrac * size.width * progress;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(0, 0, leftWidth, size.height),
          const Radius.circular(3),
        ),
        activePaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SleepBarPainter oldDelegate) {
    return oldDelegate.startFrac != startFrac ||
        oldDelegate.endFrac != endFrac ||
        oldDelegate.enabled != enabled ||
        oldDelegate.progress != progress;
  }
}

class SleepDial extends StatelessWidget {
  final int bedHour;
  final int bedMinute;
  final int wakeHour;
  final int wakeMinute;
  final bool enabled;
  final String centerLabel;
  final double size;

  const SleepDial({
    super.key,
    required this.bedHour,
    required this.bedMinute,
    required this.wakeHour,
    required this.wakeMinute,
    required this.enabled,
    required this.centerLabel,
    this.size = 112,
  });

  @override
  Widget build(BuildContext context) {
    final startFrac = (bedHour * 60 + bedMinute) / (24 * 60);
    final endFrac = (wakeHour * 60 + wakeMinute) / (24 * 60);

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeOutCubic,
      builder: (context, progress, _) {
        return SizedBox(
          width: size,
          height: size,
          child: CustomPaint(
            painter: _SleepDialPainter(
              startFrac: startFrac,
              endFrac: endFrac,
              enabled: enabled,
              progress: progress,
            ),
            child: Center(
              child: Text(
                centerLabel,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  color: enabled ? AppColors.textPrimary : AppColors.textMuted,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SleepDialPainter extends CustomPainter {
  final double startFrac;
  final double endFrac;
  final bool enabled;
  final double progress;

  _SleepDialPainter({
    required this.startFrac,
    required this.endFrac,
    required this.enabled,
    required this.progress,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) / 2) - 8;

    // 24 perimeter tick marks
    final tickPaint = Paint()
      ..color = AppColors.border
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;

    for (var i = 0; i < 24; i++) {
      final angle = -math.pi / 2 + (i / 24) * 2 * math.pi;
      final isMajor = i % 6 == 0;
      final outer = radius + 4;
      final inner = radius - (isMajor ? 2 : 0);
      canvas.drawLine(
        Offset(center.dx + inner * math.cos(angle),
            center.dy + inner * math.sin(angle)),
        Offset(center.dx + outer * math.cos(angle),
            center.dy + outer * math.sin(angle)),
        tickPaint,
      );
    }

    // Track
    final trackPaint = Paint()
      ..color = AppColors.background
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8;
    canvas.drawCircle(center, radius - 6, trackPaint);

    // Arc from bedtime to wake-up
    final spanFrac = endFrac > startFrac
        ? endFrac - startFrac
        : (1.0 - startFrac) + endFrac;
    final startAngle = -math.pi / 2 + startFrac * 2 * math.pi;
    final sweepAngle = spanFrac * 2 * math.pi * progress;

    final rect = Rect.fromCircle(center: center, radius: radius - 6);
    final arcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.round
      ..shader = enabled
          ? SweepGradient(
              startAngle: 0,
              endAngle: 2 * math.pi,
              colors: const [AppColors.accentBlue, AppColors.accent],
              transform: GradientRotation(startAngle),
            ).createShader(rect)
          : null
      ..color = AppColors.textMuted;

    if (sweepAngle > 0.01) {
      canvas.drawArc(rect, startAngle, sweepAngle, false, arcPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _SleepDialPainter oldDelegate) {
    return oldDelegate.startFrac != startFrac ||
        oldDelegate.endFrac != endFrac ||
        oldDelegate.enabled != enabled ||
        oldDelegate.progress != progress;
  }
}

class AmbientGlowCard extends StatefulWidget {
  final Widget child;
  final bool active;
  final BorderRadius borderRadius;

  const AmbientGlowCard({
    super.key,
    required this.child,
    required this.active,
    this.borderRadius = const BorderRadius.all(Radius.circular(18)),
  });

  @override
  State<AmbientGlowCard> createState() => _AmbientGlowCardState();
}

class _AmbientGlowCardState extends State<AmbientGlowCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    );
    if (widget.active) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(covariant AmbientGlowCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !_controller.isAnimating) {
      _controller.repeat(reverse: true);
    } else if (!widget.active && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final pulse = widget.active ? _controller.value : 0.0;
        final borderColor = widget.active
            ? Color.lerp(
                AppColors.border,
                AppColors.accent.withValues(alpha: 0.55),
                0.35 + 0.65 * pulse,
              )!
            : AppColors.border;

        return Container(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: widget.borderRadius,
            border: Border.all(color: borderColor),
            boxShadow: widget.active
                ? [
                    BoxShadow(
                      color: AppColors.accent
                          .withValues(alpha: 0.05 + 0.08 * pulse),
                      blurRadius: 18 + 10 * pulse,
                      spreadRadius: 0,
                    ),
                  ]
                : null,
          ),
          child: child,
        );
      },
      child: widget.child,
    );
  }
}
