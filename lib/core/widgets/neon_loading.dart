import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../theme/futuristic_theme.dart';

/// A futuristic neon-styled loading spinner
class NeonSpinner extends StatefulWidget {
  final Color neonColor;
  final double size;
  final double strokeWidth;

  const NeonSpinner({
    super.key,
    this.neonColor = NeonColors.cyan,
    this.size = 40,
    this.strokeWidth = 3,
  });

  @override
  State<NeonSpinner> createState() => _NeonSpinnerState();
}

class _NeonSpinnerState extends State<NeonSpinner>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat();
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
        return Transform.rotate(
          angle: _controller.value * 2 * 3.14159,
          child: Container(
            width: widget.size,
            height: widget.size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: widget.neonColor.withOpacity(0.5 + _controller.value * 0.3),
                  blurRadius: 15,
                  spreadRadius: 2,
                ),
              ],
            ),
            child: CustomPaint(
              painter: _NeonSpinnerPainter(
                color: widget.neonColor,
                strokeWidth: widget.strokeWidth,
                progress: _controller.value,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _NeonSpinnerPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;
  final double progress;

  _NeonSpinnerPainter({
    required this.color,
    required this.strokeWidth,
    required this.progress,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final gradient = SweepGradient(
      startAngle: 0.0,
      endAngle: 3.14159 * 2,
      colors: [
        color.withOpacity(0.0),
        color.withOpacity(0.3),
        color.withOpacity(0.7),
        color,
      ],
      stops: const [0.0, 0.3, 0.7, 1.0],
      transform: GradientRotation(progress * 2 * 3.14159),
    );

    final paint = Paint()
      ..shader = gradient.createShader(rect)
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - strokeWidth) / 2;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      0,
      3.14159 * 1.8,
      false,
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _NeonSpinnerPainter oldDelegate) {
    return progress != oldDelegate.progress;
  }
}

/// A pulsing neon dot indicator
class NeonPulseDot extends StatefulWidget {
  final Color neonColor;
  final double size;
  final Duration pulseDuration;

  const NeonPulseDot({
    super.key,
    this.neonColor = NeonColors.cyan,
    this.size = 12,
    this.pulseDuration = const Duration(milliseconds: 1000),
  });

  @override
  State<NeonPulseDot> createState() => _NeonPulseDotState();
}

class _NeonPulseDotState extends State<NeonPulseDot>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.pulseDuration,
    )..repeat(reverse: true);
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
        return Container(
          width: widget.size + _controller.value * 4,
          height: widget.size + _controller.value * 4,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: widget.neonColor,
            boxShadow: [
              BoxShadow(
                color: widget.neonColor.withOpacity(0.8 - _controller.value * 0.3),
                blurRadius: 10 + _controller.value * 10,
                spreadRadius: _controller.value * 3,
              ),
            ],
          ),
        );
      },
    );
  }
}

/// A neon-styled progress bar
class NeonProgressBar extends StatefulWidget {
  final double progress;
  final Color neonColor;
  final double height;
  final bool showGlow;

  const NeonProgressBar({
    super.key,
    required this.progress,
    this.neonColor = NeonColors.cyan,
    this.height = 8,
    this.showGlow = true,
  });

  @override
  State<NeonProgressBar> createState() => _NeonProgressBarState();
}

class _NeonProgressBarState extends State<NeonProgressBar>
    with SingleTickerProviderStateMixin {
  late AnimationController _shimmerController;

  @override
  void initState() {
    super.initState();
    _shimmerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    )..repeat();
  }

  @override
  void dispose() {
    _shimmerController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _shimmerController,
      builder: (context, child) {
        return Container(
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.height / 2),
            color: NeonColors.surfaceLight,
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              return Stack(
                children: [
                  AnimatedContainer(
                    duration: NeonDurations.normal,
                    width: constraints.maxWidth * widget.progress.clamp(0.0, 1.0),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(widget.height / 2),
                      gradient: LinearGradient(
                        colors: [
                          widget.neonColor.withOpacity(0.7),
                          widget.neonColor,
                          widget.neonColor.withOpacity(0.7),
                        ],
                        stops: [
                          0.0,
                          0.5 + _shimmerController.value * 0.3,
                          1.0,
                        ],
                      ),
                      boxShadow: widget.showGlow
                          ? [
                              BoxShadow(
                                color: widget.neonColor.withOpacity(0.5),
                                blurRadius: 8,
                              ),
                            ]
                          : null,
                    ),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }
}

/// A shimmer/skeleton loading widget with neon effect
class NeonShimmer extends StatefulWidget {
  final double width;
  final double height;
  final double borderRadius;
  final Color? baseColor;
  final Color? highlightColor;

  const NeonShimmer({
    super.key,
    this.width = double.infinity,
    this.height = 20,
    this.borderRadius = 8,
    this.baseColor,
    this.highlightColor,
  });

  @override
  State<NeonShimmer> createState() => _NeonShimmerState();
}

class _NeonShimmerState extends State<NeonShimmer>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final baseColor = widget.baseColor ?? NeonColors.surfaceLight;
    final highlightColor = widget.highlightColor ?? NeonColors.cyan;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.borderRadius),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                baseColor,
                highlightColor.withOpacity(0.3),
                baseColor,
              ],
              stops: [
                0.0,
                0.3 + _controller.value * 0.4,
                1.0,
              ],
            ),
          ),
        );
      },
    );
  }
}

/// A full-screen loading overlay with neon spinner
class NeonLoadingOverlay extends StatelessWidget {
  final String? message;
  final Color neonColor;

  const NeonLoadingOverlay({
    super.key,
    this.message,
    this.neonColor = NeonColors.cyan,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: NeonColors.background.withOpacity(0.9),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            NeonSpinner(neonColor: neonColor, size: 60),
            if (message != null) ...[
              const SizedBox(height: NeonSpacing.lg),
              Text(
                message!,
                style: TextStyle(
                  fontFamily: 'Orbitron',
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  letterSpacing: 1,
                  color: neonColor,
                ),
              )
                  .animate(onPlay: (controller) => controller.repeat())
                  .fadeIn(duration: 500.ms)
                  .then()
                  .fadeOut(duration: 500.ms),
            ],
          ],
        ),
      ),
    );
  }
}
