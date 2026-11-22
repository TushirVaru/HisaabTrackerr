import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/config/env.dart';
import 'core/supabase/supabase_client.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize configuration from --dart-define with .env fallback
  await Env.init();
  await SupabaseService.init();

  runApp(
    ProviderScope(
      overrides: [
        showSplashProvider.overrideWith((ref) => true),
      ],
      child: const UnifiedApp(),
    ),
  );
}
