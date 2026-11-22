import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/app_colors.dart';
import 'app_button.dart';

/// Master Error View widget for handling failed async states (Part 3.3)
class ErrorView extends StatelessWidget {
  final String message;
  final VoidCallback? onRetry;

  const ErrorView({
    super.key,
    required this.message,
    this.onRetry,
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
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: AppColors.expense.withOpacity(0.12),
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.expense.withOpacity(0.4), width: 1),
              ),
              child: const Icon(
                Icons.error_outline_rounded,
                size: 38,
                color: AppColors.expense,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'SOMETHING WENT WRONG',
              style: GoogleFonts.orbitron(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
                letterSpacing: 0.6,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: GoogleFonts.rajdhani(
                fontSize: 14,
                color: AppColors.textSecondary,
              ),
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 20),
              AppButton(
                label: 'RETRY',
                icon: Icons.refresh_rounded,
                onPressed: onRetry,
                width: 130,
                height: 42,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
