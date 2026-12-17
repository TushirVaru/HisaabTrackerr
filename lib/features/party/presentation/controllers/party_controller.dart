import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:unified_app/core/services/app_logger.dart';
import 'package:unified_app/core/services/email_notification_service.dart';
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

/// Riverpod controller managing Party CRUD, Realtime sync, and email alerts.
class PartyController extends Notifier<PartyActionState> {
  @override
  PartyActionState build() => const PartyActionState();

  /// Informs Party members in the background via in-app notifications and Brevo/Edge email.
  Future<void> _notifyPartyMembers({
    required String title,
    required String message,
    required String eventType,
    String? excludeUserId,
  }) async {
    final client = ref.read(supabaseClientProvider);
    if (client == null) return;
    try {
      // Collect active party members, falling back to profiles if party_members is empty
      final Set<String> memberIds = {};
      try {
        final pmRes = await client.from('party_members').select('user_id');
        for (final row in (pmRes as List)) {
          final uid = row['user_id']?.toString() ?? '';
          if (uid.isNotEmpty) memberIds.add(uid);
        }
      } catch (_) {}

      final List<dynamic> profiles = memberIds.isNotEmpty
          ? await client
              .from('profiles')
              .select('id, display_name, email')
              .inFilter('id', memberIds.toList())
          : await client.from('profiles').select('id, display_name, email').limit(30);

      for (final p in profiles) {
        final m = p as Map<String, dynamic>;
        final uid = m['id']?.toString() ?? '';
        if (uid.isEmpty || uid == excludeUserId) continue;

        try {
          await client.from('notifications').insert({
            'user_id': uid,
            'module': 'party',
            'title': title,
            'body': message,
            'is_read': false,
          });
        } catch (_) {}

        final email = m['email']?.toString().trim() ?? '';
        if (email.contains('@')) {
          final name = m['display_name']?.toString();
          EmailNotificationService.instance.sendPartyEventEmail(
            toEmail: email,
            recipientName: name,
            title: title,
            summary: message,
            eventType: eventType,
          );
        }
      }
    } catch (_) {}
  }

  String _actorName(User? user) {
    return user?.userMetadata?['display_name']?.toString().trim().isNotEmpty == true
        ? user!.userMetadata!['display_name'].toString().trim()
        : (user?.email?.split('@').first ?? 'A member');
  }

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
      _notifyPartyMembers(
        title: 'New Birthday Proposal: ${name.trim()}',
        message: '${_actorName(user)} added ${name.trim()} ($day/$month) for birthday list voting.',
        eventType: 'party_birthday_proposal',
        excludeUserId: user?.id,
      );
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
      _notifyPartyMembers(
        title: 'New IPO Added: ${name.trim()}',
        message: '${_actorName(user)} created a ${type.toUpperCase()} IPO "${name.trim()}".',
        eventType: 'party_ipo_created',
        excludeUserId: user?.id,
      );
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
      _notifyPartyMembers(
        title: 'Party Claim Submitted',
        message: '${_actorName(user)} marked a party obligation as given and requested verification.',
        eventType: 'party_claim_submitted',
        excludeUserId: user?.id,
      );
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
      _notifyPartyMembers(
        title: 'Party Verified as Given',
        message: '${_actorName(user)} verified and approved a party claim.',
        eventType: 'party_claim_approved',
        excludeUserId: user?.id,
      );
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
        final rules = await ref.read(partyRulesProvider.future);
        final amountRupees = (rules.specialPartyAmount / 100).round();
        try {
          await client.from('obligations').insert({
            'from_user': user.id,
            'to_user': 'group',
            'amount': amountRupees,
            'kind': 'special',
            'status': 'pending',
          });
        } on PostgrestException catch (e) {
          if (e.code != 'PGRST205') rethrow;
          await client.from('party_obligations').insert({
            'from_user': user.id,
            'to_user': 'group',
            'amount': rules.specialPartyAmount,
            'kind': 'special',
            'status': 'pending',
          });
        }
      }
      state = const PartyActionState(successMessage: 'Special party declared for this year');
      ref.invalidate(partyObligationsProvider);
      _notifyPartyMembers(
        title: 'Special Party Declared',
        message: '${_actorName(user)} declared a Special Party obligation.',
        eventType: 'party_special_declared',
        excludeUserId: user?.id,
      );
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
      _notifyPartyMembers(
        title: 'Party Obligation Updated',
        message: 'Status updated to "$status". Reason: $reason',
        eventType: 'party_obligation_updated',
        excludeUserId: user?.id,
      );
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

void _subscribePartyRealtime(
  Ref ref,
  SupabaseClient client,
  List<String> tables,
  void Function() onChanged,
) {
  final channel = client.channel('party_rt_${tables.join('_')}_${identityHashCode(onChanged)}');
  for (final table in tables) {
    channel.onPostgresChanges(
      event: PostgresChangeEvent.all,
      schema: 'public',
      table: table,
      callback: (_) => onChanged(),
    );
  }
  channel.subscribe();
  ref.onDispose(() {
    client.removeChannel(channel);
  });
}

Future<List<dynamic>> _safeSelectPartyTable(
  SupabaseClient client,
  String table, {
  String? fallbackTable,
}) async {
  Future<List<dynamic>?> tryTable(String name) async {
    try {
      return await client.from(name).select().order('created_at', ascending: false) as List<dynamic>;
    } on PostgrestException catch (e) {
      if (e.code == 'PGRST205') return null;
      try {
        return await client.from(name).select() as List<dynamic>;
      } on PostgrestException catch (e2) {
        if (e2.code == 'PGRST205') return null;
        AppLogger.instance.log('PARTY', 'Failed querying $name', details: {'error': e2.message});
        return const [];
      }
    } catch (_) {
      try {
        return await client.from(name).select() as List<dynamic>;
      } catch (e) {
        AppLogger.instance.log('PARTY', 'Failed querying $name', details: {'error': e.toString()});
        return const [];
      }
    }
  }

  final primary = await tryTable(table);
  if (primary != null) return primary;

  if (fallbackTable != null) {
    final secondary = await tryTable(fallbackTable);
    if (secondary != null) return secondary;
  }

  AppLogger.instance.log(
    'PARTY',
    'Missing Supabase table: $table${fallbackTable != null ? ' (and $fallbackTable)' : ''}. Run SETUP_SUPABASE.sql in Supabase SQL Editor.',
  );
  return const [];
}

final partyRulesProvider = FutureProvider<PartyRulesConfig>((ref) async {
  final client = ref.read(supabaseClientProvider);
  if (client != null) {
    _subscribePartyRealtime(ref, client, const ['rules_config', 'party_rules'], () {
      ref.invalidateSelf();
    });
    try {
      final rows = await _safeSelectPartyTable(client, 'party_rules', fallbackTable: 'rules_config');
      final res = rows.isNotEmpty ? rows.first as Map<String, dynamic> : null;
      if (res != null) {
        int toPaise(dynamic v, int fallbackPaise) =>
            v is num ? (v.toDouble() * 100).round() : fallbackPaise;
        return PartyRulesConfig(
          mainboardAmount: toPaise(res['mainboard_amount'], 5000),
          smeThreshold: toPaise(res['sme_threshold'], 100000),
          smeAmountBelow: toPaise(res['sme_amount_below'], 5000),
          smeAmountAbove: toPaise(res['sme_amount_above'], 10000),
          birthdayAmount: toPaise(res['birthday_amount'], 10000),
          specialPartyAmount: toPaise(res['special_party_amount'], 20000),
        );
      }
    } catch (e) {
      AppLogger.instance.log('PARTY', 'Error parsing party_rules', details: {'error': e.toString()});
    }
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

/// Resolves all Party identifiers (auth UUID, `users.id`, and `slot`) for the signed-in user.
final currentPartyIdentityProvider = FutureProvider<Set<String>>((ref) async {
  final client = ref.read(supabaseClientProvider);
  final user = client?.auth.currentUser;
  if (client == null || user == null) return const {};

  final ids = <String>{user.id};
  final email = user.email?.trim().toLowerCase() ?? '';
  String? username;
  try {
    final prof = await client.from('profiles').select('username').eq('id', user.id).maybeSingle();
    username = prof?['username']?.toString().trim().toLowerCase();
  } catch (_) {}

  try {
    final rows = await client.from('users').select() as List<dynamic>;
    for (final r in rows) {
      final m = r as Map<String, dynamic>;
      final rId = m['id']?.toString() ?? '';
      final rAuthId = m['auth_user_id']?.toString() ?? '';
      final rEmail = m['email']?.toString().trim().toLowerCase() ?? '';
      final rUsername = m['username']?.toString().trim().toLowerCase() ?? '';
      final rName = m['name']?.toString().trim().toLowerCase() ?? '';
      final matches = rId == user.id ||
          rAuthId == user.id ||
          (email.isNotEmpty && rEmail == email) ||
          (username != null && username.isNotEmpty && (rUsername == username || rName == username));
      if (matches) {
        if (rId.isNotEmpty) ids.add(rId);
        final slot = m['slot']?.toString() ?? '';
        if (slot.isNotEmpty) ids.add(slot);
      }
    }
  } catch (_) {}

  try {
    final pm = await client.from('party_members').select('slot').eq('user_id', user.id).maybeSingle();
    final slot = pm?['slot']?.toString() ?? '';
    if (slot.isNotEmpty) ids.add(slot);
  } catch (_) {}

  return ids;
});

final partyObligationsProvider = FutureProvider<List<PartyObligation>>((ref) async {
  final client = ref.read(supabaseClientProvider);
  if (client != null) {
    _subscribePartyRealtime(ref, client, const ['obligations', 'party_obligations'], () {
      ref.invalidateSelf();
    });
    try {
      final rows = await _safeSelectPartyTable(client, 'party_obligations', fallbackTable: 'obligations');
      final Map<String, String> nameById = {};
      try {
        final profRows = await client.from('profiles').select('id, display_name, username');
        for (final p in (profRows as List)) {
          final pm = p as Map<String, dynamic>;
          final id = pm['id']?.toString() ?? '';
          final name = (pm['display_name']?.toString().trim().isNotEmpty == true)
              ? pm['display_name'].toString().trim()
              : (pm['username']?.toString() ?? '');
          if (id.isNotEmpty && name.isNotEmpty) nameById[id] = name;
        }
      } catch (_) {}
      try {
        final userRows = await client.from('users').select();
        for (final u in (userRows as List)) {
          final um = u as Map<String, dynamic>;
          final id = um['id']?.toString() ?? '';
          final slot = um['slot']?.toString() ?? '';
          final name = (um['display_name']?.toString().trim().isNotEmpty == true)
              ? um['display_name'].toString().trim()
              : (um['name']?.toString().trim().isNotEmpty == true
                  ? um['name'].toString().trim()
                  : (um['username']?.toString() ?? ''));
          if (id.isNotEmpty && name.isNotEmpty) nameById.putIfAbsent(id, () => name);
          if (slot.isNotEmpty && name.isNotEmpty) nameById.putIfAbsent(slot, () => name);
        }
      } catch (_) {}

      return rows.map((e) {
        final m = Map<String, dynamic>.from(e as Map);
        final fromId = (m['from_user'] ??
                m['from_user_id'] ??
                m['from_slot'] ??
                m['giver_id'] ??
                m['giver_slot'] ??
                '')
            .toString();
        final toId = (m['to_user'] ??
                m['to_user_id'] ??
                m['to_slot'] ??
                m['receiver_id'] ??
                m['receiver_slot'] ??
                '')
            .toString();
        if (m['from_name'] == null) {
          if (nameById.containsKey(fromId)) {
            m['from_name'] = nameById[fromId];
          } else if (int.tryParse(fromId) != null) {
            m['from_name'] = 'Slot $fromId';
          }
        }
        if (m['to_name'] == null) {
          if (toId.toLowerCase() == 'group' || toId.isEmpty) {
            m['to_name'] = 'Group';
          } else if (nameById.containsKey(toId)) {
            m['to_name'] = nameById[toId];
          } else if (int.tryParse(toId) != null) {
            m['to_name'] = 'Slot $toId';
          }
        }
        // PartyTracker Supabase tables store amounts in major rupees; convert to paise for Money.format
        if (m['amount'] is num) {
          m['amount'] = ((m['amount'] as num).toDouble() * 100).round();
        }
        return PartyObligation.fromJson(m);
      }).toList();
    } catch (e) {
      AppLogger.instance.log('PARTY', 'Error parsing party_obligations', details: {'error': e.toString()});
    }
  }
  return [];
});

final partyPersonsProvider = FutureProvider<List<PartyPerson>>((ref) async {
  final client = ref.read(supabaseClientProvider);
  if (client != null) {
    _subscribePartyRealtime(ref, client, const ['persons', 'party_persons'], () {
      ref.invalidateSelf();
    });
    try {
      final rows = await _safeSelectPartyTable(client, 'party_persons', fallbackTable: 'persons');
      return rows.map((e) => PartyPerson.fromJson(Map<String, dynamic>.from(e as Map))).toList();
    } catch (e) {
      AppLogger.instance.log('PARTY', 'Error parsing party_persons', details: {'error': e.toString()});
    }
  }
  return [];
});

final partyIPOsProvider = FutureProvider<List<PartyIPO>>((ref) async {
  final client = ref.read(supabaseClientProvider);
  if (client != null) {
    _subscribePartyRealtime(ref, client, const ['ipos', 'party_ipos'], () {
      ref.invalidateSelf();
    });
    try {
      final rows = await _safeSelectPartyTable(client, 'party_ipos', fallbackTable: 'ipos');
      return rows.map((e) {
        final m = Map<String, dynamic>.from(e as Map);
        if (m['profit'] is num) {
          m['profit'] = ((m['profit'] as num).toDouble() * 100).round();
        }
        return PartyIPO.fromJson(m);
      }).toList();
    } catch (e) {
      AppLogger.instance.log('PARTY', 'Error parsing party_ipos', details: {'error': e.toString()});
    }
  }
  return [];
});

final partyAuditLogsProvider = FutureProvider<List<PartyAuditLog>>((ref) async {
  final client = ref.read(supabaseClientProvider);
  if (client != null) {
    _subscribePartyRealtime(ref, client, const ['audit_logs', 'party_audit_logs'], () {
      ref.invalidateSelf();
    });
    try {
      final rows = await _safeSelectPartyTable(client, 'party_audit_logs', fallbackTable: 'audit_logs');
      return rows.map((e) => PartyAuditLog.fromJson(Map<String, dynamic>.from(e as Map))).toList();
    } catch (e) {
      AppLogger.instance.log('PARTY', 'Error parsing party_audit_logs', details: {'error': e.toString()});
    }
  }
  return [];
});

class PartyService {
  final SupabaseClient? client;
  PartyService(this.client);

  Future<List<PartyApplication>> getApplications(String ipoId) async {
    if (client != null) {
      try {
        List<dynamic> res;
        try {
          res = await client!.from('party_applications').select().eq('ipo_id', ipoId) as List<dynamic>;
        } on PostgrestException catch (e) {
          if (e.code != 'PGRST205') rethrow;
          res = await client!.from('applications').select().eq('ipo_id', ipoId) as List<dynamic>;
        }
        return res.map((e) => PartyApplication(
          id: e['id'].toString(),
          ipoId: e['ipo_id'].toString(),
          userId: e['user_id'].toString(),
          userSlot: (e['user_slot'] as num?)?.toInt() ?? 1,
          userName: e['user_name'] as String?,
          status: e['status'] as String? ?? 'awaiting',
          allotmentCount: (e['allotment_count'] as num?)?.toInt() ?? 0,
          profit: e['profit'] is num ? ((e['profit'] as num).toDouble() * 100).round() : 0,
        )).toList();
      } catch (_) {}
    }
    return [];
  }
}

final partyServiceProvider = Provider<PartyService>((ref) {
  return PartyService(ref.watch(supabaseClientProvider));
});
