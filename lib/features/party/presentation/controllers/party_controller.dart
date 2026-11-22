import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:unified_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:unified_app/features/party/data/party_service.dart';
import 'package:unified_app/features/party/domain/entities/party_models.dart';
import 'package:unified_app/features/party/domain/party_logic.dart';

final partyServiceProvider = Provider<PartyService>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return PartyService(client);
});

final partyDashboardProvider = FutureProvider<PartyDashboardData>((ref) async {
  final service = ref.watch(partyServiceProvider);
  try {
    return await service.getDashboard();
  } catch (_) {
    // Return empty dashboard with local data as fallback
    final members = service.getLocalMembers();
    final memberSummaries = members.map((m) => PartyMemberSummary(
      name: m.displayName ?? 'Member',
      slot: m.slot ?? 1,
    )).toList();
    return PartyDashboardData(
      groupTotalPaise: 0,
      pendingTreatsCount: 0,
      birthdayObligationsCount: 0,
      birthdayObligationsPaise: 0,
      ipoObligationsCount: 0,
      ipoObligationsPaise: 0,
      upcomingBirthdays: [],
      activeObligations: [],
      needsVotePersons: [],
      recentIPOs: service.getLocalIPOs(),
      memberSummaries: memberSummaries,
    );
  }
});

final partyRulesProvider = FutureProvider<PartyRulesConfig>((ref) async {
  final service = ref.watch(partyServiceProvider);
  try {
    return await service.getRulesConfig();
  } catch (_) {
    return const PartyRulesConfig(
      mainboardAmount: 5000,
      smeThreshold: 100000,
      smeAmountBelow: 5000,
      smeAmountAbove: 10000,
      birthdayAmount: 10000,
      specialPartyAmount: 10000,
      version: 1,
    );
  }
});

final partyPersonsProvider = FutureProvider<List<PartyPerson>>((ref) async {
  final service = ref.watch(partyServiceProvider);
  try {
    return await service.getPersons();
  } catch (_) {
    return [];
  }
});

final partyIPOsProvider = FutureProvider<List<PartyIPO>>((ref) async {
  final service = ref.watch(partyServiceProvider);
  try {
    return await service.getIPOs();
  } catch (_) {
    return service.getLocalIPOs();
  }
});

final partyObligationsProvider = FutureProvider<List<PartyObligation>>((ref) async {
  final service = ref.watch(partyServiceProvider);
  try {
    return await service.getObligations();
  } catch (_) {
    return [];
  }
});

final partyAuditLogsProvider = FutureProvider<List<PartyAuditLog>>((ref) async {
  final service = ref.watch(partyServiceProvider);
  try {
    return await service.getAuditLogs();
  } catch (_) {
    return service.getLocalAuditLogs();
  }
});

class PartyActionState {
  final bool isLoading;
  final String? error;
  final String? successMessage;

  const PartyActionState({this.isLoading = false, this.error, this.successMessage});
}

class PartyController extends Notifier<PartyActionState> {
  @override
  PartyActionState build() => const PartyActionState();

  Future<bool> addPerson({
    required String name,
    required int day,
    required int month,
    int? year,
    List<Map<String, dynamic>> proofs = const [],
  }) async {
    state = const PartyActionState(isLoading: true);
    try {
      final service = ref.read(partyServiceProvider);
      await service.addPerson(name: name, day: day, month: month, year: year, proofs: proofs);
      ref.invalidate(partyPersonsProvider);
      ref.invalidate(partyDashboardProvider);
      state = const PartyActionState(successMessage: 'Birthday candidate added!');
      return true;
    } catch (e) {
      state = PartyActionState(error: e.toString());
      return false;
    }
  }

  Future<bool> votePerson({required String personId, required String vote}) async {
    state = const PartyActionState(isLoading: true);
    try {
      final service = ref.read(partyServiceProvider);
      await service.votePerson(personId: personId, vote: vote);
      ref.invalidate(partyPersonsProvider);
      ref.invalidate(partyDashboardProvider);
      state = const PartyActionState(successMessage: 'Vote recorded!');
      return true;
    } catch (e) {
      state = PartyActionState(error: e.toString());
      return false;
    }
  }

  Future<bool> createIPO({
    required String name,
    required String type,
    required DateTime expectedAllotmentDate,
  }) async {
    state = const PartyActionState(isLoading: true);
    try {
      final service = ref.read(partyServiceProvider);
      await service.createIPO(name: name, type: type, expectedAllotmentDate: expectedAllotmentDate);
      ref.invalidate(partyIPOsProvider);
      state = const PartyActionState(successMessage: 'IPO created successfully!');
      return true;
    } catch (e) {
      state = PartyActionState(error: e.toString());
      return false;
    }
  }

  Future<bool> applyIPO(String ipoId) async {
    state = const PartyActionState(isLoading: true);
    try {
      final service = ref.read(partyServiceProvider);
      await service.applyIPO(ipoId);
      ref.invalidate(partyIPOsProvider);
      state = const PartyActionState(successMessage: 'Applied to IPO!');
      return true;
    } catch (e) {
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
      final service = ref.read(partyServiceProvider);
      await service.updateApplication(
        applicationId: applicationId,
        status: status,
        allotmentCount: allotmentCount,
        profit: profit,
      );
      ref.invalidate(partyIPOsProvider);
      ref.invalidate(partyObligationsProvider);
      ref.invalidate(partyDashboardProvider);
      state = const PartyActionState(successMessage: 'Application updated & settlement computed!');
      return true;
    } catch (e) {
      state = PartyActionState(error: e.toString());
      return false;
    }
  }

  Future<bool> claimGiven(String obligationId) async {
    state = const PartyActionState(isLoading: true);
    try {
      final service = ref.read(partyServiceProvider);
      await service.claimGiven(obligationId);
      ref.invalidate(partyObligationsProvider);
      ref.invalidate(partyDashboardProvider);
      state = const PartyActionState(successMessage: 'Claim submitted for peer confirmation');
      return true;
    } catch (e) {
      state = PartyActionState(error: e.toString());
      return false;
    }
  }

  Future<bool> approveGiven(String claimId) async {
    state = const PartyActionState(isLoading: true);
    try {
      final service = ref.read(partyServiceProvider);
      await service.approveGiven(claimId);
      ref.invalidate(partyObligationsProvider);
      ref.invalidate(partyDashboardProvider);
      state = const PartyActionState(successMessage: 'Claim confirmed!');
      return true;
    } catch (e) {
      state = PartyActionState(error: e.toString());
      return false;
    }
  }

  Future<bool> cancelClaim(String claimId) async {
    state = const PartyActionState(isLoading: true);
    try {
      final service = ref.read(partyServiceProvider);
      await service.cancelClaim(claimId);
      ref.invalidate(partyObligationsProvider);
      ref.invalidate(partyDashboardProvider);
      state = const PartyActionState(successMessage: 'Claim disputed/cancelled');
      return true;
    } catch (e) {
      state = PartyActionState(error: e.toString());
      return false;
    }
  }

  Future<bool> declareSpecialParty() async {
    state = const PartyActionState(isLoading: true);
    try {
      final service = ref.read(partyServiceProvider);
      await service.declareSpecialParty();
      ref.invalidate(partyObligationsProvider);
      ref.invalidate(partyDashboardProvider);
      state = const PartyActionState(successMessage: 'Annual special party declared! (₹100 to each friend)');
      return true;
    } catch (e) {
      state = PartyActionState(error: e.toString());
      return false;
    }
  }

  Future<bool> adminSetObligationStatus({
    required String obligationId,
    required String status,
    required String reason,
  }) async {
    state = const PartyActionState(isLoading: true);
    try {
      final service = ref.read(partyServiceProvider);
      await service.adminSetObligationStatus(obligationId: obligationId, status: status, reason: reason);
      ref.invalidate(partyObligationsProvider);
      ref.invalidate(partyDashboardProvider);
      ref.invalidate(partyAuditLogsProvider);
      state = const PartyActionState(successMessage: 'Obligation status updated by admin');
      return true;
    } catch (e) {
      state = PartyActionState(error: e.toString());
      return false;
    }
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
    state = const PartyActionState(isLoading: true);
    try {
      final service = ref.read(partyServiceProvider);
      await service.adminUpdateRules(
        mainboardAmount: mainboardAmount,
        smeThreshold: smeThreshold,
        smeAmountBelow: smeAmountBelow,
        smeAmountAbove: smeAmountAbove,
        birthdayAmount: birthdayAmount,
        specialPartyAmount: specialPartyAmount,
        reason: reason,
      );
      ref.invalidate(partyRulesProvider);
      ref.invalidate(partyAuditLogsProvider);
      state = const PartyActionState(successMessage: 'Agreement rules config updated!');
      return true;
    } catch (e) {
      state = PartyActionState(error: e.toString());
      return false;
    }
  }
}

final partyControllerProvider = NotifierProvider<PartyController, PartyActionState>(() {
  return PartyController();
});
