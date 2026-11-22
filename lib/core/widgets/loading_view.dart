import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

/// Master neon loading spinner (Part 3.3)
class LoadingView extends StatelessWidget {
  final String? message;

  const LoadingView({super.key, this.message});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 48,
            height: 48,
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.bar,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.accentLine, width: 1),
              boxShadow: AppColors.neonGlow(color: AppColors.accent, blur: 12, alpha: 0.2),
            ),
            child: const CircularProgressIndicator(
              strokeWidth: 2.5,
              valueColor: AlwaysStoppedAnimation<Color>(AppColors.accent),
            ),
          ),
          if (message != null) ...[
            const SizedBox(height: 16),
            Text(
              message!,
              style: const TextStyle(
                fontFamily: 'Orbitron',
                fontSize: 12,
                color: AppColors.textSecondary,
                letterSpacing: 0.6,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
