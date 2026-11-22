import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_button.dart';

/// Inline authentication placeholder shown inside Split and Party when logged out (Part 3.2).
/// Keeps both bottom navigation bars visible so users can freely navigate back to Hisaab.
class InlineAuthView extends StatelessWidget {
  final String moduleName;
  final String description;

  const InlineAuthView({
    super.key,
    required this.moduleName,
    required this.description,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: AppColors.surfaceElevated,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.accentLine, width: 1),
                boxShadow: AppColors.neonGlow(color: AppColors.accent, blur: 14, alpha: 0.2),
              ),
              child: const Icon(
                Icons.lock_outline_rounded,
                size: 40,
                color: AppColors.accent,
              ),
            ),
            const SizedBox(height: 24),
            Text(
              '$moduleName REQUIRES SIGN IN',
              textAlign: TextAlign.center,
              style: GoogleFonts.orbitron(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              description,
              textAlign: TextAlign.center,
              style: GoogleFonts.rajdhani(
                fontSize: 14,
                color: AppColors.textSecondary,
                letterSpacing: 0.3,
              ),
            ),
            const SizedBox(height: 28),
            AppButton(
              label: 'SIGN IN',
              icon: Icons.login_rounded,
              onPressed: () => context.push('/login'),
              width: 180,
            ),
            const SizedBox(height: 12),
            AppButton(
              label: 'CREATE ACCOUNT',
              variant: AppButtonVariant.outline,
              icon: Icons.person_add_outlined,
              onPressed: () => context.push('/signup'),
              width: 180,
            ),
          ],
        ),
      ),
    );
  }
}
