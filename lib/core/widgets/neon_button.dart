import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../theme/futuristic_theme.dart';

/// A futuristic neon-styled button with glow effects
class NeonButton extends StatefulWidget {
  final String text;
  final VoidCallback? onPressed;
  final Color neonColor;
  final IconData? icon;
  final bool isLoading;
  final bool isOutlined;
  final double width;
  final double height;

  const NeonButton({
    super.key,
    required this.text,
    this.onPressed,
    this.neonColor = NeonColors.cyan,
    this.icon,
    this.isLoading = false,
    this.isOutlined = false,
    this.width = double.infinity,
    this.height = 52,
  });

  @override
  State<NeonButton> createState() => _NeonButtonState();
}

class _NeonButtonState extends State<NeonButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _glowController;
  bool _isPressed = false;
  bool _isHovered = false;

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
    final isDisabled = widget.onPressed == null || widget.isLoading;

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        onTapDown: (_) => setState(() => _isPressed = true),
        onTapUp: (_) => setState(() => _isPressed = false),
        onTapCancel: () => setState(() => _isPressed = false),
        onTap: isDisabled ? null : widget.onPressed,
        child: AnimatedBuilder(
          animation: _glowController,
          builder: (context, child) {
            final glowIntensity =
                _isPressed ? 1.0 : (_isHovered ? 0.8 : 0.5 + _glowController.value * 0.3);

            return Transform.scale(
              scale: _isPressed ? 0.95 : 1.0,
              child: AnimatedContainer(
                duration: NeonDurations.fast,
                width: widget.width,
                height: widget.height,
                decoration: BoxDecoration(
                  gradient: widget.isOutlined
                      ? null
                      : LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            widget.neonColor.withOpacity(0.15),
                            widget.neonColor.withOpacity(0.05),
                          ],
                        ),
                  borderRadius: BorderRadius.circular(NeonSpacing.buttonRadius),
                  border: Border.all(
                    color: widget.neonColor.withOpacity(isDisabled ? 0.3 : 1.0),
                    width: 1.5,
                  ),
                  boxShadow: isDisabled
                      ? null
                      : [
                          BoxShadow(
                            color: widget.neonColor.withOpacity(glowIntensity * 0.6),
                            blurRadius: 15,
                            spreadRadius: _isPressed ? -2 : 0,
                          ),
                          BoxShadow(
                            color: widget.neonColor.withOpacity(glowIntensity * 0.3),
                            blurRadius: 30,
                            spreadRadius: 2,
                          ),
                        ],
                ),
                child: Material(
                  color: Colors.transparent,
                  child: Center(
                    child: widget.isLoading
                        ? _buildNeonSpinner()
                        : Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              if (widget.icon != null) ...[
                                Icon(
                                  widget.icon,
                                  color: widget.neonColor,
                                  size: 20,
                                ),
                                const SizedBox(width: NeonSpacing.sm),
                              ],
                              Text(
                                widget.text,
                                style: TextStyle(
                                  fontFamily: 'Orbitron',
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                  letterSpacing: 1,
                                  color: widget.neonColor,
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildNeonSpinner() {
    return SizedBox(
      width: 20,
      height: 20,
      child: CircularProgressIndicator(
        strokeWidth: 2,
        valueColor: AlwaysStoppedAnimation<Color>(widget.neonColor),
      ),
    )
        .animate(onPlay: (controller) => controller.repeat())
        .rotate(duration: const Duration(milliseconds: 1000));
  }
}

/// A smaller neon icon button for toolbars and compact spaces
class NeonIconButton extends StatefulWidget {
  final IconData icon;
  final VoidCallback? onPressed;
  final Color neonColor;
  final String? tooltip;
  final double size;

  const NeonIconButton({
    super.key,
    required this.icon,
    this.onPressed,
    this.neonColor = NeonColors.cyan,
    this.tooltip,
    this.size = 44,
  });

  @override
  State<NeonIconButton> createState() => _NeonIconButtonState();
}

class _NeonIconButtonState extends State<NeonIconButton> {
  bool _isPressed = false;
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: widget.tooltip ?? '',
      child: MouseRegion(
        onEnter: (_) => setState(() => _isHovered = true),
        onExit: (_) => setState(() => _isHovered = false),
        child: GestureDetector(
          onTapDown: (_) => setState(() => _isPressed = true),
          onTapUp: (_) => setState(() => _isPressed = false),
          onTapCancel: () => setState(() => _isPressed = false),
          onTap: widget.onPressed,
          child: AnimatedContainer(
            duration: NeonDurations.fast,
            width: widget.size,
            height: widget.size,
            decoration: BoxDecoration(
              color: _isHovered
                  ? widget.neonColor.withOpacity(0.1)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(NeonSpacing.iconRadius),
              border: Border.all(
                color: _isHovered
                    ? widget.neonColor.withOpacity(0.5)
                    : Colors.transparent,
                width: 1,
              ),
              boxShadow: _isHovered
                  ? [
                      BoxShadow(
                        color: widget.neonColor.withOpacity(0.3),
                        blurRadius: 10,
                      ),
                    ]
                  : null,
            ),
            child: Transform.scale(
              scale: _isPressed ? 0.9 : 1.0,
              child: Icon(
                widget.icon,
                color: widget.neonColor,
                size: widget.size * 0.5,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
