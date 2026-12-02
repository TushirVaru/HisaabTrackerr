import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/app_colors.dart';

/// Visual style variants supported by [AppButton].
enum AppButtonVariant { primary, secondary, outline, danger, text }

/// Clean, tactile fintech button widget.
class AppButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;
  final bool isLoading;
  final IconData? icon;
  final double? width;
  final double height;

  const AppButton({
    super.key,
    required this.label,
    this.onPressed,
    this.variant = AppButtonVariant.primary,
    this.isLoading = false,
    this.icon,
    this.width,
    this.height = 48.0,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    Color bgColor;
    Color fgColor;
    Color borderColor;

    switch (variant) {
      case AppButtonVariant.primary:
        bgColor = p.accent;
        fgColor = Colors.white;
        borderColor = p.accent;
        break;
      case AppButtonVariant.secondary:
        bgColor = p.surfaceElevated;
        fgColor = p.textPrimary;
        borderColor = p.border;
        break;
      case AppButtonVariant.outline:
        bgColor = Colors.transparent;
        fgColor = p.textPrimary;
        borderColor = p.border;
        break;
      case AppButtonVariant.danger:
        bgColor = p.expenseSoft;
        fgColor = p.expense;
        borderColor = p.expense.withValues(alpha: 0.35);
        break;
      case AppButtonVariant.text:
        bgColor = Colors.transparent;
        fgColor = p.accent;
        borderColor = Colors.transparent;
        break;
    }

    final isInteractive = onPressed != null && !isLoading;

    return SizedBox(
      width: width,
      height: height,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: isInteractive ? onPressed : null,
          borderRadius: BorderRadius.circular(AppColors.radiusInput),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: isInteractive ? bgColor : bgColor.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(AppColors.radiusInput),
              border: borderColor == Colors.transparent
                  ? null
                  : Border.all(
                      color: isInteractive ? borderColor : borderColor.withValues(alpha: 0.4),
                      width: 1,
                    ),
            ),
            child: Center(
              child: isLoading
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(fgColor),
                      ),
                    )
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (icon != null) ...[
                          Icon(icon, size: 18, color: fgColor),
                          const SizedBox(width: 8),
                        ],
                        Text(
                          label,
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: isInteractive ? fgColor : fgColor.withValues(alpha: 0.5),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
