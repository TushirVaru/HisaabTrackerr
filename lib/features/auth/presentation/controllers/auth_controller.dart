import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/services/app_logger.dart';
import '../../../../core/supabase/supabase_client.dart';

/// Authentication lifecycle states for the current session.
enum AuthStatus { initial, authenticated, unauthenticated, loading }

/// Authenticated user profile metadata synced from Supabase `profiles`.
class UserProfile {
  final String id;
  final String? displayName;
  final String? username;
  final String? avatarUrl;
  final String? email;

  const UserProfile({
    this.id = '',
    this.displayName,
    this.username,
    this.avatarUrl,
    this.email,
  });
}

/// Auth state
class AuthState {
  final AuthStatus status;
  final String? userId;
  final String? email;
  final UserProfile? profile;
  final bool isPartyMember;
  final bool isPartyAdmin;
  final int? partySlot;
  final bool mustChangeCredentials;
  final String? error;

  bool get isAuthenticated => status == AuthStatus.authenticated;

  const AuthState({
    this.status = AuthStatus.initial,
    this.userId,
    this.email,
    this.profile,
    this.isPartyMember = false,
    this.isPartyAdmin = false,
    this.partySlot,
    this.mustChangeCredentials = false,
    this.error,
  });

  AuthState copyWith({
    AuthStatus? status,
    String? userId,
    String? email,
    UserProfile? profile,
    bool? isPartyMember,
    bool? isPartyAdmin,
    int? partySlot,
    bool? mustChangeCredentials,
    String? error,
  }) {
    return AuthState(
      status: status ?? this.status,
      userId: userId ?? this.userId,
      email: email ?? this.email,
      profile: profile ?? this.profile,
      isPartyMember: isPartyMember ?? this.isPartyMember,
      isPartyAdmin: isPartyAdmin ?? this.isPartyAdmin,
      partySlot: partySlot ?? this.partySlot,
      mustChangeCredentials: mustChangeCredentials ?? this.mustChangeCredentials,
      error: error,
    );
  }
}

/// Auth controller using Riverpod
class AuthController extends Notifier<AuthState> {
  @override
  AuthState build() {
    final client = ref.read(supabaseClientProvider);
    final user = client?.auth.currentUser;
    if (user != null) {
      Future.microtask(() => refreshProfile());
      return AuthState(
        status: AuthStatus.authenticated,
        userId: user.id,
        email: user.email,
        profile: UserProfile(id: user.id, email: user.email),
      );
    }
    return const AuthState(status: AuthStatus.unauthenticated);
  }

  /// Refresh user profile and Party membership info
  Future<void> refreshProfile() async {
    final client = ref.read(supabaseClientProvider);
    final user = client?.auth.currentUser;
    if (client == null || user == null) return;

    try {
      final res = await client
          .from('profiles')
          .select()
          .eq('id', user.id)
          .maybeSingle()
          .timeout(const Duration(seconds: 6));
      if (res != null) {
        final profile = UserProfile(
          id: user.id,
          email: user.email,
          username: res['username'] as String?,
          displayName: res['display_name'] as String?,
          avatarUrl: res['avatar_url'] as String?,
        );
        state = state.copyWith(
          profile: profile,
          isPartyMember: res['is_party_member'] ?? false,
          isPartyAdmin: res['is_party_admin'] ?? false,
          partySlot: res['party_slot'],
          mustChangeCredentials: res['must_change_credentials'] ?? false,
        );
      }
    } catch (_) {}
  }

  /// Sign in with email or username and password (single round-trip; profile loads in background)
  Future<bool> signIn(String emailOrUsername, String password) async {
    state = state.copyWith(status: AuthStatus.loading, error: null);
    try {
      final client = ref.read(supabaseClientProvider);
      if (client == null) {
        state = state.copyWith(status: AuthStatus.unauthenticated, error: 'Auth backend not configured');
        return false;
      }

      String email = emailOrUsername.trim();
      AuthResponse authResponse;
      if (!email.contains('@')) {
        // Rate-limited server-side lookup & sign-in; never exposes email to anon client.
        final fnRes = await client.functions
            .invoke(
              'username-login',
              body: {'username': email, 'password': password},
            )
            .timeout(const Duration(seconds: 15));
        final data = fnRes.data is Map ? Map<String, dynamic>.from(fnRes.data as Map) : const <String, dynamic>{};
        if (fnRes.status < 200 || fnRes.status >= 300 || data['refresh_token'] == null) {
          final errMsg = data['error']?.toString() ?? 'Invalid username or password.';
          state = state.copyWith(status: AuthStatus.unauthenticated, error: errMsg);
          return false;
        }
        authResponse = await client.auth
            .setSession(data['refresh_token'].toString())
            .timeout(const Duration(seconds: 15));
      } else {
        authResponse = await client.auth
            .signInWithPassword(
              email: email,
              password: password,
            )
            .timeout(const Duration(seconds: 15));
      }

      final user = authResponse.user;
      if (user != null) {
        state = AuthState(
          status: AuthStatus.authenticated,
          userId: user.id,
          email: user.email,
          profile: UserProfile(id: user.id, email: user.email),
        );
        AppLogger.instance.log('AUTH', 'User signed in', details: {'email': user.email});
        // Hydrate full profile in background so login returns immediately
        Future.microtask(() => refreshProfile());
        return true;
      }
      state = state.copyWith(status: AuthStatus.unauthenticated, error: 'Invalid credentials');
      return false;
    } on TimeoutException {
      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        error: 'Connection timed out. Please check your internet and try again.',
      );
      return false;
    } on AuthException catch (e) {
      state = state.copyWith(status: AuthStatus.unauthenticated, error: e.message);
      return false;
    } catch (e) {
      state = state.copyWith(status: AuthStatus.unauthenticated, error: e.toString());
      return false;
    }
  }

  /// Sign up supporting named arguments
  Future<bool> signUp({
    required String email,
    required String password,
    String? username,
    String? displayName,
  }) async {
    state = state.copyWith(status: AuthStatus.loading, error: null);
    try {
      final client = ref.read(supabaseClientProvider);
      if (client == null) {
        state = state.copyWith(status: AuthStatus.unauthenticated, error: 'Auth backend not configured');
        return false;
      }

      final authResponse = await client.auth
          .signUp(
            email: email.trim(),
            password: password,
            data: {
              if (username != null) 'username': username.trim(),
              if (displayName != null) 'display_name': displayName.trim(),
            },
          )
          .timeout(const Duration(seconds: 15));

      final user = authResponse.user;
      if (user != null) {
        state = AuthState(
          status: AuthStatus.authenticated,
          userId: user.id,
          email: user.email,
          profile: UserProfile(id: user.id, email: user.email, username: username, displayName: displayName),
        );
        return true;
      }
      state = state.copyWith(status: AuthStatus.unauthenticated, error: 'Sign up failed');
      return false;
    } on TimeoutException {
      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        error: 'Connection timed out. Please check your internet and try again.',
      );
      return false;
    } on AuthException catch (e) {
      state = state.copyWith(status: AuthStatus.unauthenticated, error: e.message);
      return false;
    } catch (e) {
      state = state.copyWith(status: AuthStatus.unauthenticated, error: e.toString());
      return false;
    }
  }

  /// Sign out
  Future<void> signOut() async {
    try {
      final client = ref.read(supabaseClientProvider);
      await client?.auth.signOut();
    } catch (_) {}
    state = const AuthState(status: AuthStatus.unauthenticated);
  }

  /// Reset password
  Future<bool> resetPassword(String email) async {
    try {
      final client = ref.read(supabaseClientProvider);
      await client?.auth.resetPasswordForEmail(email.trim());
      return true;
    } catch (e) {
      state = state.copyWith(error: e.toString());
      return false;
    }
  }

  /// Send OTP for secure account setup
  Future<bool> sendSecureAccountOtp(String email) async {
    try {
      final client = ref.read(supabaseClientProvider);
      await client?.auth.resend(type: OtpType.emailChange, email: email.trim());
      return true;
    } catch (e) {
      state = state.copyWith(error: e.toString());
      return false;
    }
  }

  /// Verify and complete secure account credential update
  Future<bool> verifyAndCompleteSecureAccount({
    required String newUsername,
    required String newPassword,
    required String email,
    required String otp,
  }) async {
    state = state.copyWith(status: AuthStatus.loading, error: null);
    try {
      final client = ref.read(supabaseClientProvider);
      if (client == null) return false;

      await client.auth.updateUser(UserAttributes(password: newPassword, email: email.trim()));
      if (state.userId != null) {
        await client.from('profiles').update({
          'username': newUsername.trim(),
          'must_change_credentials': false,
        }).eq('id', state.userId!);
      }

      await refreshProfile();
      return true;
    } catch (e) {
      state = state.copyWith(error: e.toString());
      return false;
    }
  }

  /// Clears any active authentication error message from state.
  void clearError() {
    state = state.copyWith(error: null);
  }
}

/// Provider for AuthController
final authControllerProvider =
    NotifierProvider<AuthController, AuthState>(AuthController.new);
