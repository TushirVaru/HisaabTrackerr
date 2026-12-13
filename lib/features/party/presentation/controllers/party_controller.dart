import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:unified_app/core/supabase/supabase_client.dart';
import 'package:unified_app/features/party/domain/entities/party_models.dart';
import 'package:unified_app/features/party/domain/party_logic.dart';

/// Immutable mutation state for Party module actions.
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
    final client = ref.read(supabaseClientProvider);
    final user = client?.auth.currentUser;
    try {
      if (client != null && user != null) {
        await client.from('party_persons').insert({
          'name': name.trim(),
          'birth_day': day,
          'birth_month': month,
          'birth_year': year,
          'owner_id': user.id,
          'status': 'pending',
          'proof_strength': proofs.isNotEmpty ? 'strong' : 'weak',
          'proofs': proofs,
        });
      }
      state = const PartyActionState(successMessage: 'Person added for voting');
      ref.invalidate(partyPersonsProvider);
      return true;
    } catch (e) {
      state = PartyActionState(error: e.toString());
      return false;
    }
  }

  Future<bool> votePerson({required String personId, required String vote}) async {
    state = const PartyActionState(isLoading: true);
    final client = ref.read(supabaseClientProvider);
    final user = client?.auth.currentUser;
    try {
      if (client != null && user != null) {
        await client.from('party_person_votes').upsert({
          'person_id': personId,
          'user_id': user.id,
          'vote': vote,
        });
      }
      state = const PartyActionState(successMessage: 'Vote recorded');
      ref.invalidate(partyPersonsProvider);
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
    final client = ref.read(supabaseClientProvider);
    final user = client?.auth.currentUser;
    try {
      if (client != null && user != null) {
        await client.from('party_ipos').insert({
          'name': name.trim(),
          'type': type,
          'expected_allotment_date': expectedAllotmentDate.toIso8601String(),
          'status': 'open',
          'created_by': user.id,
        });
      }
      state = const PartyActionState(successMessage: 'IPO created');
      ref.invalidate(partyIPOsProvider);
      return true;
    } catch (e) {
      state = PartyActionState(error: e.toString());
      return false;
    }
  }

  Future<bool> applyIPO(String ipoId) async {
    state = const PartyActionState(isLoading: true);
    final client = ref.read(supabaseClientProvider);
    final user = client?.auth.currentUser;
    try {
      if (client != null && user != null) {
        await client.from('party_applications').insert({
          'ipo_id': ipoId,
          'user_id': user.id,
          'status': 'applied',
        });
      }
      state = const PartyActionState(successMessage: 'Applied for IPO');
      ref.invalidate(partyIPOsProvider);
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
    final client = ref.read(supabaseClientProvider);
    try {
      if (client != null) {
        await client.from('party_applications').update({
          'status': status,
          'allotment_count': allotmentCount,
          if (profit != null) 'profit': profit,
        }).eq('id', applicationId);
      }
      state = const PartyActionState(successMessage: 'Application updated');
      ref.invalidate(partyIPOsProvider);
      return true;
    } catch (e) {
      state = PartyActionState(error: e.toString());
      return false;
    }
  }

  Future<bool> claimGiven(String obligationId) async {
    state = const PartyActionState(isLoading: true);
    final client = ref.read(supabaseClientProvider);
    final user = client?.auth.currentUser;
    try {
      if (client != null && user != null) {
        await client.from('party_obligation_claims').insert({
          'obligation_id': obligationId,
          'claimed_by': user.id,
          'status': 'active',
        });
      }
      state = const PartyActionState(successMessage: 'Claim submitted for verification');
      ref.invalidate(partyObligationsProvider);
      return true;
    } catch (e) {
      state = PartyActionState(error: e.toString());
      return false;
    }
  }

  Future<bool> approveGiven(String claimId) async {
    state = const PartyActionState(isLoading: true);
    final client = ref.read(supabaseClientProvider);
    final user = client?.auth.currentUser;
    try {
      if (client != null && user != null) {
        await client.from('party_obligation_approvals').insert({
          'claim_id': claimId,
          'approved_by': user.id,
        });
      }
      state = const PartyActionState(successMessage: 'Party marked as given');
      ref.invalidate(partyObligationsProvider);
      return true;
    } catch (e) {
      state = PartyActionState(error: e.toString());
      return false;
    }
  }

  Future<bool> cancelClaim(String claimId) async {
    state = const PartyActionState(isLoading: true);
    final client = ref.read(supabaseClientProvider);
    try {
      if (client != null) {
        await client.from('party_obligation_claims').update({
          'status': 'cancelled',
        }).eq('id', claimId);
      }
      state = const PartyActionState(successMessage: 'Claim cancelled');
      ref.invalidate(partyObligationsProvider);
      return true;
    } catch (e) {
      state = PartyActionState(error: e.toString());
      return false;
    }
  }

  Future<bool> declareSpecialParty() async {
    state = const PartyActionState(isLoading: true);
    final client = ref.read(supabaseClientProvider);
    final user = client?.auth.currentUser;
    try {
      if (client != null && user != null) {
        await client.from('party_obligations').insert({
          'from_user': user.id,
          'to_user': 'group',
          'amount': 20000,
          'kind': 'special',
          'status': 'pending',
        });
      }
      state = const PartyActionState(successMessage: 'Special party declared for this year');
      ref.invalidate(partyObligationsProvider);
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
    final client = ref.read(supabaseClientProvider);
    final user = client?.auth.currentUser;
    try {
      if (client != null) {
        await client.from('party_obligations').update({
          'status': status,
        }).eq('id', obligationId);

        await client.from('party_audit_logs').insert({
          'user_id': user?.id,
          'action': 'admin_override_obligation',
          'details': 'Changed obligation $obligationId status to $status. Reason: $reason',
        });
      }
      state = const PartyActionState(successMessage: 'Obligation status updated');
      ref.invalidate(partyObligationsProvider);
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
    final client = ref.read(supabaseClientProvider);
    final user = client?.auth.currentUser;
    try {
      if (client != null) {
        await client.from('party_rules').insert({
          'mainboard_amount': mainboardAmount,
          'sme_threshold': smeThreshold,
          'sme_amount_below': smeAmountBelow,
          'sme_amount_above': smeAmountAbove,
          'birthday_amount': birthdayAmount,
          'special_party_amount': specialPartyAmount,
          'reason': reason,
        });

        await client.from('party_audit_logs').insert({
          'user_id': user?.id,
          'action': 'admin_update_rules',
          'details': 'Rules updated. Reason: $reason',
        });
      }
      state = const PartyActionState(successMessage: 'Rules updated');
      ref.invalidate(partyRulesProvider);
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

final partyRulesProvider = FutureProvider<PartyRulesConfig>((ref) async {
  final client = ref.read(supabaseClientProvider);
  if (client != null) {
    try {
      final res = await client.from('party_rules').select().order('created_at', ascending: false).limit(1).maybeSingle();
      if (res != null) {
        return PartyRulesConfig(
          mainboardAmount: (res['mainboard_amount'] as num?)?.toInt() ?? 5000,
          smeThreshold: (res['sme_threshold'] as num?)?.toInt() ?? 100000,
          smeAmountBelow: (res['sme_amount_below'] as num?)?.toInt() ?? 5000,
          smeAmountAbove: (res['sme_amount_above'] as num?)?.toInt() ?? 10000,
          birthdayAmount: (res['birthday_amount'] as num?)?.toInt() ?? 10000,
          specialPartyAmount: (res['special_party_amount'] as num?)?.toInt() ?? 20000,
        );
      }
    } catch (_) {}
  }
  return const PartyRulesConfig(
    mainboardAmount: 5000,
    smeThreshold: 100000,
    smeAmountBelow: 5000,
    smeAmountAbove: 10000,
    birthdayAmount: 10000,
    specialPartyAmount: 20000,
  );
});

final partyObligationsProvider = FutureProvider<List<PartyObligation>>((ref) async {
  final client = ref.read(supabaseClientProvider);
  if (client != null) {
    try {
      final res = await client.from('party_obligations').select().order('created_at', ascending: false);
      return (res as List).map((e) => PartyObligation.fromJson(e as Map<String, dynamic>)).toList();
    } catch (_) {}
  }
  return [];
});

final partyPersonsProvider = FutureProvider<List<PartyPerson>>((ref) async {
  final client = ref.read(supabaseClientProvider);
  if (client != null) {
    try {
      final res = await client.from('party_persons').select().order('created_at', ascending: false);
      return (res as List).map((e) => PartyPerson.fromJson(e as Map<String, dynamic>)).toList();
    } catch (_) {}
  }
  return [];
});

final partyIPOsProvider = FutureProvider<List<PartyIPO>>((ref) async {
  final client = ref.read(supabaseClientProvider);
  if (client != null) {
    try {
      final res = await client.from('party_ipos').select().order('created_at', ascending: false);
      return (res as List).map((e) => PartyIPO.fromJson(e as Map<String, dynamic>)).toList();
    } catch (_) {}
  }
  return [];
});

final partyAuditLogsProvider = FutureProvider<List<PartyAuditLog>>((ref) async {
  final client = ref.read(supabaseClientProvider);
  if (client != null) {
    try {
      final res = await client.from('party_audit_logs').select().order('created_at', ascending: false);
      return (res as List).map((e) => PartyAuditLog.fromJson(e as Map<String, dynamic>)).toList();
    } catch (_) {}
  }
  return [];
});

class PartyService {
  final SupabaseClient? client;
  PartyService(this.client);

  Future<List<PartyApplication>> getApplications(String ipoId) async {
    if (client != null) {
      try {
        final res = await client!.from('party_applications').select().eq('ipo_id', ipoId);
        return (res as List).map((e) => PartyApplication(
          id: e['id'].toString(),
          ipoId: e['ipo_id'].toString(),
          userId: e['user_id'].toString(),
          userSlot: (e['user_slot'] as num?)?.toInt() ?? 1,
          userName: e['user_name'] as String?,
          status: e['status'] as String? ?? 'awaiting',
          allotmentCount: (e['allotment_count'] as num?)?.toInt() ?? 0,
          profit: (e['profit'] as num?)?.toInt() ?? 0,
        )).toList();
      } catch (_) {}
    }
    return [];
  }
}

final partyServiceProvider = Provider<PartyService>((ref) {
  return PartyService(ref.watch(supabaseClientProvider));
});
