import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/config/env.dart';
import 'core/supabase/supabase_client.dart';

void main() async {
  runZonedGuarded(() async {
    WidgetsFlutterBinding.ensureInitialized();

    FlutterError.onError = (FlutterErrorDetails details) {
      FlutterError.presentError(details);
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

    runApp(
      ProviderScope(
        overrides: [
          showSplashProvider.overrideWith((ref) => true),
        ],
        child: const UnifiedApp(),
      ),
    );
  }, (error, stackTrace) {
    debugPrint('Uncaught Zone Error: $error\n$stackTrace');
  });
}
