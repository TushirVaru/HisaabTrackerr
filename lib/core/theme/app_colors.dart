import 'package:flutter/material.dart';

/// Swiss-Editorial Fintech color palette (Warm Alabaster Light & Warm Charcoal Dark).
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  final Color bg;
  final Color surface;
  final Color surfaceElevated;
  final Color border;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color accent;
  final Color accentSoft;
  final Color income;
  final Color incomeSoft;
  final Color expense;
  final Color expenseSoft;
  final Color warning;
  final Color warningSoft;
  final Color partyBirthday;
  final Color partyIpo;
  final Color partySpecial;

  const AppPalette({
    required this.bg,
    required this.surface,
    required this.surfaceElevated,
    required this.border,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.accent,
    required this.accentSoft,
    required this.income,
    required this.incomeSoft,
    required this.expense,
    required this.expenseSoft,
    required this.warning,
    required this.warningSoft,
    required this.partyBirthday,
    required this.partyIpo,
    required this.partySpecial,
  });

  static const AppPalette dark = AppPalette(
    bg: Color(0xFF0E0F11),
    surface: Color(0xFF17181C),
    surfaceElevated: Color(0xFF1F2127),
    border: Color(0xFF262830),
    textPrimary: Color(0xFFF5F4F0),
    textSecondary: Color(0xFF9A9AA2),
    textMuted: Color(0xFF63646C),
    accent: Color(0xFF34D399),
    accentSoft: Color(0x1A34D399),
    income: Color(0xFF34D399),
    incomeSoft: Color(0x1A34D399),
    expense: Color(0xFFFB7185),
    expenseSoft: Color(0x1AFB7185),
    warning: Color(0xFFFBBF24),
    warningSoft: Color(0x1AFBBF24),
    partyBirthday: Color(0xFF34D399),
    partyIpo: Color(0xFF34D399),
    partySpecial: Color(0xFF34D399),
  );

  static const AppPalette light = AppPalette(
    bg: Color(0xFFFAF9F6),
    surface: Color(0xFFFFFFFF),
    surfaceElevated: Color(0xFFF2F0EB),
    border: Color(0xFFE7E4DC),
    textPrimary: Color(0xFF141517),
    textSecondary: Color(0xFF5C5F66),
    textMuted: Color(0xFF9C9EA4),
    accent: Color(0xFF0D6E4F),
    accentSoft: Color(0x140D6E4F),
    income: Color(0xFF0D6E4F),
    incomeSoft: Color(0x140D6E4F),
    expense: Color(0xFFC84B31),
    expenseSoft: Color(0x14C84B31),
    warning: Color(0xFFB45309),
    warningSoft: Color(0x14B45309),
    partyBirthday: Color(0xFFBE185D),
    partyIpo: Color(0xFF1D4ED8),
    partySpecial: Color(0xFFB45309),
  );

  @override
  AppPalette copyWith({
    Color? bg,
    Color? surface,
    Color? surfaceElevated,
    Color? border,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? accent,
    Color? accentSoft,
    Color? income,
    Color? incomeSoft,
    Color? expense,
    Color? expenseSoft,
    Color? warning,
    Color? warningSoft,
    Color? partyBirthday,
    Color? partyIpo,
    Color? partySpecial,
  }) {
    return AppPalette(
      bg: bg ?? this.bg,
      surface: surface ?? this.surface,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      border: border ?? this.border,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      accent: accent ?? this.accent,
      accentSoft: accentSoft ?? this.accentSoft,
      income: income ?? this.income,
      incomeSoft: incomeSoft ?? this.incomeSoft,
      expense: expense ?? this.expense,
      expenseSoft: expenseSoft ?? this.expenseSoft,
      warning: warning ?? this.warning,
      warningSoft: warningSoft ?? this.warningSoft,
      partyBirthday: partyBirthday ?? this.partyBirthday,
      partyIpo: partyIpo ?? this.partyIpo,
      partySpecial: partySpecial ?? this.partySpecial,
    );
  }

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
      bg: Color.lerp(bg, other.bg, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceElevated: Color.lerp(surfaceElevated, other.surfaceElevated, t)!,
      border: Color.lerp(border, other.border, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentSoft: Color.lerp(accentSoft, other.accentSoft, t)!,
      income: Color.lerp(income, other.income, t)!,
      incomeSoft: Color.lerp(incomeSoft, other.incomeSoft, t)!,
      expense: Color.lerp(expense, other.expense, t)!,
      expenseSoft: Color.lerp(expenseSoft, other.expenseSoft, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      warningSoft: Color.lerp(warningSoft, other.warningSoft, t)!,
      partyBirthday: Color.lerp(partyBirthday, other.partyBirthday, t)!,
      partyIpo: Color.lerp(partyIpo, other.partyIpo, t)!,
      partySpecial: Color.lerp(partySpecial, other.partySpecial, t)!,
    );
  }
}

extension AppPaletteContext on BuildContext {
  AppPalette get palette =>
      Theme.of(this).extension<AppPalette>() ??
      (Theme.of(this).brightness == Brightness.dark ? AppPalette.dark : AppPalette.light);
}

/// Static token references (warm charcoal defaults + compatibility aliases).
class AppColors {
  AppColors._();

  static const Color bg = Color(0xFF0E0F11);
  static const Color bar = Color(0xFF17181C);
  static const Color surfaceElevated = Color(0xFF1F2127);

  static const Color accent = Color(0xFF34D399);
  static const Color accentFill = Color(0x1A34D399);
  static const Color accentLine = Color(0xFF262830);
  static const Color accentBorderSel = Color(0x6634D399);
  static const Color fabFill = Color(0xFF34D399);

  static const Color textPrimary = Color(0xFFF5F4F0);
  static const Color textSecondary = Color(0xFF9A9AA2);
  static const Color iconIdle = Color(0xFF63646C);
  static const Color emptyIcon = Color(0xFF9A9AA2);

  static const Color income = Color(0xFF34D399);
  static const Color expense = Color(0xFFFB7185);
  static const Color warning = Color(0xFFFBBF24);

  static const Color partyBirthday = Color(0xFFF472B6);
  static const Color partyIpo = Color(0xFF60A5FA);
  static const Color partySpecial = Color(0xFFFBBF24);

  // Compatibility aliases
  static const Color primary = accent;
  static const Color primaryLight = accent;
  static const Color primaryDark = Color(0xFF0D6E4F);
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

  static const Color splitYouAreOwed = income;
  static const Color splitYouOwe = expense;
  static const Color partyIPO = partyIpo;
  static const Color card = surfaceElevated;
  static const Color inputBg = bg;

  static const List<Color> chartPalette = [
    Color(0xFF0D6E4F),
    Color(0xFFC84B31),
    Color(0xFF1D4ED8),
    Color(0xFFD97706),
    Color(0xFF7C3AED),
    Color(0xFF0891B2),
  ];

  static const double radiusCard = 16.0;
  static const double radiusDialog = 20.0;
  static const double radiusNavPill = 12.0;
  static const double radiusFab = 16.0;
  static const double radiusInput = 12.0;

  static List<BoxShadow> neonGlow({Color color = accent, double blur = 8.0, double alpha = 0.06}) {
    return [
      BoxShadow(
        color: Colors.black.withValues(alpha: alpha),
        blurRadius: blur,
        offset: const Offset(0, 2),
      ),
    ];
  }
}

class AppSpacing {
  AppSpacing._();
  static const double xs = 4.0;
  static const double sm = 8.0;
  static const double md = 16.0;
  static const double lg = 24.0;
  static const double xl = 32.0;
}

class AppRadii {
  AppRadii._();
  static const double card = AppColors.radiusCard;
  static const double dialog = AppColors.radiusDialog;
  static const double pill = AppColors.radiusNavPill;
  static const double fab = AppColors.radiusFab;
  static const double button = 12.0;
  static const double input = AppColors.radiusInput;
  static const double chip = 8.0;
}
