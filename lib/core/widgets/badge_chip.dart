import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/app_colors.dart';

/// Semantic color variants supported by [BadgeChip].
enum BadgeVariant { neutral, income, expense, warning, info }

/// Minimalist status pill badge.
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
    final p = context.palette;
    Color bg;
    Color fg;

    switch (variant) {
      case BadgeVariant.neutral:
        bg = p.accentSoft;
        fg = p.accent;
        break;
      case BadgeVariant.income:
        bg = p.incomeSoft;
        fg = p.income;
        break;
      case BadgeVariant.expense:
        bg = p.expenseSoft;
        fg = p.expense;
        break;
      case BadgeVariant.warning:
        bg = p.warningSoft;
        fg = p.warning;
        break;
      case BadgeVariant.info:
        bg = p.partyIpo.withValues(alpha: 0.12);
        fg = p.partyIpo;
        break;
    }

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(20),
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
              style: GoogleFonts.inter(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: fg,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
