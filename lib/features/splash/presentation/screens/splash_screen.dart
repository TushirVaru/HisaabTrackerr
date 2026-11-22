import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:unified_app/core/theme/app_colors.dart';
import 'package:unified_app/core/widgets/app_logo.dart';

/// Breathtaking Cyberpunk Animated Splash Screen matching app theme
class SplashScreen extends StatefulWidget {
  final VoidCallback? onCompleted;
  final Duration duration;

  const SplashScreen({
    super.key,
    this.onCompleted,
    this.duration = const Duration(milliseconds: 2200),
  });

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with TickerProviderStateMixin {
  late final AnimationController _mainController;
  late final AnimationController _orbitController;
  late final AnimationController _pulseController;

  late final Animation<double> _scaleAnimation;
  late final Animation<double> _glowAnimation;
  late final Animation<double> _textFadeAnimation;
  late final Animation<double> _letterSpacingAnimation;
  late final Animation<double> _progressAnimation;

  String _statusText = 'INITIALIZING PROTOCOLS...';

  @override
  void initState() {
    super.initState();

    _mainController = AnimationController(
      vsync: this,
      duration: widget.duration,
    );

    _orbitController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 8),
    )..repeat();

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);

    _scaleAnimation = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.6, end: 1.05).chain(CurveTween(curve: Curves.easeOutBack)),
        weight: 60,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.05, end: 1.0).chain(CurveTween(curve: Curves.easeInOut)),
        weight: 40,
      ),
    ]).animate(_mainController);

    _glowAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _mainController,
        curve: const Interval(0.2, 0.7, curve: Curves.easeOut),
      ),
    );

    _textFadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _mainController,
        curve: const Interval(0.35, 0.75, curve: Curves.easeIn),
      ),
    );

    _letterSpacingAnimation = Tween<double>(begin: 1.0, end: 4.5).animate(
      CurvedAnimation(
        parent: _mainController,
        curve: const Interval(0.35, 0.85, curve: Curves.easeOutCubic),
      ),
    );

    _progressAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _mainController,
        curve: const Interval(0.1, 0.95, curve: Curves.easeInOut),
      ),
    );

    _mainController.addListener(() {
      final p = _mainController.value;
      if (p > 0.75 && _statusText != 'SYSTEM READY') {
        setState(() => _statusText = 'SYSTEM READY');
      } else if (p > 0.45 && p <= 0.75 && _statusText != 'CALIBRATING HUD...') {
        setState(() => _statusText = 'CALIBRATING HUD...');
      }
    });

    _mainController.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        widget.onCompleted?.call();
      }
    });

    _mainController.forward();
  }

  @override
  void dispose() {
    _mainController.dispose();
    _orbitController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF07090E),
      body: Stack(
        alignment: Alignment.center,
        children: [
          // 1. Ambient Background Neon Glows
          Positioned(
            top: -100,
            left: -100,
            child: Container(
              width: 320,
              height: 320,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.accent.withValues(alpha: 0.12),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.accent.withValues(alpha: 0.15),
                    blurRadius: 120,
                    spreadRadius: 80,
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            bottom: -80,
            right: -80,
            child: Container(
              width: 300,
              height: 300,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFFFF5CA8).withValues(alpha: 0.1),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFFF5CA8).withValues(alpha: 0.12),
                    blurRadius: 100,
                    spreadRadius: 70,
                  ),
                ],
              ),
            ),
          ),

          // 2. Center Stage: Logo, Ring, Pulse & Title
          Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Outer Orbiting Cyber Ring
                SizedBox(
                  width: 170,
                  height: 170,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      // Rotating Dashed Ring
                      AnimatedBuilder(
                        animation: _orbitController,
                        builder: (context, child) {
                          return Transform.rotate(
                            angle: _orbitController.value * 2 * math.pi,
                            child: CustomPaint(
                              size: const Size(160, 160),
                              painter: _CyberDashedRingPainter(
                                color: AppColors.accent.withValues(alpha: 0.35),
                                strokeWidth: 1.5,
                              ),
                            ),
                          );
                        },
                      ),
                      // Reverse Rotating Particle Nodes
                      AnimatedBuilder(
                        animation: _orbitController,
                        builder: (context, child) {
                          return Transform.rotate(
                            angle: -_orbitController.value * 2 * math.pi,
                            child: CustomPaint(
                              size: const Size(174, 174),
                              painter: _CyberNodePointsPainter(),
                            ),
                          );
                        },
                      ),
                      // Scaled & Glowing App Logo
                      AnimatedBuilder(
                        animation: _mainController,
                        builder: (context, child) {
                          return Transform.scale(
                            scale: _scaleAnimation.value,
                            child: Opacity(
                              opacity: _glowAnimation.value.clamp(0.0, 1.0),
                              child: AppLogo(
                                size: 108,
                                showGlow: true,
                                glowColor: Color.lerp(
                                  AppColors.accent,
                                  const Color(0xFFFF5CA8),
                                  _pulseController.value,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 32),

                // App Title with Animated Letter Spacing & Glow
                AnimatedBuilder(
                  animation: _mainController,
                  builder: (context, child) {
                    return Opacity(
                      opacity: _textFadeAnimation.value,
                      child: Column(
                        children: [
                          Text(
                            'HISAABTRACKERR',
                            style: GoogleFonts.orbitron(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              letterSpacing: _letterSpacingAnimation.value,
                              color: AppColors.textPrimary,
                              shadows: [
                                Shadow(
                                  color: AppColors.accent.withValues(alpha: 0.7),
                                  blurRadius: 16,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _buildPillDot('HISAAB', AppColors.accent),
                              _buildDotSeparator(),
                              _buildPillDot('SPLIT', AppColors.income),
                              _buildDotSeparator(),
                              _buildPillDot('PARTY', AppColors.partyBirthday),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
          ),

          // 3. Bottom Futuristic Progress & Status
          Positioned(
            bottom: 48,
            left: 36,
            right: 36,
            child: AnimatedBuilder(
              animation: _mainController,
              builder: (context, child) {
                return Opacity(
                  opacity: _textFadeAnimation.value,
                  child: Column(
                    children: [
                      // Status Text
                      Text(
                        _statusText,
                        style: GoogleFonts.orbitron(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 1.5,
                          color: AppColors.accent.withValues(alpha: 0.8),
                        ),
                      ),
                      const SizedBox(height: 12),
                      // Progress Bar
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: Container(
                          height: 3,
                          width: double.infinity,
                          color: AppColors.accentLine.withValues(alpha: 0.3),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: FractionallySizedBox(
                              widthFactor: _progressAnimation.value,
                              child: Container(
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [
                                      AppColors.accent,
                                      Color(0xFF38BDF8),
                                      Color(0xFFFF5CA8),
                                    ],
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: AppColors.accent.withValues(alpha: 0.8),
                                      blurRadius: 6,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPillDot(String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 5,
          height: 5,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: 0.8),
                blurRadius: 4,
                spreadRadius: 1,
              ),
            ],
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: GoogleFonts.orbitron(
            fontSize: 9,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.2,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }

  Widget _buildDotSeparator() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Text(
        '•',
        style: TextStyle(color: AppColors.border.withValues(alpha: 0.5), fontSize: 12),
      ),
    );
  }
}

class _CyberDashedRingPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;

  _CyberDashedRingPainter({required this.color, required this.strokeWidth});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;

    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;
    const count = 36;
    const sweep = (2 * math.pi) / count;

    for (int i = 0; i < count; i += 2) {
      final startAngle = i * sweep;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startAngle,
        sweep * 0.7,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _CyberNodePointsPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paintCyan = Paint()
      ..color = AppColors.accent
      ..style = PaintingStyle.fill;

    final paintPink = Paint()
      ..color = const Color(0xFFFF5CA8)
      ..style = PaintingStyle.fill;

    final paintGreen = Paint()
      ..color = const Color(0xFF19F58B)
      ..style = PaintingStyle.fill;

    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;

    // Three node points at 120° intervals
    final p1 = Offset(center.dx + radius * math.cos(0), center.dy + radius * math.sin(0));
    final p2 = Offset(center.dx + radius * math.cos(2 * math.pi / 3), center.dy + radius * math.sin(2 * math.pi / 3));
    final p3 = Offset(center.dx + radius * math.cos(4 * math.pi / 3), center.dy + radius * math.sin(4 * math.pi / 3));

    canvas.drawCircle(p1, 2.5, paintCyan);
    canvas.drawCircle(p2, 2.5, paintPink);
    canvas.drawCircle(p3, 2.5, paintGreen);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
