import 'dart:math' as math;
import 'dart:ui' show ImageFilter;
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
        scale: _pressed ? 0.955 : 1.0,
        duration: Duration(milliseconds: _pressed ? 90 : 220),
        curve: _pressed ? Curves.easeOutCubic : Curves.easeOutBack,
        child: AnimatedOpacity(
          opacity: _pressed ? 0.88 : 1.0,
          duration: Duration(milliseconds: _pressed ? 80 : 180),
          child: widget.child,
        ),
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
    this.borderRadius = const BorderRadius.all(Radius.circular(24)),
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

        return ClipRRect(
          borderRadius: widget.borderRadius,
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
            child: Container(
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    AppColors.glassFillLight,
                    AppColors.glassFill,
                  ],
                ),
                borderRadius: widget.borderRadius,
                border: Border.all(
                  color: widget.active ? borderColor : AppColors.glassBorderSoft,
                ),
                boxShadow: widget.active
                    ? [
                        BoxShadow(
                          color: AppColors.accent
                              .withValues(alpha: 0.08 + 0.09 * pulse),
                          blurRadius: 22 + 10 * pulse,
                          spreadRadius: 0,
                        ),
                      ]
                    : null,
              ),
              child: child,
            ),
          ),
        );
      },
      child: widget.child,
    );
  }
}


/// Interactive 3D perspective card that smoothly tilts toward the user's touch
/// with a subtle specular highlight sheen and soft elevation shadow.
class Tilt3DCard extends StatefulWidget {
  final Widget child;
  final BorderRadius borderRadius;
  final Color? glowColor;
  final double maxTilt;

  const Tilt3DCard({
    super.key,
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(18)),
    this.glowColor,
    this.maxTilt = 0.085,
  });

  @override
  State<Tilt3DCard> createState() => _Tilt3DCardState();
}

class _Tilt3DCardState extends State<Tilt3DCard> {
  double _dx = 0;
  double _dy = 0;
  bool _touching = false;

  void _updateTilt(Offset localPos, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    final nx = ((localPos.dx / size.width) - 0.5) * 2.0;
    final ny = ((localPos.dy / size.height) - 0.5) * 2.0;
    setState(() {
      _dx = nx.clamp(-1.0, 1.0);
      _dy = ny.clamp(-1.0, 1.0);
      _touching = true;
    });
  }

  void _resetTilt() {
    if (!_touching && _dx == 0 && _dy == 0) return;
    setState(() {
      _dx = 0;
      _dy = 0;
      _touching = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final glow = widget.glowColor ?? AppColors.accent;
    return LayoutBuilder(
      builder: (context, constraints) {
        return GestureDetector(
          behavior: HitTestBehavior.translucent,
          onPanDown: (d) => _updateTilt(
            d.localPosition,
            Size(constraints.maxWidth, constraints.hasBoundedHeight ? constraints.maxHeight : 180),
          ),
          onPanUpdate: (d) => _updateTilt(
            d.localPosition,
            Size(constraints.maxWidth, constraints.hasBoundedHeight ? constraints.maxHeight : 180),
          ),
          onPanEnd: (_) => _resetTilt(),
          onPanCancel: _resetTilt,
          child: TweenAnimationBuilder<Offset>(
            tween: Tween(begin: Offset.zero, end: Offset(_dx, _dy)),
            duration: Duration(milliseconds: _touching ? 80 : 320),
            curve: Curves.easeOutCubic,
            builder: (context, offset, child) {
              final matrix = Matrix4.identity()
                ..setEntry(3, 2, 0.0014)
                ..rotateX(-offset.dy * widget.maxTilt)
                ..rotateY(offset.dx * widget.maxTilt);
              return Transform(
                alignment: Alignment.center,
                transform: matrix,
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: widget.borderRadius,
                    boxShadow: [
                      BoxShadow(
                        color: glow.withValues(alpha: _touching ? 0.16 : 0.05),
                        blurRadius: _touching ? 26 : 14,
                        offset: Offset(-offset.dx * 8, 8 - offset.dy * 4),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: widget.borderRadius,
                    child: Stack(
                      children: [
                        child!,
                        if (_touching)
                          Positioned.fill(
                            child: IgnorePointer(
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: RadialGradient(
                                    center: Alignment(offset.dx * 0.8, offset.dy * 0.8),
                                    radius: 1.15,
                                    colors: [
                                      glow.withValues(alpha: 0.12),
                                      Colors.transparent,
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              );
            },
            child: widget.child,
          ),
        );
      },
    );
  }
}

/// Animated primary button with a subtle traveling light sheen.
class ShimmerGlowButton extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final double height;
  final BorderRadius borderRadius;

  const ShimmerGlowButton({
    super.key,
    required this.child,
    required this.onTap,
    this.height = 50,
    this.borderRadius = const BorderRadius.all(Radius.circular(999)),
  });

  @override
  State<ShimmerGlowButton> createState() => _ShimmerGlowButtonState();
}

class _ShimmerGlowButtonState extends State<ShimmerGlowButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TactilePress(
      onTap: widget.onTap,
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (context, child) {
          final slide = _ctrl.value * 3.0 - 1.0;
          return Container(
            height: widget.height,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: widget.onTap == null ? AppColors.border : AppColors.accent,
              borderRadius: widget.borderRadius,
              boxShadow: widget.onTap == null
                  ? null
                  : [
                      BoxShadow(
                        color: AppColors.accent.withValues(alpha: 0.24),
                        blurRadius: 18,
                        offset: const Offset(0, 4),
                      ),
                    ],
            ),
            child: ClipRRect(
              borderRadius: widget.borderRadius,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  if (widget.onTap != null)
                    Positioned.fill(
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment(slide - 0.5, -1),
                              end: Alignment(slide + 0.5, 1),
                              colors: [
                                Colors.transparent,
                                Colors.white.withValues(alpha: 0.22),
                                Colors.transparent,
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  child!,
                ],
              ),
            ),
          );
        },
        child: widget.child,
      ),
    );
  }
}

/// Compact animated status pill with breathing dot for LIVE / ARMED / DND states.
class NeonStatusPill extends StatelessWidget {
  final String label;
  final Color color;
  final bool pulsing;

  const NeonStatusPill({
    super.key,
    required this.label,
    this.color = AppColors.accent,
    this.pulsing = true,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.42)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          PulseDot(color: color, active: pulsing, size: 6),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.0,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}


/// Reusable liquid frosted glass container with Gaussian blur, top-edge
/// specular rim lighting, translucent gradient fill, and generous radius.
class FrostedGlass extends StatelessWidget {
  final Widget child;
  final double borderRadius;
  final EdgeInsetsGeometry? padding;
  final double blurSigma;
  final Color? borderColor;
  final Color? tintColor;
  final List<BoxShadow>? boxShadow;

  const FrostedGlass({
    super.key,
    required this.child,
    this.borderRadius = AppColors.radiusCard,
    this.padding,
    this.blurSigma = 22.0,
    this.borderColor,
    this.tintColor,
    this.boxShadow,
  });

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(borderRadius);
    return Container(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: boxShadow ??
            [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.28),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  tintColor ?? AppColors.glassFillLight,
                  (tintColor ?? AppColors.glassFill).withValues(alpha: 0.78),
                ],
              ),
              borderRadius: radius,
              border: Border.all(
                color: borderColor ?? AppColors.glassBorderSoft,
                width: 1.0,
              ),
            ),
            child: Stack(
              children: [
                // Subtle top specular liquid-glass highlight sheen
                Positioned(
                  top: 0,
                  left: 16,
                  right: 16,
                  child: IgnorePointer(
                    child: Container(
                      height: 1.0,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Colors.transparent,
                            Colors.white.withValues(alpha: 0.24),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: padding ?? EdgeInsets.zero,
                  child: child,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Slowly breathing ambient aurora backdrop inspired by Bevel & Lumy
/// so frosted glass cards glow with living depth behind every screen.
class AmbientGlassBackground extends StatefulWidget {
  final Widget child;

  const AmbientGlassBackground({super.key, required this.child});

  @override
  State<AmbientGlassBackground> createState() => _AmbientGlassBackgroundState();
}

class _AmbientGlassBackgroundState extends State<AmbientGlassBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 10),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        AnimatedBuilder(
          animation: _ctrl,
          builder: (context, _) {
            final t = Curves.easeInOutSine.transform(_ctrl.value);
            return Stack(
              children: [
                Positioned(
                  top: -95 + (t * 22),
                  right: -75 + (t * 14),
                  child: IgnorePointer(
                    child: Container(
                      width: 290,
                      height: 290,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [
                            AppColors.accent
                                .withValues(alpha: 0.14 + 0.05 * t),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  bottom: 65 - (t * 18),
                  left: -95 + (t * 16),
                  child: IgnorePointer(
                    child: Container(
                      width: 310,
                      height: 310,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [
                            AppColors.accentBlue
                                .withValues(alpha: 0.16 + 0.05 * (1 - t)),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
        Positioned.fill(child: widget.child),
      ],
    );
  }
}
