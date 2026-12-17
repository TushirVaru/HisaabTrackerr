import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../config/env.dart';

/// Riverpod provider exposing the initialized [SupabaseClient] instance, or null.
final supabaseClientProvider = Provider<SupabaseClient?>((ref) {
  try {
    return Supabase.instance.client;
  } catch (_) {
    return null;
  }
});

/// Initializes and exposes the configured Supabase client instance.
class SupabaseService {
  static Future<void> init() async {
    if (Env.backendUrl.startsWith('http') && Env.backendAnonKey.isNotEmpty) {
      try {
        await Supabase.initialize(
          url: Env.backendUrl,
          anonKey: Env.backendAnonKey,
        );
      } catch (_) {
        // Can fail if already initialized or in test environment
      }
    }
  }
}
