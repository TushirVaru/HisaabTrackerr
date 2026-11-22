import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/app_colors.dart';

enum AppButtonVariant { primary, secondary, outline, danger, text }

/// Master reusable Neon button widget (Part 2A)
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
    Color bgColor;
    Color fgColor;
    Color borderColor;
    List<BoxShadow>? shadows;

    switch (variant) {
      case AppButtonVariant.primary:
        bgColor = AppColors.accentFill;
        fgColor = AppColors.accent;
        borderColor = AppColors.accent;
        shadows = AppColors.neonGlow(color: AppColors.accent, blur: 10, alpha: 0.3);
        break;
      case AppButtonVariant.secondary:
        bgColor = AppColors.surfaceElevated;
        fgColor = AppColors.textPrimary;
        borderColor = AppColors.accentLine;
        shadows = null;
        break;
      case AppButtonVariant.outline:
        bgColor = Colors.transparent;
        fgColor = AppColors.accent;
        borderColor = AppColors.accent;
        shadows = null;
        break;
      case AppButtonVariant.danger:
        bgColor = AppColors.expense.withOpacity(0.15);
        fgColor = AppColors.expense;
        borderColor = AppColors.expense;
        shadows = AppColors.neonGlow(color: AppColors.expense, blur: 10, alpha: 0.25);
        break;
      case AppButtonVariant.text:
        bgColor = Colors.transparent;
        fgColor = AppColors.accent;
        borderColor = Colors.transparent;
        shadows = null;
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
            duration: const Duration(milliseconds: 150),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: isInteractive ? bgColor : bgColor.withOpacity(0.5),
              borderRadius: BorderRadius.circular(AppColors.radiusInput),
              border: Border.all(
                color: isInteractive ? borderColor : borderColor.withOpacity(0.4),
                width: borderColor == Colors.transparent ? 0 : 1,
              ),
              boxShadow: isInteractive ? shadows : null,
            ),
            child: Center(
              child: isLoading
                  ? SizedBox(
                      width: 20,
                      height: 20,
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
                          style: GoogleFonts.orbitron(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.8,
                            color: isInteractive ? fgColor : fgColor.withOpacity(0.5),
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
