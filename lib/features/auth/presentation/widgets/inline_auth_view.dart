import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_button.dart';

/// Clean inline authentication prompt shown inside Split and Party when signed out.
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
    final p = context.palette;

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 68,
              height: 68,
              decoration: BoxDecoration(
                color: p.surface,
                shape: BoxShape.circle,
                border: Border.all(color: p.border, width: 1),
              ),
              child: Icon(
                Icons.lock_outline_rounded,
                size: 30,
                color: p.accent,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Sign in to use $moduleName',
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: p.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              description,
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                fontSize: 13,
                color: p.textSecondary,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 24),
            AppButton(
              label: 'Sign in',
              icon: Icons.login_rounded,
              onPressed: () => context.push('/login'),
              width: 200,
            ),
            const SizedBox(height: 10),
            AppButton(
              label: 'Create account',
              variant: AppButtonVariant.outline,
              icon: Icons.person_add_outlined,
              onPressed: () => context.push('/signup'),
              width: 200,
            ),
          ],
        ),
      ),
    );
  }
}
