import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../theme/futuristic_theme.dart';

/// A futuristic neon-styled text with optional glow effect
class NeonText extends StatelessWidget {
  final String text;
  final Color neonColor;
  final double fontSize;
  final FontWeight fontWeight;
  final bool enableGlow;
  final double glowIntensity;
  final TextAlign textAlign;
  final int? maxLines;
  final TextOverflow? overflow;
  final String? fontFamily;

  const NeonText({
    super.key,
    required this.text,
    this.neonColor = NeonColors.cyan,
    this.fontSize = 14,
    this.fontWeight = FontWeight.w400,
    this.enableGlow = false,
    this.glowIntensity = 0.6,
    this.textAlign = TextAlign.start,
    this.maxLines,
    this.overflow,
    this.fontFamily,
  });

  /// Display large headline style
  factory NeonText.displayLarge(
    String text, {
    Color color = NeonColors.cyan,
    bool glow = true,
  }) {
    return NeonText(
      text: text,
      neonColor: color,
      fontSize: 57,
      fontWeight: FontWeight.w700,
      enableGlow: glow,
      fontFamily: 'Orbitron',
    );
  }

  /// Display medium headline style
  factory NeonText.displayMedium(
    String text, {
    Color color = NeonColors.cyan,
    bool glow = true,
  }) {
    return NeonText(
      text: text,
      neonColor: color,
      fontSize: 45,
      fontWeight: FontWeight.w700,
      enableGlow: glow,
      fontFamily: 'Orbitron',
    );
  }

  /// Headline style
  factory NeonText.headline(
    String text, {
    Color color = NeonColors.cyan,
    bool glow = false,
  }) {
    return NeonText(
      text: text,
      neonColor: color,
      fontSize: 28,
      fontWeight: FontWeight.w600,
      enableGlow: glow,
      fontFamily: 'Orbitron',
    );
  }

  /// Title style
  factory NeonText.title(
    String text, {
    Color color = NeonColors.textPrimary,
    bool glow = false,
  }) {
    return NeonText(
      text: text,
      neonColor: color,
      fontSize: 18,
      fontWeight: FontWeight.w500,
      enableGlow: glow,
      fontFamily: 'Rajdhani',
    );
  }

  /// Body text style
  factory NeonText.body(
    String text, {
    Color color = NeonColors.textPrimary,
  }) {
    return NeonText(
      text: text,
      neonColor: color,
      fontSize: 16,
      fontWeight: FontWeight.w400,
      fontFamily: 'Rajdhani',
    );
  }

  /// Caption/label style
  factory NeonText.caption(
    String text, {
    Color color = NeonColors.textSecondary,
  }) {
    return NeonText(
      text: text,
      neonColor: color,
      fontSize: 12,
      fontWeight: FontWeight.w400,
      fontFamily: 'Rajdhani',
    );
  }

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontFamily: fontFamily ?? 'Orbitron',
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: neonColor,
      letterSpacing: fontFamily == 'Orbitron' ? 1.0 : 0.3,
      shadows: enableGlow
          ? [
              Shadow(
                color: neonColor.withOpacity(glowIntensity),
                blurRadius: 10,
              ),
              Shadow(
                color: neonColor.withOpacity(glowIntensity * 0.5),
                blurRadius: 20,
              ),
            ]
          : null,
    );

    return Text(
      text,
      style: style,
      textAlign: textAlign,
      maxLines: maxLines,
      overflow: overflow,
    );
  }
}

/// An animated neon text that pulses/glows
class AnimatedNeonText extends StatefulWidget {
  final String text;
  final Color neonColor;
  final double fontSize;
  final FontWeight fontWeight;
  final Duration pulseDuration;
  final String? fontFamily;

  const AnimatedNeonText({
    super.key,
    required this.text,
    this.neonColor = NeonColors.cyan,
    this.fontSize = 14,
    this.fontWeight = FontWeight.w400,
    this.pulseDuration = const Duration(milliseconds: 1500),
    this.fontFamily,
  });

  @override
  State<AnimatedNeonText> createState() => _AnimatedNeonTextState();
}

class _AnimatedNeonTextState extends State<AnimatedNeonText>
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
        final glowIntensity = 0.3 + _controller.value * 0.7;

        return Text(
          widget.text,
          style: TextStyle(
            fontFamily: widget.fontFamily ?? 'Orbitron',
            fontSize: widget.fontSize,
            fontWeight: widget.fontWeight,
            color: widget.neonColor,
            letterSpacing: 1.0,
            shadows: [
              Shadow(
                color: widget.neonColor.withOpacity(glowIntensity),
                blurRadius: 10 + _controller.value * 10,
              ),
              Shadow(
                color: widget.neonColor.withOpacity(glowIntensity * 0.5),
                blurRadius: 20 + _controller.value * 15,
              ),
            ],
          ),
        );
      },
    );
  }
}

/// A neon-styled counter/number display
class NeonCounter extends StatelessWidget {
  final String value;
  final String? label;
  final Color neonColor;
  final double size;

  const NeonCounter({
    super.key,
    required this.value,
    this.label,
    this.neonColor = NeonColors.cyan,
    this.size = 48,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          style: TextStyle(
            fontFamily: 'Orbitron',
            fontSize: size,
            fontWeight: FontWeight.w700,
            color: neonColor,
            letterSpacing: 2,
            shadows: [
              Shadow(
                color: neonColor.withOpacity(0.8),
                blurRadius: 20,
              ),
              Shadow(
                color: neonColor.withOpacity(0.4),
                blurRadius: 40,
              ),
            ],
          ),
        )
            .animate(onPlay: (controller) => controller.repeat(reverse: true))
            .shimmer(
              duration: 2000.ms,
              color: neonColor.withOpacity(0.3),
            ),
        if (label != null) ...[
          const SizedBox(height: 4),
          Text(
            label!.toUpperCase(),
            style: TextStyle(
              fontFamily: 'Orbitron',
              fontSize: 12,
              fontWeight: FontWeight.w500,
              letterSpacing: 2,
              color: neonColor.withOpacity(0.7),
            ),
          ),
        ],
      ],
    );
  }
}

/// A neon-styled badge/tag
class NeonBadge extends StatelessWidget {
  final String text;
  final Color neonColor;
  final IconData? icon;
  final double fontSize;

  const NeonBadge({
    super.key,
    required this.text,
    this.neonColor = NeonColors.cyan,
    this.icon,
    this.fontSize = 12,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: NeonSpacing.sm,
        vertical: NeonSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: neonColor.withOpacity(0.1),
        borderRadius: BorderRadius.circular(NeonSpacing.iconRadius),
        border: Border.all(
          color: neonColor.withOpacity(0.5),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: neonColor.withOpacity(0.2),
            blurRadius: 8,
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: fontSize, color: neonColor),
            const SizedBox(width: 4),
          ],
          Text(
            text,
            style: TextStyle(
              fontFamily: 'Orbitron',
              fontSize: fontSize,
              fontWeight: FontWeight.w500,
              letterSpacing: 0.5,
              color: neonColor,
            ),
          ),
        ],
      ),
    );
  }
}
