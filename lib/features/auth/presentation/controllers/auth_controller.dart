import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../data/auth_service.dart';
import '../../data/profile_service.dart';

/// Auth status enum
enum AuthStatus { initial, authenticated, unauthenticated, loading }

/// Auth state
class AuthState {
  final AuthStatus status;
  final String? userId;
  final String? email;
  final String? error;

  const AuthState({
    this.status = AuthStatus.initial,
    this.userId,
    this.email,
    this.error,
  });

  AuthState copyWith({
    AuthStatus? status,
    String? userId,
    String? email,
    String? error,
  }) {
    return AuthState(
      status: status ?? this.status,
      userId: userId ?? this.userId,
      email: email ?? this.email,
      error: error,
    );
  }
}

/// Provider for Supabase client
final supabaseClientProvider = Provider<SupabaseClient>((ref) {
  return Supabase.instance.client;
});

/// Provider for AuthService
final authServiceProvider = Provider<AuthService>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return AuthService(client);
});

/// Provider for ProfileService
final profileServiceProvider = Provider<ProfileService>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return ProfileService(client);
});

/// Auth controller using Riverpod
class AuthController extends Notifier<AuthState> {
  @override
  AuthState build() {
    // Check if user is already authenticated
    final authService = ref.read(authServiceProvider);
    final session = authService.currentSession;

    if (session != null) {
      return AuthState(
        status: AuthStatus.authenticated,
        userId: session.user.id,
        email: session.user.email,
      );
    }

    return const AuthState(status: AuthStatus.unauthenticated);
  }

  /// Sign in with email and password
  Future<bool> signIn(String email, String password) async {
    state = state.copyWith(status: AuthStatus.loading, error: null);

    try {
      final authService = ref.read(authServiceProvider);
      final response = await authService.signIn(email: email, password: password);

      if (response.session != null) {
        state = state.copyWith(
          status: AuthStatus.authenticated,
          userId: response.user!.id,
          email: response.user!.email,
        );
        return true;
      } else {
        state = state.copyWith(
          status: AuthStatus.unauthenticated,
          error: 'Sign in failed',
        );
        return false;
      }
    } on AuthException catch (e) {
      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        error: e.message,
      );
      return false;
    } catch (e) {
      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        error: e.toString(),
      );
      return false;
    }
  }

  /// Sign up with email and password
  Future<bool> signUp(String email, String password, {String? username, String? displayName}) async {
    state = state.copyWith(status: AuthStatus.loading, error: null);

    try {
      final authService = ref.read(authServiceProvider);
      final response = await authService.signUp(
        email: email,
        password: password,
        username: username,
        displayName: displayName,
      );

      if (response.session != null) {
        state = state.copyWith(
          status: AuthStatus.authenticated,
          userId: response.user!.id,
          email: response.user!.email,
        );
        return true;
      } else {
        // Email confirmation required
        state = state.copyWith(
          status: AuthStatus.unauthenticated,
          error: null,
        );
        return true;
      }
    } on AuthException catch (e) {
      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        error: e.message,
      );
      return false;
    } catch (e) {
      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        error: e.toString(),
      );
      return false;
    }
  }

  /// Sign out
  Future<void> signOut() async {
    try {
      final authService = ref.read(authServiceProvider);
      await authService.signOut();
      state = const AuthState(status: AuthStatus.unauthenticated);
    } catch (e) {
      state = state.copyWith(error: e.toString());
    }
  }

  /// Reset password
  Future<bool> resetPassword(String email) async {
    try {
      final authService = ref.read(authServiceProvider);
      await authService.resetPassword(email);
      return true;
    } on AuthException catch (e) {
      state = state.copyWith(error: e.message);
      return false;
    }
  }

  /// Clear error
  void clearError() {
    state = state.copyWith(error: null);
  }
}

/// Provider for AuthController
final authControllerProvider =
    NotifierProvider<AuthController, AuthState>(AuthController.new);