import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

/// Master Unified Hub Logo Widget
/// Renders either the high-definition cyber emblem or an animated neon canvas.
class AppLogo extends StatelessWidget {
  final double size;
  final bool isRound;
  final bool showGlow;
  final Color? glowColor;

  const AppLogo({
    super.key,
    this.size = 64,
    this.isRound = false,
    this.showGlow = true,
    this.glowColor,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveGlowColor = glowColor ?? AppColors.accent;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: isRound ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: isRound ? null : BorderRadius.circular(size * 0.22),
        boxShadow: showGlow
            ? [
                BoxShadow(
                  color: effectiveGlowColor.withValues(alpha: 0.35),
                  blurRadius: size * 0.35,
                  spreadRadius: size * 0.02,
                ),
                BoxShadow(
                  color: const Color(0xFFFF5CA8).withValues(alpha: 0.2),
                  blurRadius: size * 0.45,
                  spreadRadius: size * 0.01,
                ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: isRound ? BorderRadius.circular(size / 2) : BorderRadius.circular(size * 0.22),
        child: Image.asset(
          isRound ? 'assets/images/app_logo_circle.png' : 'assets/images/app_logo.png',
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _FallbackVectorLogo(size: size),
        ),
      ),
    );
  }
}

class _FallbackVectorLogo extends StatelessWidget {
  final double size;
  const _FallbackVectorLogo({required this.size});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: const RadialGradient(
          colors: [Color(0xFF0F1E2E), Color(0xFF070A10)],
          radius: 0.9,
        ),
        border: Border.all(color: AppColors.accent.withValues(alpha: 0.5), width: size * 0.02),
        borderRadius: BorderRadius.circular(size * 0.22),
      ),
      child: Center(
        child: Icon(
          Icons.hub_outlined,
          size: size * 0.55,
          color: AppColors.accent,
        ),
      ),
    );
  }
}
