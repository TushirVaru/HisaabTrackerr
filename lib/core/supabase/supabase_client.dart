import 'package:supabase_flutter/supabase_flutter.dart';

/// Supabase client wrapper for dependency injection
class SupabaseService {
  SupabaseService._();
  static SupabaseService? _instance;

  static SupabaseService get instance {
    _instance ??= SupabaseService._();
    return _instance!;
  }

  SupabaseClient get client => Supabase.instance.client;
  GoTrueClient get auth => Supabase.instance.client.auth;

  /// Initialize Supabase with dart-define values
  static Future<void> initialize({
    required String supabaseUrl,
    required String supabaseAnonKey,
  }) async {
    await Supabase.initialize(
      url: supabaseUrl,
      publishableKey: supabaseAnonKey,
    );
  }

  /// Check if user is logged in
  bool get isAuthenticated => auth.currentSession != null;

  /// Get current user ID
  String? get currentUserId => auth.currentUser?.id;

  /// Get current user email
  String? get currentUserEmail => auth.currentUser?.email;
}
