import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/app_colors.dart';

enum BadgeVariant { neutral, income, expense, warning, info }

/// Chip/Badge component with rounded-rect pill styling (Part 2A.6)
class BadgeChip extends StatelessWidget {
  final String label;
  final IconData? icon;
  final BadgeVariant variant;
  final VoidCallback? onTap;

  const BadgeChip({
    super.key,
    required this.label,
    this.icon,
    this.variant = BadgeVariant.neutral,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    Color bg;
    Color fg;
    Color border;

    switch (variant) {
      case BadgeVariant.neutral:
        bg = AppColors.accentFill;
        fg = AppColors.accent;
        border = AppColors.accentBorderSel;
        break;
      case BadgeVariant.income:
        bg = AppColors.income.withOpacity(0.12);
        fg = AppColors.income;
        border = AppColors.income.withOpacity(0.4);
        break;
      case BadgeVariant.expense:
        bg = AppColors.expense.withOpacity(0.12);
        fg = AppColors.expense;
        border = AppColors.expense.withOpacity(0.4);
        break;
      case BadgeVariant.warning:
        bg = AppColors.warning.withOpacity(0.12);
        fg = AppColors.warning;
        border = AppColors.warning.withOpacity(0.4);
        break;
      case BadgeVariant.info:
        bg = AppColors.partyIpo.withOpacity(0.12);
        fg = AppColors.partyIpo;
        border = AppColors.partyIpo.withOpacity(0.4);
        break;
    }

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(AppColors.radiusNavPill),
          border: Border.all(color: border, width: 1),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 12, color: fg),
              const SizedBox(width: 4),
            ],
            Text(
              label,
              style: GoogleFonts.orbitron(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: fg,
                letterSpacing: 0.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
