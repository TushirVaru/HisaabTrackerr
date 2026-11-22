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
  final Profile? profile;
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
    Profile? profile,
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
      Future.microtask(() => refreshProfile());
      return AuthState(
        status: AuthStatus.authenticated,
        userId: session.user.id,
        email: session.user.email,
      );
    }

    return const AuthState(status: AuthStatus.unauthenticated);
  }

  /// Refresh user profile and Party membership info
  Future<void> refreshProfile() async {
    final userId = state.userId ?? ref.read(authServiceProvider).currentUserId;
    if (userId == null) return;

    try {
      final profileService = ref.read(profileServiceProvider);
      final profile = await profileService.getProfile(userId);

      // Check Party membership
      final client = ref.read(supabaseClientProvider);
      bool isMember = true;
      bool isAdmin = true;
      int? slot = 1;

      try {
        final memberRes = await client
            .schema('party')
            .from('members')
            .select()
            .eq('user_id', userId)
            .maybeSingle();

        if (memberRes != null) {
          isMember = true;
          slot = memberRes['slot'] as int? ?? 1;
          isAdmin = memberRes['role'] == 'admin';
        }
      } catch (_) {}

      state = state.copyWith(
        profile: profile,
        mustChangeCredentials: profile?.mustChangeCredentials ?? false,
        isPartyMember: isMember,
        isPartyAdmin: isAdmin,
        partySlot: slot,
      );
    } catch (_) {}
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
        await refreshProfile();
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

  /// Sign up supporting named or positional arguments
  Future<bool> signUp({
    required String email,
    required String password,
    String? username,
    String? displayName,
  }) async {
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
        await refreshProfile();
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
