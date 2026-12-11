import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/app_logger.dart';

/// Controller maintaining the app-wide unified dark theme mode.
class ThemeModeNotifier extends StateNotifier<ThemeMode> {
  ThemeModeNotifier() : super(ThemeMode.dark);

  void setThemeMode(ThemeMode mode) {
    AppLogger.instance.log('THEME', 'Single unified theme active', details: {'mode': ThemeMode.dark.name});
    state = ThemeMode.dark;
  }
}

/// Riverpod provider exposing the unified app theme mode.
final themeModeProvider = StateNotifierProvider<ThemeModeNotifier, ThemeMode>((ref) {
  return ThemeModeNotifier();
});
