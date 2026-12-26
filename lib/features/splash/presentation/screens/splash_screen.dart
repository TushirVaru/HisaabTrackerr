import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:unified_app/core/theme/app_colors.dart';
import 'package:unified_app/core/widgets/app_logo.dart';

/// Animated launch splash screen with staggered monogram and wordmark reveal.
/// Animated startup splash screen shown briefly during app initialization.
class SplashScreen extends StatefulWidget {
  final VoidCallback? onCompleted;
  final Duration duration;

  const SplashScreen({
    super.key,
    this.onCompleted,
    this.duration = const Duration(milliseconds: 1600),
  });

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _logoFade;
  late final Animation<double> _logoScale;
  late final Animation<double> _textFade;
  late final Animation<Offset> _textSlide;
  late final Animation<double> _ruleWidth;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);

    _logoFade = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.45, curve: Curves.easeOut),
    );
    _logoScale = Tween<double>(begin: 0.88, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: const Interval(0.0, 0.55, curve: Curves.easeOutCubic)),
    );
    _textFade = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.25, 0.70, curve: Curves.easeOut),
    );
    _textSlide = Tween<Offset>(begin: const Offset(0, 0.18), end: Offset.zero).animate(
      CurvedAnimation(parent: _controller, curve: const Interval(0.25, 0.75, curve: Curves.easeOutCubic)),
    );
    _ruleWidth = Tween<double>(begin: 0.0, end: 36.0).animate(
      CurvedAnimation(parent: _controller, curve: const Interval(0.35, 0.80, curve: Curves.easeOutCubic)),
    );

    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        widget.onCompleted?.call();
      }
    });

    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    return Scaffold(
      backgroundColor: p.bg,
      body: SizedBox.expand(
        child: Stack(
          alignment: Alignment.center,
          children: [
          // Subtle architectural concentric hairline rings
          FadeTransition(
            opacity: _logoFade,
            child: CustomPaint(
              size: const Size(320, 320),
              painter: _ArchitecturalRingsPainter(borderColor: p.border),
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FadeTransition(
                opacity: _logoFade,
                child: ScaleTransition(
                  scale: _logoScale,
                  child: const AppLogo(size: 84),
                ),
              ),
              const SizedBox(height: 24),
              SlideTransition(
                position: _textSlide,
                child: FadeTransition(
                  opacity: _textFade,
                  child: Column(
                    children: [
                      Text(
                        'HisaabTrackerr',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 26,
                          fontWeight: FontWeight.w700,
                          color: p.textPrimary,
                          letterSpacing: -0.7,
                        ),
                      ),
                      const SizedBox(height: 12),
                      AnimatedBuilder(
                        animation: _ruleWidth,
                        builder: (context, _) => Container(
                          width: _ruleWidth.value,
                          height: 2.5,
                          decoration: BoxDecoration(
                            color: p.accent,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Ledger · Splits · Gatherings',
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: p.textSecondary,
                          letterSpacing: 0.2,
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
    );
  }
}

class _ArchitecturalRingsPainter extends CustomPainter {
  final Color borderColor;
  _ArchitecturalRingsPainter({required this.borderColor});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final paint = Paint()
      ..color = borderColor.withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    canvas.drawCircle(center, 74, paint);
    canvas.drawCircle(center, 118, paint..color = borderColor.withValues(alpha: 0.25));
    canvas.drawCircle(center, 158, paint..color = borderColor.withValues(alpha: 0.12));
  }

  @override
  bool shouldRepaint(covariant _ArchitecturalRingsPainter oldDelegate) =>
      oldDelegate.borderColor != borderColor;
}
