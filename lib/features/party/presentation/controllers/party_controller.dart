import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:unified_app/core/services/app_logger.dart';
import 'package:unified_app/features/party/data/party_api_repository.dart';
import 'package:unified_app/features/party/domain/entities/party_models.dart';
import 'package:unified_app/features/party/domain/party_logic.dart';
import 'party_session_controller.dart';

/// Immutable mutation state for Party module actions.
class PartyActionState {
  final bool isLoading;
  final String? error;
  final String? successMessage;

  const PartyActionState({this.isLoading = false, this.error, this.successMessage});
}

/// Riverpod controller managing Party actions via the PartyTracker website API.
/// Direct Supabase access, Realtime subscriptions, and `_notifyPartyMembers`
/// (with the 30-profile fallback) have been removed.
class PartyController extends Notifier<PartyActionState> {
  @override
  PartyActionState build() => const PartyActionState();

  PartyApiRepository get _repo => ref.read(partyApiRepositoryProvider);

  Future<bool> addPerson({
    required String name,
    required int day,
    required int month,
    int? year,
    int? whichMember,
    List<Map<String, dynamic>> proofs = const [],
  }) async {
    state = const PartyActionState(isLoading: true);
    try {
      final slot = whichMember ?? ref.read(partySessionProvider).user?.slot ?? 1;
      await _repo.addPerson(
        whichMember: slot,
        name: name,
        birthDay: day,
        birthMonth: month,
        birthYear: year,
        proofs: proofs,
      );
      state = const PartyActionState(successMessage: 'Person added for voting');
      ref.invalidate(partyPersonsProvider);
      ref.invalidate(partyAuditLogsProvider);
      return true;
    } catch (e) {
      AppLogger.instance.log('PARTY', 'addPerson failed', details: {'error': e.toString()});
      state = PartyActionState(error: e.toString());
      return false;
    }
  }

  Future<bool> votePerson({required String personId, required String vote}) async {
    state = const PartyActionState(isLoading: true);
    try {
      await _repo.votePerson(personId: personId, vote: vote);
      state = const PartyActionState(successMessage: 'Vote recorded');
      ref.invalidate(partyPersonsProvider);
      ref.invalidate(partyAuditLogsProvider);
      return true;
    } catch (e) {
      AppLogger.instance.log('PARTY', 'votePerson failed', details: {'error': e.toString()});
      state = PartyActionState(error: e.toString());
      return false;
    }
  }

  Future<bool> createIPO({
    required String name,
    required String type,
    required DateTime expectedAllotmentDate,
    bool applied = false,
  }) async {
    state = const PartyActionState(isLoading: true);
    try {
      await _repo.createIPO(
        name: name,
        type: type,
        expectedAllotmentDate: expectedAllotmentDate,
        applied: applied,
      );
      state = const PartyActionState(successMessage: 'IPO created');
      ref.invalidate(partyIPOsProvider);
      ref.invalidate(partyAuditLogsProvider);
      return true;
    } catch (e) {
      AppLogger.instance.log('PARTY', 'createIPO failed', details: {'error': e.toString()});
      state = PartyActionState(error: e.toString());
      return false;
    }
  }

  Future<bool> applyIPO(String ipoId) async {
    state = const PartyActionState(isLoading: true);
    try {
      await _repo.applyIPO(ipoId);
      state = const PartyActionState(successMessage: 'Applied for IPO');
      ref.invalidate(partyIPOsProvider);
      ref.invalidate(partyAuditLogsProvider);
      return true;
    } catch (e) {
      AppLogger.instance.log('PARTY', 'applyIPO failed', details: {'error': e.toString()});
      state = PartyActionState(error: e.toString());
      return false;
    }
  }

  Future<bool> updateApplication({
    required String applicationId,
    required String status,
    int allotmentCount = 0,
    int? profit,
  }) async {
    state = const PartyActionState(isLoading: true);
    try {
      await _repo.updateApplication(
        applicationId: applicationId,
        status: status,
        allotmentCount: allotmentCount,
        profitRupees: profit,
      );
      state = const PartyActionState(successMessage: 'Application updated');
      ref.invalidate(partyIPOsProvider);
      ref.invalidate(partyObligationsProvider);
      ref.invalidate(partyAuditLogsProvider);
      return true;
    } catch (e) {
      AppLogger.instance.log('PARTY', 'updateApplication failed', details: {'error': e.toString()});
      state = PartyActionState(error: e.toString());
      return false;
    }
  }

  Future<bool> claimGiven(String obligationId) async {
    state = const PartyActionState(isLoading: true);
    try {
      await _repo.claimGiven(obligationId);
      state = const PartyActionState(successMessage: 'Claim submitted for verification');
      ref.invalidate(partyObligationsProvider);
      ref.invalidate(partyAuditLogsProvider);
      return true;
    } catch (e) {
      AppLogger.instance.log('PARTY', 'claimGiven failed', details: {'error': e.toString()});
      state = PartyActionState(error: e.toString());
      return false;
    }
  }

  /// Note: The website API identifies claims by `obligationId`.
  Future<bool> approveGiven(String obligationId) async {
    state = const PartyActionState(isLoading: true);
    try {
      await _repo.approveGiven(obligationId);
      state = const PartyActionState(successMessage: 'Approval recorded');
      ref.invalidate(partyObligationsProvider);
      ref.invalidate(partyAuditLogsProvider);
      return true;
    } catch (e) {
      AppLogger.instance.log('PARTY', 'approveGiven failed', details: {'error': e.toString()});
      state = PartyActionState(error: e.toString());
      return false;
    }
  }

  /// Note: The website API identifies claims by `obligationId`.
  Future<bool> cancelClaim(String obligationId) async {
    state = const PartyActionState(isLoading: true);
    try {
      await _repo.cancelClaim(obligationId);
      state = const PartyActionState(successMessage: 'Claim cancelled');
      ref.invalidate(partyObligationsProvider);
      ref.invalidate(partyAuditLogsProvider);
      return true;
    } catch (e) {
      AppLogger.instance.log('PARTY', 'cancelClaim failed', details: {'error': e.toString()});
      state = PartyActionState(error: e.toString());
      return false;
    }
  }

  Future<bool> declareSpecialParty() async {
    state = const PartyActionState(isLoading: true);
    try {
      await _repo.declareSpecialParty();
      state = const PartyActionState(successMessage: 'Special party declared for this year');
      ref.invalidate(partyObligationsProvider);
      ref.invalidate(partyAuditLogsProvider);
      return true;
    } catch (e) {
      AppLogger.instance.log('PARTY', 'declareSpecialParty failed', details: {'error': e.toString()});
      state = PartyActionState(error: e.toString());
      return false;
    }
  }

  // PartyAdminScreen stays unrouted for Part B; kept here only so the unrouted
  // screen continues to compile without direct Supabase writes.
  Future<bool> adminSetObligationStatus({
    required String obligationId,
    required String status,
    required String reason,
  }) async {
    state = const PartyActionState(
      error: 'Admin actions are managed on the PartyTracker website.',
    );
    return false;
  }

  Future<bool> adminUpdateRules({
    required int mainboardAmount,
    required int smeThreshold,
    required int smeAmountBelow,
    required int smeAmountAbove,
    required int birthdayAmount,
    required int specialPartyAmount,
    required String reason,
  }) async {
    state = const PartyActionState(
      error: 'Admin rules updates are managed on the PartyTracker website.',
    );
    return false;
  }
}

final partyControllerProvider = NotifierProvider<PartyController, PartyActionState>(
  PartyController.new,
);

/// Resolves Party identifiers (PartyTracker `user.id` and `slot`) from the
/// authenticated PartyTracker API session — no email matching.
final currentPartyIdentityProvider = FutureProvider<Set<String>>((ref) async {
  final session = ref.watch(partySessionProvider);
  final user = session.user;
  if (session.status != PartySessionStatus.authenticated || user == null) {
    return const {};
  }
  return {
    if (user.id.isNotEmpty) user.id,
    if (user.slot != null) user.slot.toString(),
  };
});

final partyRulesProvider = FutureProvider<PartyRulesConfig>((ref) async {
  final session = ref.watch(partySessionProvider);
  if (session.status != PartySessionStatus.authenticated) {
    throw StateError('Party session not authenticated');
  }
  return ref.read(partyApiRepositoryProvider).fetchRulesConfig();
});

final partyObligationsProvider = FutureProvider<List<PartyObligation>>((ref) async {
  final session = ref.watch(partySessionProvider);
  if (session.status != PartySessionStatus.authenticated) return const [];
  return ref.read(partyApiRepositoryProvider).fetchObligations();
});

final partyPersonsProvider = FutureProvider<List<PartyPerson>>((ref) async {
  final session = ref.watch(partySessionProvider);
  if (session.status != PartySessionStatus.authenticated) return const [];
  return ref.read(partyApiRepositoryProvider).fetchPersons();
});

final partyIPOsProvider = FutureProvider<List<PartyIPO>>((ref) async {
  final session = ref.watch(partySessionProvider);
  if (session.status != PartySessionStatus.authenticated) return const [];
  return ref.read(partyApiRepositoryProvider).fetchIPOs();
});

final partyAuditLogsProvider = FutureProvider<List<PartyAuditLog>>((ref) async {
  final session = ref.watch(partySessionProvider);
  if (session.status != PartySessionStatus.authenticated) return const [];
  return ref.read(partyApiRepositoryProvider).fetchAuditLogs();
});

class PartyService {
  final PartyApiRepository _repo;
  PartyService(this._repo);

  Future<List<PartyApplication>> getApplications(String ipoId) =>
      _repo.fetchIpoApplications(ipoId);
}

final partyServiceProvider = Provider<PartyService>((ref) {
  return PartyService(ref.watch(partyApiRepositoryProvider));
});
