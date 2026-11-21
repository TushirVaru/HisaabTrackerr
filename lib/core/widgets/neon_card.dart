import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../theme/futuristic_theme.dart';

/// A futuristic neon-styled card with glassmorphism effect
class NeonCard extends StatefulWidget {
  final Widget child;
  final Color? neonColor;
  final double borderRadius;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final VoidCallback? onTap;
  final bool enableGlow;
  final bool enableGlassmorphism;
  final double glowIntensity;

  const NeonCard({
    super.key,
    required this.child,
    this.neonColor,
    this.borderRadius = NeonSpacing.cardRadius,
    this.padding,
    this.margin,
    this.onTap,
    this.enableGlow = true,
    this.enableGlassmorphism = true,
    this.glowIntensity = 0.3,
  });

  @override
  State<NeonCard> createState() => _NeonCardState();
}

class _NeonCardState extends State<NeonCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _glowController;
  bool _isHovered = false;
  bool _isPressed = false;

  @override
  void initState() {
    super.initState();
    _glowController = AnimationController(
      vsync: this,
      duration: NeonDurations.pulse,
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _glowController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final neonColor = widget.neonColor ?? NeonColors.cyan;

    return AnimatedBuilder(
      animation: _glowController,
      builder: (context, child) {
        final glowValue = _isHovered
            ? widget.glowIntensity + 0.2
            : widget.glowIntensity * (0.7 + _glowController.value * 0.3);

        return Transform.scale(
          scale: _isPressed ? 0.98 : 1.0,
          child: MouseRegion(
            onEnter: (_) => setState(() => _isHovered = true),
            onExit: (_) => setState(() => _isHovered = false),
            child: GestureDetector(
              onTapDown: widget.onTap != null
                  ? (_) => setState(() => _isPressed = true)
                  : null,
              onTapUp: widget.onTap != null
                  ? (_) {
                      setState(() => _isPressed = false);
                      widget.onTap?.call();
                    }
                  : null,
              onTapCancel:
                  widget.onTap != null ? () => setState(() => _isPressed = false) : null,
              child: AnimatedContainer(
                duration: NeonDurations.normal,
                margin: widget.margin,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(widget.borderRadius),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      NeonColors.surfaceLight.withOpacity(_isHovered ? 0.9 : 0.8),
                      NeonColors.surfaceDark.withOpacity(_isHovered ? 0.95 : 0.85),
                    ],
                  ),
                  border: Border.all(
                    color: neonColor.withOpacity(_isHovered ? 0.6 : 0.3),
                    width: 1.5,
                  ),
                  boxShadow: widget.enableGlow
                      ? [
                          BoxShadow(
                            color: neonColor.withOpacity(glowValue),
                            blurRadius: _isHovered ? 20 : 10,
                            spreadRadius: _isHovered ? 2 : 0,
                          ),
                        ]
                      : null,
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(widget.borderRadius),
                  child: widget.enableGlassmorphism
                      ? BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
                          child: Padding(
                            padding: widget.padding ??
                                const EdgeInsets.all(NeonSpacing.md),
                            child: widget.child,
                          ),
                        )
                      : Padding(
                          padding: widget.padding ??
                              const EdgeInsets.all(NeonSpacing.md),
                          child: widget.child,
                        ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// A simplified neon-styled list tile for use in cards
class NeonListTile extends StatelessWidget {
  final Widget? leading;
  final String? title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final Color? neonColor;

  const NeonListTile({
    super.key,
    this.leading,
    this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.neonColor,
  });

  @override
  Widget build(BuildContext context) {
    final color = neonColor ?? NeonColors.cyan;

    return NeonCard(
      neonColor: color,
      onTap: onTap,
      padding: const EdgeInsets.symmetric(
        horizontal: NeonSpacing.md,
        vertical: NeonSpacing.sm,
      ),
      margin: const EdgeInsets.only(bottom: NeonSpacing.sm),
      child: Row(
        children: [
          if (leading != null) ...[
            leading!,
            const SizedBox(width: NeonSpacing.md),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (title != null)
                  Text(
                    title!,
                    style: const TextStyle(
                      fontFamily: 'Rajdhani',
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                      color: NeonColors.textPrimary,
                    ),
                  ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style: const TextStyle(
                      fontFamily: 'Rajdhani',
                      fontSize: 12,
                      color: NeonColors.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: NeonSpacing.md),
            trailing!,
          ],
        ],
      ),
    );
  }
}

/// A neon-styled divider with glow effect
class NeonDivider extends StatelessWidget {
  final Color? color;
  final double thickness;
  final double? indent;
  final double? endIndent;

  const NeonDivider({
    super.key,
    this.color,
    this.thickness = 1,
    this.indent,
    this.endIndent,
  });

  @override
  Widget build(BuildContext context) {
    final neonColor = color ?? NeonColors.cyan;

    return Container(
      height: thickness,
      margin: EdgeInsets.only(left: indent ?? 0, right: endIndent ?? 0),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Colors.transparent,
            neonColor.withOpacity(0.5),
            neonColor,
            neonColor.withOpacity(0.5),
            Colors.transparent,
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: neonColor.withOpacity(0.3),
            blurRadius: 5,
            spreadRadius: 1,
          ),
        ],
      ),
    );
  }
}

/// A neon-styled section header with animated underline
class NeonSectionHeader extends StatefulWidget {
  final String title;
  final Color? neonColor;
  final Widget? trailing;

  const NeonSectionHeader({
    super.key,
    required this.title,
    this.neonColor,
    this.trailing,
  });

  @override
  State<NeonSectionHeader> createState() => _NeonSectionHeaderState();
}

class _NeonSectionHeaderState extends State<NeonSectionHeader>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: NeonDurations.shimmer,
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final neonColor = widget.neonColor ?? NeonColors.cyan;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                widget.title.toUpperCase(),
                style: TextStyle(
                  fontFamily: 'Orbitron',
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 2,
                  color: neonColor,
                ),
              ),
            ),
            if (widget.trailing != null) widget.trailing!,
          ],
        ),
        const SizedBox(height: 8),
        AnimatedBuilder(
          animation: _controller,
          builder: (context, child) {
            return Container(
              height: 2,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  stops: [
                    0.0,
                    _controller.value - 0.2,
                    _controller.value,
                    _controller.value + 0.2,
                    1.0,
                  ].map((e) => e.clamp(0.0, 1.0)).toList(),
                  colors: [
                    neonColor.withOpacity(0.2),
                    neonColor.withOpacity(0.5),
                    neonColor,
                    neonColor.withOpacity(0.5),
                    neonColor.withOpacity(0.2),
                  ],
                ),
                borderRadius: BorderRadius.circular(1),
                boxShadow: [
                  BoxShadow(
                    color: neonColor.withOpacity(0.5),
                    blurRadius: 5,
                  ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}
