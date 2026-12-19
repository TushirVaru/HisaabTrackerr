import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/config/env.dart';
import 'core/services/app_logger.dart';
import 'core/services/fcm_service.dart';
import 'core/supabase/supabase_client.dart';

/// Application entry point initializing environment config, logging, and Supabase.
void main() async {
  runZonedGuarded(() async {
    WidgetsFlutterBinding.ensureInitialized();
    AppLogger.instance.log('APP', 'Application started');

    FlutterError.onError = (FlutterErrorDetails details) {
      FlutterError.presentError(details);
      AppLogger.instance.logError('FlutterError', details.exception, details.stack);
      debugPrint('Caught Flutter Error: ${details.exceptionAsString()}');
    };

    // Initialize configuration from --dart-define with .env fallback
    try {
      await Env.init();
    } catch (e) {
      debugPrint('Env init warning: $e');
    }

    try {
      await SupabaseService.init();
    } catch (e) {
      debugPrint('Supabase init warning: $e');
    }

    try {
      await FcmService.instance.initialize();
    } catch (e) {
      debugPrint('FCM init warning: $e');
    }

    runApp(
      ProviderScope(
        overrides: [
          showSplashProvider.overrideWith((ref) => true),
        ],
        child: const UnifiedApp(),
      ),
    );
  }, (error, stackTrace) {
    AppLogger.instance.logError('UncaughtZoneError', error, stackTrace);
    debugPrint('Uncaught Zone Error: $error\n$stackTrace');
  });
}
