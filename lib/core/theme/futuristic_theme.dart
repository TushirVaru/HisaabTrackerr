import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Futuristic neon color palette
class NeonColors {
  // Primary neon colors
  static const Color cyan = Color(0xFF00FFFF);
  static const Color magenta = Color(0xFFFF00FF);
  static const Color purple = Color(0xFF8B5CF6);
  static const Color electricBlue = Color(0xFF00B4FF);
  static const Color limeGreen = Color(0xFF39FF14);

  // Background & Surface
  static const Color background = Color(0xFF0A0A0F);
  static const Color surfaceDark = Color(0xFF12121A);
  static const Color surfaceLight = Color(0xFF1A1A24);
  static const Color border = Color(0xFF2A2A3A);

  // Glow variants (slightly different for variety)
  static const Color cyanGlow = Color(0xFF00E5FF);
  static const Color magentaGlow = Color(0xFFE040FB);
  static const Color purpleGlow = Color(0xFF7C3AED);

  // Status colors
  static const Color success = Color(0xFF00FF88);
  static const Color warning = Color(0xFFFFD700);
  static const Color error = Color(0xFFFF3366);
  static const Color info = Color(0xFF00B4FF);

  // Text colors
  static const Color textPrimary = Color(0xFFF0F0FF);
  static const Color textSecondary = Color(0xFF8888AA);
  static const Color textMuted = Color(0xFF555566);
}

/// Neon glow effect configurations
class NeonGlow {
  final Color color;
  final double blurRadius;
  final double spreadRadius;
  final Offset offset;

  const NeonGlow({
    required this.color,
    this.blurRadius = 20.0,
    this.spreadRadius = 0.0,
    this.offset = Offset.zero,
  });

  /// Preset glows
  static const NeonGlow cyan = NeonGlow(color: NeonColors.cyan);
  static const NeonGlow magenta = NeonGlow(color: NeonColors.magenta);
  static const NeonGlow purple = NeonGlow(color: NeonColors.purple);
  static const NeonGlow electricBlue = NeonGlow(color: NeonColors.electricBlue);
  static const NeonGlow limeGreen = NeonGlow(color: NeonColors.limeGreen);

  List<BoxShadow> toBoxShadows({double opacity = 0.6}) {
    return [
      BoxShadow(
        color: color.withOpacity(opacity),
        blurRadius: blurRadius,
        spreadRadius: spreadRadius,
        offset: offset,
      ),
      BoxShadow(
        color: color.withOpacity(opacity * 0.5),
        blurRadius: blurRadius * 1.5,
        spreadRadius: spreadRadius,
        offset: offset,
      ),
    ];
  }
}

/// Futuristic gradient definitions
class NeonGradients {
  static const LinearGradient primaryGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      NeonColors.cyan,
      NeonColors.purple,
    ],
  );

  static const LinearGradient secondaryGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      NeonColors.magenta,
      NeonColors.electricBlue,
    ],
  );

  static const LinearGradient successGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      NeonColors.limeGreen,
      NeonColors.cyan,
    ],
  );

  static const LinearGradient backgroundGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      NeonColors.background,
      Color(0xFF0D0D14),
    ],
  );

  static const LinearGradient cardGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFF1A1A24),
      Color(0xFF12121A),
    ],
  );
}

/// Animation durations for consistent timing
class NeonDurations {
  static const Duration instant = Duration(milliseconds: 100);
  static const Duration fast = Duration(milliseconds: 200);
  static const Duration normal = Duration(milliseconds: 300);
  static const Duration slow = Duration(milliseconds: 500);
  static const Duration verySlow = Duration(milliseconds: 800);
  static const Duration pulse = Duration(milliseconds: 1500);
  static const Duration shimmer = Duration(milliseconds: 2000);
}

/// Animation curves for smooth motion
class NeonCurves {
  static const Curve smooth = Curves.easeInOutCubic;
  static const Curve bounce = Curves.elasticOut;
  static const Curve slide = Curves.easeOutCubic;
  static const Curve glow = Curves.easeInOutSine;
}

/// Spacing and sizing constants
class NeonSpacing {
  static const double xs = 4.0;
  static const double sm = 8.0;
  static const double md = 16.0;
  static const double lg = 24.0;
  static const double xl = 32.0;
  static const double xxl = 48.0;

  static const double cardRadius = 16.0;
  static const double buttonRadius = 12.0;
  static const double dialogRadius = 24.0;
  static const double iconRadius = 8.0;
}

/// Futuristic theme configuration
class FuturisticTheme {
  FuturisticTheme._();

  static ThemeData get darkTheme {
    final base = ThemeData.dark(useMaterial3: true);

    return base.copyWith(
      colorScheme: ColorScheme.dark(
        primary: NeonColors.cyan,
        secondary: NeonColors.magenta,
        tertiary: NeonColors.purple,
        error: NeonColors.error,
        surface: NeonColors.surfaceDark,
        onSurface: NeonColors.textPrimary,
        onSurfaceVariant: NeonColors.textSecondary,
      ),
      scaffoldBackgroundColor: NeonColors.background,

      // Text theme with futuristic fonts
      textTheme: GoogleFonts.orbitronTextTheme(
        base.textTheme.copyWith(
          displayLarge: GoogleFonts.orbitron(
            fontSize: 57,
            fontWeight: FontWeight.w700,
            color: NeonColors.textPrimary,
            letterSpacing: 2,
          ),
          displayMedium: GoogleFonts.orbitron(
            fontSize: 45,
            fontWeight: FontWeight.w700,
            color: NeonColors.textPrimary,
            letterSpacing: 1.5,
          ),
          displaySmall: GoogleFonts.orbitron(
            fontSize: 36,
            fontWeight: FontWeight.w600,
            color: NeonColors.textPrimary,
            letterSpacing: 1,
          ),
          headlineLarge: GoogleFonts.orbitron(
            fontSize: 32,
            fontWeight: FontWeight.w600,
            color: NeonColors.textPrimary,
            letterSpacing: 1,
          ),
          headlineMedium: GoogleFonts.orbitron(
            fontSize: 28,
            fontWeight: FontWeight.w600,
            color: NeonColors.textPrimary,
          ),
          headlineSmall: GoogleFonts.orbitron(
            fontSize: 24,
            fontWeight: FontWeight.w500,
            color: NeonColors.textPrimary,
          ),
          titleLarge: GoogleFonts.rajdhani(
            fontSize: 22,
            fontWeight: FontWeight.w600,
            color: NeonColors.textPrimary,
            letterSpacing: 0.5,
          ),
          titleMedium: GoogleFonts.rajdhani(
            fontSize: 18,
            fontWeight: FontWeight.w500,
            color: NeonColors.textPrimary,
            letterSpacing: 0.3,
          ),
          titleSmall: GoogleFonts.rajdhani(
            fontSize: 16,
            fontWeight: FontWeight.w500,
            color: NeonColors.textSecondary,
          ),
          bodyLarge: GoogleFonts.rajdhani(
            fontSize: 16,
            fontWeight: FontWeight.w400,
            color: NeonColors.textPrimary,
          ),
          bodyMedium: GoogleFonts.rajdhani(
            fontSize: 14,
            fontWeight: FontWeight.w400,
            color: NeonColors.textPrimary,
          ),
          bodySmall: GoogleFonts.rajdhani(
            fontSize: 12,
            fontWeight: FontWeight.w400,
            color: NeonColors.textSecondary,
          ),
          labelLarge: GoogleFonts.orbitron(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: NeonColors.textPrimary,
            letterSpacing: 1,
          ),
          labelMedium: GoogleFonts.orbitron(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: NeonColors.textSecondary,
            letterSpacing: 0.8,
          ),
          labelSmall: GoogleFonts.orbitron(
            fontSize: 10,
            fontWeight: FontWeight.w500,
            color: NeonColors.textMuted,
            letterSpacing: 0.6,
          ),
        ),
      ),

      // Card theme with glassmorphism
      cardTheme: CardThemeData(
        color: NeonColors.surfaceLight.withOpacity(0.8),
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(NeonSpacing.cardRadius),
          side: BorderSide(
            color: NeonColors.cyan.withOpacity(0.2),
            width: 1,
          ),
        ),
      ),

      // Dialog theme
      dialogTheme: DialogThemeData(
        backgroundColor: NeonColors.surfaceDark,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(NeonSpacing.dialogRadius),
          side: BorderSide(
            color: NeonColors.purple.withOpacity(0.3),
            width: 1,
          ),
        ),
      ),

      // AppBar theme
      appBarTheme: AppBarTheme(
        backgroundColor: NeonColors.background.withOpacity(0.9),
        foregroundColor: NeonColors.textPrimary,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: GoogleFonts.orbitron(
          fontSize: 20,
          fontWeight: FontWeight.w600,
          color: NeonColors.textPrimary,
          letterSpacing: 1,
        ),
        iconTheme: const IconThemeData(
          color: NeonColors.cyan,
        ),
      ),

      // Bottom navigation bar theme
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: NeonColors.surfaceDark.withOpacity(0.95),
        selectedItemColor: NeonColors.cyan,
        unselectedItemColor: NeonColors.textMuted,
        type: BottomNavigationBarType.fixed,
        elevation: 0,
        selectedLabelStyle: GoogleFonts.orbitron(
          fontSize: 10,
          fontWeight: FontWeight.w500,
          letterSpacing: 0.5,
        ),
        unselectedLabelStyle: GoogleFonts.orbitron(
          fontSize: 10,
          fontWeight: FontWeight.w400,
        ),
      ),

      // Navigation bar theme (Material 3)
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: NeonColors.surfaceDark.withOpacity(0.95),
        indicatorColor: NeonColors.cyan.withOpacity(0.15),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return GoogleFonts.orbitron(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: NeonColors.cyan,
              letterSpacing: 0.5,
            );
          }
          return GoogleFonts.orbitron(
            fontSize: 12,
            fontWeight: FontWeight.w400,
            color: NeonColors.textMuted,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const IconThemeData(color: NeonColors.cyan);
          }
          return const IconThemeData(color: NeonColors.textMuted);
        }),
      ),

      // Floating action button theme
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: NeonColors.cyan.withOpacity(0.1),
        foregroundColor: NeonColors.cyan,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(NeonSpacing.buttonRadius),
          side: const BorderSide(
            color: NeonColors.cyan,
            width: 2,
          ),
        ),
      ),

      // Input decoration theme
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: NeonColors.surfaceLight.withOpacity(0.5),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(NeonSpacing.buttonRadius),
          borderSide: const BorderSide(color: NeonColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(NeonSpacing.buttonRadius),
          borderSide: BorderSide(color: NeonColors.border.withOpacity(0.5)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(NeonSpacing.buttonRadius),
          borderSide: const BorderSide(color: NeonColors.cyan, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(NeonSpacing.buttonRadius),
          borderSide: const BorderSide(color: NeonColors.error),
        ),
        labelStyle: GoogleFonts.rajdhani(
          color: NeonColors.textSecondary,
          fontSize: 14,
        ),
        hintStyle: GoogleFonts.rajdhani(
          color: NeonColors.textMuted,
          fontSize: 14,
        ),
      ),

      // Elevated button theme
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: NeonColors.cyan.withOpacity(0.1),
          foregroundColor: NeonColors.cyan,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(NeonSpacing.buttonRadius),
            side: const BorderSide(color: NeonColors.cyan, width: 1.5),
          ),
          textStyle: GoogleFonts.orbitron(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            letterSpacing: 1,
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: NeonSpacing.lg,
            vertical: NeonSpacing.md,
          ),
        ),
      ),

      // Outlined button theme
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: NeonColors.magenta,
          side: const BorderSide(color: NeonColors.magenta, width: 1.5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(NeonSpacing.buttonRadius),
          ),
          textStyle: GoogleFonts.orbitron(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            letterSpacing: 1,
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: NeonSpacing.lg,
            vertical: NeonSpacing.md,
          ),
        ),
      ),

      // Text button theme
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: NeonColors.electricBlue,
          textStyle: GoogleFonts.orbitron(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            letterSpacing: 0.5,
          ),
        ),
      ),

      // Icon theme
      iconTheme: const IconThemeData(
        color: NeonColors.textSecondary,
        size: 24,
      ),

      // Divider theme
      dividerTheme: DividerThemeData(
        color: NeonColors.border.withOpacity(0.3),
        thickness: 1,
        space: NeonSpacing.md,
      ),

      // Chip theme
      chipTheme: ChipThemeData(
        backgroundColor: NeonColors.surfaceLight,
        labelStyle: GoogleFonts.rajdhani(
          color: NeonColors.textPrimary,
          fontSize: 12,
        ),
        side: BorderSide(color: NeonColors.border.withOpacity(0.5)),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(NeonSpacing.iconRadius),
        ),
      ),

      // SnackBar theme
      snackBarTheme: SnackBarThemeData(
        backgroundColor: NeonColors.surfaceDark,
        contentTextStyle: GoogleFonts.rajdhani(
          color: NeonColors.textPrimary,
          fontSize: 14,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(NeonSpacing.buttonRadius),
        ),
        behavior: SnackBarBehavior.floating,
      ),

      // Progress indicator theme
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: NeonColors.cyan,
        linearTrackColor: NeonColors.surfaceLight,
        circularTrackColor: NeonColors.surfaceLight,
      ),

      // Switch theme
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return NeonColors.cyan;
          }
          return NeonColors.textMuted;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return NeonColors.cyan.withOpacity(0.3);
          }
          return NeonColors.surfaceLight;
        }),
      ),

      // Checkbox theme
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return NeonColors.cyan;
          }
          return Colors.transparent;
        }),
        checkColor: WidgetStateProperty.all(NeonColors.background),
        side: const BorderSide(color: NeonColors.cyan, width: 2),
      ),

      // Radio theme
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return NeonColors.cyan;
          }
          return NeonColors.textMuted;
        }),
      ),

      // Tab bar theme
      tabBarTheme: const TabBarThemeData(
        labelColor: NeonColors.cyan,
        unselectedLabelColor: NeonColors.textMuted,
        indicator: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: NeonColors.cyan,
              width: 2,
            ),
          ),
        ),
      ),

      // Bottom sheet theme
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: NeonColors.surfaceDark,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(NeonSpacing.dialogRadius),
          ),
        ),
      ),
    );
  }
}
