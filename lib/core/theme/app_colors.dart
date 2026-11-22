import 'package:flutter/material.dart';

/// Master cyberpunk / neon HUD design system tokens (Part 2A.1)
class AppColors {
  AppColors._();

  // Screen background & bars
  static const Color bg = Color(0xFF0B0A0F);
  static const Color bar = Color(0xFF0F131C);
  static const Color surfaceElevated = Color(0xFF141A24);

  // Neon cyan accent tokens
  static const Color accent = Color(0xFF00F0F0);
  static const Color accentFill = Color(0xFF003744);
  static const Color accentLine = Color(0xFF174046);
  static const Color accentBorderSel = Color(0x7300F0F0); // ~45% alpha (approx #1E777B)
  static const Color fabFill = Color(0xFF02AAAB);

  // Typography tokens
  static const Color textPrimary = Color(0xFFF1EFFC);
  static const Color textSecondary = Color(0xFF9C9BA0);
  static const Color iconIdle = Color(0xFF565865);
  static const Color emptyIcon = Color(0xFFE0E0E0);

  // Semantic tokens (derived)
  static const Color income = Color(0xFF19F58B);
  static const Color expense = Color(0xFFFF4D6D);
  static const Color warning = Color(0xFFFFC857);

  // Party module accents
  static const Color partyBirthday = Color(0xFFFF5CA8);
  static const Color partyIpo = Color(0xFF38BDF8);
  static const Color partySpecial = Color(0xFFFFC857);

  // Compatibility aliases
  static const Color primary = accent;
  static const Color primaryLight = accent;
  static const Color primaryDark = Color(0xFF003744);
  static const Color secondary = income;
  static const Color error = expense;
  static const Color info = partyIpo;
  static const Color text = textPrimary;
  static const Color textMuted = iconIdle;
  static const Color surface = bar;
  static const Color surfaceLight = surfaceElevated;
  static const Color background = bg;
  static const Color border = accentLine;
  static const Color success = income;

  // Split & Party color aliases
  static const Color splitYouAreOwed = income;
  static const Color splitYouOwe = expense;
  static const Color partyIPO = partyIpo;
  static const Color card = surfaceElevated;
  static const Color inputBg = bg;

  // Analysis & report chart palette
  static const List<Color> chartPalette = [
    Color(0xFF00F0F0),
    Color(0xFFFF4DD2),
    Color(0xFFB6FF3B),
    Color(0xFFFFC857),
    Color(0xFF9B6BFF),
    Color(0xFF38BDF8),
  ];

  // Radii
  static const double radiusCard = 16.0;
  static const double radiusDialog = 20.0;
  static const double radiusNavPill = 16.0;
  static const double radiusFab = 14.0;
  static const double radiusInput = 12.0;

  // Glow shadows
  static List<BoxShadow> neonGlow({Color color = accent, double blur = 14.0, double alpha = 0.35}) {
    return [
      BoxShadow(
        color: color.withOpacity(alpha),
        blurRadius: blur,
        spreadRadius: 1.0,
      ),
    ];
  }
}

/// Layout spacing tokens
class AppSpacing {
  AppSpacing._();
  static const double xs = 4.0;
  static const double sm = 8.0;
  static const double md = 16.0;
  static const double lg = 24.0;
  static const double xl = 32.0;
}

/// Shape radius tokens
class AppRadii {
  AppRadii._();
  static const double card = AppColors.radiusCard;
  static const double dialog = AppColors.radiusDialog;
  static const double pill = AppColors.radiusNavPill;
  static const double fab = AppColors.radiusFab;
  static const double button = AppColors.radiusFab;
  static const double input = AppColors.radiusInput;
  static const double chip = 8.0;
}
