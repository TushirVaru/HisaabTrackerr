import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:unified_app/core/config/env.dart';
import '../../data/party_api_client.dart';
import '../../data/party_api_repository.dart';
import '../../data/party_token_storage.dart';

enum PartySessionStatus { loading, unauthenticated, authenticated }

class PartySessionState {
  final PartySessionStatus status;
  final PartySessionUser? user;
  final String? error;
  final String? infoMessage;
  final bool isSubmitting;

  const PartySessionState({
    this.status = PartySessionStatus.loading,
    this.user,
    this.error,
    this.infoMessage,
    this.isSubmitting = false,
  });

  PartySessionState copyWith({
    PartySessionStatus? status,
    PartySessionUser? user,
    bool clearUser = false,
    String? error,
    String? infoMessage,
    bool isSubmitting = false,
  }) {
    return PartySessionState(
      status: status ?? this.status,
      user: clearUser ? null : (user ?? this.user),
      error: error,
      infoMessage: infoMessage,
      isSubmitting: isSubmitting,
    );
  }
}

final partyTokenStorageProvider = Provider<PartyTokenStorage>(
  (ref) => const SecurePartyTokenStorage(),
);

final partyApiClientProvider = Provider<PartyApiClient>((ref) {
  final storage = ref.watch(partyTokenStorageProvider);
  return PartyApiClient(
    baseUrl: Env.partyTrackerApiBaseUrl,
    readToken: storage.readToken,
    onUnauthorized: () async {
      await ref.read(partySessionProvider.notifier).handleUnauthorized();
    },
  );
});

final partyApiRepositoryProvider = Provider<PartyApiRepository>(
  (ref) => PartyApiRepository(ref.watch(partyApiClientProvider)),
);

class PartySessionController extends Notifier<PartySessionState> {
  @override
  PartySessionState build() {
    _restore();
    return const PartySessionState(status: PartySessionStatus.loading);
  }

  Future<void> _restore() async {
    final storage = ref.read(partyTokenStorageProvider);
    final token = await storage.readToken();
    final user = await storage.readUser();
    if (token != null && token.isNotEmpty && user != null) {
      state = PartySessionState(status: PartySessionStatus.authenticated, user: user);
    } else {
      state = const PartySessionState(status: PartySessionStatus.unauthenticated);
    }
  }

  Future<bool> signIn({required String username, required String password}) async {
    state = state.copyWith(isSubmitting: true, error: null, infoMessage: null);
    try {
      final repo = ref.read(partyApiRepositoryProvider);
      final result = await repo.login(username: username, password: password);
      await ref.read(partyTokenStorageProvider).saveSession(
            token: result.token,
            user: result.user,
          );
      state = PartySessionState(
        status: PartySessionStatus.authenticated,
        user: result.user,
      );
      return true;
    } catch (e) {
      state = PartySessionState(
        status: PartySessionStatus.unauthenticated,
        error: e.toString(),
      );
      return false;
    }
  }

  Future<bool> requestPasswordReset({required String username}) async {
    state = state.copyWith(isSubmitting: true, error: null, infoMessage: null);
    try {
      await ref.read(partyApiRepositoryProvider).forgotPassword(username: username);
      state = state.copyWith(
        isSubmitting: false,
        infoMessage: 'Reset code sent to your registered email.',
      );
      return true;
    } catch (e) {
      state = state.copyWith(isSubmitting: false, error: e.toString());
      return false;
    }
  }

  Future<bool> confirmPasswordReset({
    required String username,
    required String code,
    required String newPassword,
  }) async {
    state = state.copyWith(isSubmitting: true, error: null, infoMessage: null);
    try {
      await ref.read(partyApiRepositoryProvider).resetPassword(
            username: username,
            code: code,
            newPassword: newPassword,
          );
      state = state.copyWith(
        isSubmitting: false,
        infoMessage: 'Password reset! Sign in with your new password.',
      );
      return true;
    } catch (e) {
      state = state.copyWith(isSubmitting: false, error: e.toString());
      return false;
    }
  }

  Future<void> signOut() async {
    await ref.read(partyTokenStorageProvider).clear();
    state = const PartySessionState(status: PartySessionStatus.unauthenticated);
  }

  Future<void> handleUnauthorized() async {
    await ref.read(partyTokenStorageProvider).clear();
    state = const PartySessionState(
      status: PartySessionStatus.unauthenticated,
      error: 'Your Party session expired. Please sign in again.',
    );
  }
}

final partySessionProvider = NotifierProvider<PartySessionController, PartySessionState>(
  PartySessionController.new,
);
