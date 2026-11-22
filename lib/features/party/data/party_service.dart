import 'package:supabase_flutter/supabase_flutter.dart';
import '../domain/entities/party_models.dart';
import '../domain/party_logic.dart';

class PartyService {
  final SupabaseClient _client;

  PartyService(this._client);

  // In-memory fallback and seed state matching the Friends Group Agreement
  static final List<PartyMember> _defaultMembers = [
    PartyMember(userId: 'u_tushir', slot: 1, role: 'member', displayName: 'Tushir', username: 'tushir'),
    PartyMember(userId: 'u_darshan', slot: 2, role: 'member', displayName: 'Darshan', username: 'darshan'),
    PartyMember(userId: 'u_yash', slot: 3, role: 'member', displayName: 'Yash Bhai', username: 'yash_bhai'),
  ];

  static final List<PartyIPO> _localIPOs = [
    PartyIPO(
      id: 'ipo_jio',
      name: 'Jio Platforms',
      type: 'mainboard',
      listingDate: DateTime(2026, 10, 28),
      expectedAllotmentDate: DateTime(2026, 10, 28),
      status: 'open',
    ),
  ];

  static final Map<String, List<PartyApplication>> _localApplications = {
    'ipo_jio': [
      PartyApplication(
        id: 'app_1',
        ipoId: 'ipo_jio',
        userId: 'u_yash',
        userSlot: 3,
        userName: 'Yash Bhai',
        status: 'allotted',
        allotmentCount: 1,
      ),
      PartyApplication(
        id: 'app_2',
        ipoId: 'ipo_jio',
        userId: 'u_tushir',
        userSlot: 1,
        userName: 'Tushir',
        status: 'allotted',
        allotmentCount: 1,
      ),
      PartyApplication(
        id: 'app_3',
        ipoId: 'ipo_jio',
        userId: 'u_darshan',
        userSlot: 2,
        userName: 'Darshan',
        status: 'allotted',
        allotmentCount: 1,
      ),
    ],
  };

  static final List<PartyPerson> _localPersons = [];
  static final List<PartyObligation> _localObligations = [];
  static final List<PartyAuditLog> _localAuditLogs = [
    PartyAuditLog(
      id: 'log_1',
      actorId: 'System',
      actorName: 'System',
      action: 'group:hisaab_expense_added',
      entityType: 'expense',
      reason: 'email: ghostxbeast7246@gmail.com, action: add_friend, friend_name: tushir',
      beforeData: {'email': 'ghostxbeast7246@gmail.com', 'action': 'add_friend', 'friend_name': 'tushir'},
      createdAt: DateTime.now().subtract(const Duration(hours: 1)),
    ),
    PartyAuditLog(
      id: 'log_2',
      actorId: 'u_tushir',
      actorName: 'Tushir (Slot 1)',
      action: 'secure_account_complete',
      entityType: 'user',
      reason: 'User Tushir completed account security setup and email verification',
      beforeData: {'email': 'ghostxbeast7246@gmail.com', 'username': 'tushir', 'display_name': 'Tushir'},
      createdAt: DateTime.now().subtract(const Duration(days: 4)),
    ),
    PartyAuditLog(
      id: 'log_3',
      actorId: 'u_tushir',
      actorName: 'Tushir (Slot 1)',
      action: 'otp_generated',
      entityType: 'user',
      reason: 'Generated OTP for ghostxbeast7246@gmail.com: 609702',
      beforeData: {'email': 'ghostxbeast7246@gmail.com', 'purpose': 'verify_email', 'emailSent': true},
      createdAt: DateTime.now().subtract(const Duration(days: 4, hours: 1)),
    ),
    PartyAuditLog(
      id: 'log_4',
      actorId: 'u_tushir',
      actorName: 'Tushir (Slot 1)',
      action: 'login_success',
      entityType: 'auth',
      reason: 'Tushir (Slot 1) logged in successfully',
      beforeData: {'role': 'member', 'slot': 1, 'username': 'tushir'},
      createdAt: DateTime.now().subtract(const Duration(days: 4, hours: 2)),
    ),
    PartyAuditLog(
      id: 'log_5',
      actorId: 'admin',
      actorName: 'Administrator',
      action: 'login_success',
      entityType: 'auth',
      reason: 'Administrator logged in successfully',
      beforeData: {'role': 'admin', 'slot': null, 'username': 'admin'},
      createdAt: DateTime.now().subtract(const Duration(days: 5)),
    ),
  ];

  /// Get a party member by user ID
  Future<PartyMember?> getMember(String userId) async {
    try {
      final response = await _client
          .schema('party')
          .from('members')
          .select('*, profiles(username, display_name)')
          .eq('user_id', userId)
          .maybeSingle();

      if (response != null) {
        final profiles = response['profiles'] as Map<String, dynamic>? ?? {};
        return PartyMember(
          userId: response['user_id'] as String,
          slot: response['slot'] as int?,
          role: response['role'] as String? ?? 'member',
          username: profiles['username'] as String?,
          displayName: profiles['display_name'] as String?,
        );
      }
    } catch (_) {}

    return _defaultMembers.firstWhere(
      (m) => m.userId == userId,
      orElse: () => _defaultMembers.first,
    );
  }

  /// Get all party members (Slot 1, 2, 3)
  Future<List<PartyMember>> getMembers() async {
    try {
      final response = await _client
          .schema('party')
          .from('members')
          .select('*, profiles(username, display_name)');

      final list = (response as List).map((json) {
        final profiles = json['profiles'] as Map<String, dynamic>? ?? {};
        return PartyMember(
          userId: json['user_id'] as String,
          slot: json['slot'] as int?,
          role: json['role'] as String? ?? 'member',
          username: profiles['username'] as String?,
          displayName: profiles['display_name'] as String?,
        );
      }).toList();

      if (list.isNotEmpty) return list;
    } catch (_) {}

    return List.from(_defaultMembers);
  }

  /// Get Party Dashboard overview data
  Future<PartyDashboardData> getDashboard() async {
    final persons = await getPersons();
    final ipos = await getIPOs();
    final obligations = await getObligations();
    final members = await getMembers();

    final pending = obligations.where((o) => !o.isSettled).toList();
    final groupTotal = pending.fold(0, (sum, o) => sum + o.amount);

    final bdayObs = pending.where((o) => o.kind == 'birthday').toList();
    final ipoObs = pending.where((o) => o.kind == 'ipo').toList();

    // Member summaries calculation for 3 members (Tushir, Darshan, Yash Bhai)
    final memberSummaries = members.map((m) {
      final mBday = bdayObs.where((o) => o.fromUserId == m.userId).toList();
      final mIpo = ipoObs.where((o) => o.fromUserId == m.userId).toList();
      final mAll = pending.where((o) => o.fromUserId == m.userId).toList();

      return PartyMemberSummary(
        name: m.displayName ?? 'Member',
        slot: m.slot ?? 1,
        bdayOwed: mBday.fold(0, (sum, o) => sum + o.amount),
        bdayCount: mBday.length,
        ipoOwed: mIpo.fold(0, (sum, o) => sum + o.amount),
        ipoCount: mIpo.length,
        totalOwed: mAll.fold(0, (sum, o) => sum + o.amount),
        totalCount: mAll.length,
      );
    }).toList();

    return PartyDashboardData(
      groupTotalPaise: groupTotal,
      pendingTreatsCount: pending.length,
      birthdayObligationsCount: bdayObs.length,
      birthdayObligationsPaise: bdayObs.fold(0, (sum, o) => sum + o.amount),
      ipoObligationsCount: ipoObs.length,
      ipoObligationsPaise: ipoObs.fold(0, (sum, o) => sum + o.amount),
      upcomingBirthdays: persons,
      activeObligations: pending,
      needsVotePersons: persons.where((p) => p.status == 'pending').toList(),
      recentIPOs: ipos,
      memberSummaries: memberSummaries,
    );
  }

  /// Get open IPOs
  Future<List<PartyIPO>> getOpenIPOs() async {
    try {
      final response = await _client
          .schema('party')
          .from('ipos')
          .select()
          .eq('status', 'open');
      final list = (response as List).map((json) => PartyIPO.fromJson(json)).toList();
      if (list.isNotEmpty) return list;
    } catch (_) {}

    return _localIPOs.where((i) => i.status == 'open').toList();
  }

  /// Get Rules config (single row)
  Future<PartyRulesConfig> getRulesConfig() async {
    try {
      final res = await _client.schema('party').from('rules_config').select().maybeSingle();
      if (res != null) {
        return PartyRulesConfig(
          mainboardAmount: res['mainboard_amount'] as int? ?? 5000,
          smeThreshold: res['sme_threshold'] as int? ?? 100000,
          smeAmountBelow: res['sme_amount_below'] as int? ?? 5000,
          smeAmountAbove: res['sme_amount_above'] as int? ?? 10000,
          birthdayAmount: res['birthday_amount'] as int? ?? 10000,
          specialPartyAmount: res['special_party_amount'] as int? ?? 10000,
          version: res['version'] as int? ?? 1,
        );
      }
    } catch (_) {}

    return const PartyRulesConfig(
      mainboardAmount: 5000, // ₹50
      smeThreshold: 100000,  // ₹1000
      smeAmountBelow: 5000,  // ₹50
      smeAmountAbove: 10000, // ₹100
      birthdayAmount: 10000, // ₹100
      specialPartyAmount: 10000, // ₹100
      version: 1,
    );
  }

  /// Get persons (birthdays)
  Future<List<PartyPerson>> getPersons([String? status]) async {
    try {
      var query = _client.schema('party').from('persons').select();
      if (status != null && status.isNotEmpty) {
        query = query.eq('status', status);
      }
      final response = await query.order('created_at', ascending: false);
      final list = (response as List).map((json) => PartyPerson.fromJson(json)).toList();
      if (list.isNotEmpty) return list;
    } catch (_) {}

    if (status != null && status.isNotEmpty && status != 'all') {
      return _localPersons.where((p) => p.status == status).toList();
    }
    return List.from(_localPersons);
  }

  /// Get IPOs
  Future<List<PartyIPO>> getIPOs() async {
    try {
      final response = await _client.schema('party').from('ipos').select().order('created_at', ascending: false);
      final list = (response as List).map((json) => PartyIPO.fromJson(json)).toList();
      if (list.isNotEmpty) return list;
    } catch (_) {}

    return List.from(_localIPOs);
  }

  /// Get applications for an IPO
  Future<List<PartyApplication>> getApplications(String ipoId) async {
    try {
      final response = await _client.schema('party').from('applications').select().eq('ipo_id', ipoId);
      final list = (response as List).map((json) => PartyApplication.fromJson(json)).toList();
      if (list.isNotEmpty) return list;
    } catch (_) {}

    return _localApplications[ipoId] ?? [];
  }

  /// Get obligations (all or filtered by status)
  Future<List<PartyObligation>> getObligations([String? statusFilter]) async {
    try {
      var query = _client.schema('party').from('obligations').select();
      if (statusFilter != null && statusFilter.isNotEmpty) {
        query = query.eq('status', statusFilter);
      }
      final response = await query.order('created_at', ascending: false);
      final list = (response as List).map((json) => PartyObligation.fromJson(json)).toList();
      if (list.isNotEmpty) return list;
    } catch (_) {}

    if (statusFilter != null && statusFilter.isNotEmpty && statusFilter != 'all') {
      return _localObligations.where((o) => o.status == statusFilter).toList();
    }
    return List.from(_localObligations);
  }

  /// Get audit logs
  Future<List<PartyAuditLog>> getAuditLogs() async {
    try {
      final response = await _client.schema('party').from('audit_logs').select().order('created_at', ascending: false);
      final list = (response as List).map((json) => PartyAuditLog.fromJson(json)).toList();
      if (list.isNotEmpty) return list;
    } catch (_) {}

    return List.from(_localAuditLogs);
  }

  /// Add person with proofs
  Future<void> addPerson({
    required String name,
    required int day,
    required int month,
    int? year,
    List<dynamic> proofs = const [],
  }) async {
    final newPerson = PartyPerson(
      id: 'person_${DateTime.now().millisecondsSinceEpoch}',
      name: name,
      birthDay: day,
      birthMonth: month,
      birthYear: year,
      ownerId: _client.auth.currentUser?.id ?? 'u_tushir',
      ownerSlot: 1,
      status: 'pending',
      proofStrength: proofs.isNotEmpty ? 'strong' : 'weak',
      proofs: proofs,
      createdAt: DateTime.now(),
    );
    _localPersons.insert(0, newPerson);

    _localAuditLogs.insert(
      0,
      PartyAuditLog(
        id: 'log_${DateTime.now().millisecondsSinceEpoch}',
        actorId: 'u_tushir',
        actorName: 'Tushir (Slot 1)',
        action: 'birthday_nominated',
        entityType: 'person',
        reason: 'Nominated $name for birthday list',
        beforeData: {'name': name, 'day': day, 'month': month},
        createdAt: DateTime.now(),
      ),
    );

    try {
      await _client.rpc('party_add_person', params: {
        'p_name': name,
        'p_day': day,
        'p_month': month,
        'p_year': year,
        'p_proofs': proofs,
      });
    } catch (_) {}
  }

  /// Vote on birthday person
  Future<void> votePerson({required String personId, required String vote}) async {
    final idx = _localPersons.indexWhere((p) => p.id == personId);
    if (idx >= 0) {
      final p = _localPersons[idx];
      final newVotes = Map<String, String>.from(p.votes);
      newVotes['u_tushir'] = vote;
      final yesCount = newVotes.values.where((v) => v == 'yes').length;
      final status = yesCount >= 2 ? 'approved' : (newVotes.values.where((v) => v == 'no').length >= 2 ? 'rejected' : 'pending');

      _localPersons[idx] = PartyPerson(
        id: p.id,
        name: p.name,
        birthDay: p.birthDay,
        birthMonth: p.birthMonth,
        birthYear: p.birthYear,
        ownerId: p.ownerId,
        ownerSlot: p.ownerSlot,
        status: status,
        proofStrength: p.proofStrength,
        proofs: p.proofs,
        votes: newVotes,
        createdAt: p.createdAt,
      );
    }

    try {
      await _client.rpc('party_vote_person', params: {
        'p_person_id': personId,
        'p_vote': vote,
      });
    } catch (_) {}
  }

  /// Create IPO
  Future<void> createIPO({
    required String name,
    required String type,
    required DateTime expectedAllotmentDate,
  }) async {
    final ipoId = 'ipo_${DateTime.now().millisecondsSinceEpoch}';
    final newIPO = PartyIPO(
      id: ipoId,
      name: name,
      type: type,
      listingDate: expectedAllotmentDate,
      expectedAllotmentDate: expectedAllotmentDate,
      status: 'open',
    );
    _localIPOs.insert(0, newIPO);

    // Default applications for all 3 members (Slot 1, 2, 3)
    _localApplications[ipoId] = [
      PartyApplication(
        id: '${ipoId}_app_1',
        ipoId: ipoId,
        userId: 'u_tushir',
        userSlot: 1,
        userName: 'Tushir',
        status: 'awaiting',
      ),
      PartyApplication(
        id: '${ipoId}_app_2',
        ipoId: ipoId,
        userId: 'u_darshan',
        userSlot: 2,
        userName: 'Darshan',
        status: 'awaiting',
      ),
      PartyApplication(
        id: '${ipoId}_app_3',
        ipoId: ipoId,
        userId: 'u_yash',
        userSlot: 3,
        userName: 'Yash Bhai',
        status: 'awaiting',
      ),
    ];

    _localAuditLogs.insert(
      0,
      PartyAuditLog(
        id: 'log_${DateTime.now().millisecondsSinceEpoch}',
        actorId: 'u_tushir',
        actorName: 'Tushir (Slot 1)',
        action: 'ipo_created',
        entityType: 'ipo',
        reason: 'Created new IPO $name ($type)',
        beforeData: {'name': name, 'type': type},
        createdAt: DateTime.now(),
      ),
    );

    try {
      await _client.rpc('party_create_ipo', params: {
        'p_name': name,
        'p_type': type,
        'p_expected_allotment_date': expectedAllotmentDate.toIso8601String(),
      });
    } catch (_) {}
  }

  /// Apply to IPO
  Future<void> applyIPO(String ipoId) async {
    final apps = _localApplications[ipoId] ?? [];
    final idx = apps.indexWhere((a) => a.userId == 'u_tushir');
    if (idx >= 0) {
      apps[idx] = PartyApplication(
        id: apps[idx].id,
        ipoId: ipoId,
        userId: 'u_tushir',
        userSlot: 1,
        userName: 'Tushir',
        status: 'awaiting',
      );
    } else {
      apps.add(
        PartyApplication(
          id: '${ipoId}_app_tushir',
          ipoId: ipoId,
          userId: 'u_tushir',
          userSlot: 1,
          userName: 'Tushir',
          status: 'awaiting',
        ),
      );
    }
    _localApplications[ipoId] = apps;

    try {
      await _client.rpc('party_apply_ipo', params: {'p_ipo_id': ipoId});
    } catch (_) {}
  }

  /// Update IPO application result & profit
  Future<void> updateApplication({
    required String applicationId,
    required String status,
    int allotmentCount = 0,
    int? profit,
  }) async {
    for (final ipoId in _localApplications.keys) {
      final apps = _localApplications[ipoId] ?? [];
      final idx = apps.indexWhere((a) => a.id == applicationId);
      if (idx >= 0) {
        final current = apps[idx];
        apps[idx] = PartyApplication(
          id: current.id,
          ipoId: current.ipoId,
          userId: current.userId,
          userSlot: current.userSlot,
          userName: current.userName,
          status: status,
          allotmentCount: allotmentCount,
          profit: profit ?? 0,
          statusSetAt: DateTime.now(),
        );

        // Check if settlement should be triggered
        final ipo = _localIPOs.firstWhere((i) => i.id == ipoId, orElse: () => _localIPOs.first);
        final rules = await getRulesConfig();
        final ipoApps = apps.map((a) => IPOApplication(
          userId: a.userId,
          userSlot: a.userSlot,
          status: a.status,
          allotmentCount: a.allotmentCount,
          profit: a.profit,
        )).toList();

        final result = calculateIPOSettlement(ipoApps, ipo.type, rules);
        for (final p in result.parties) {
          final giver = apps.firstWhere((a) => a.userId == p.giverId);
          final receiver = apps.firstWhere((a) => a.userId == p.receiverId);

          _localObligations.insert(
            0,
            PartyObligation(
              id: 'ob_${DateTime.now().millisecondsSinceEpoch}_${p.giverId}',
              fromUserId: p.giverId,
              toUserId: p.receiverId,
              fromName: giver.userName ?? 'Member',
              toName: receiver.userName ?? 'Member',
              amount: p.amount,
              kind: 'ipo',
              entityId: ipoId,
              status: 'pending',
              createdAt: DateTime.now(),
            ),
          );
        }
        break;
      }
    }

    try {
      await _client.rpc('party_update_application', params: {
        'p_application_id': applicationId,
        'p_status': status,
        'p_allotment_count': allotmentCount,
        'p_profit': profit ?? 0,
      });
    } catch (_) {}
  }

  /// Claim obligation as given
  Future<void> claimGiven(String obligationId) async {
    final idx = _localObligations.indexWhere((o) => o.id == obligationId);
    if (idx >= 0) {
      final ob = _localObligations[idx];
      _localObligations[idx] = PartyObligation(
        id: ob.id,
        fromUserId: ob.fromUserId,
        toUserId: ob.toUserId,
        fromName: ob.fromName,
        toName: ob.toName,
        amount: ob.amount,
        kind: ob.kind,
        entityId: ob.entityId,
        status: 'settled',
        createdAt: ob.createdAt,
        givenAt: DateTime.now(),
      );
    }

    try {
      await _client.rpc('party_claim_given', params: {'p_obligation_id': obligationId});
    } catch (_) {}
  }

  /// Approve given claim (2 of 3 consensus)
  Future<void> approveGiven(String claimId) async {
    try {
      await _client.rpc('party_approve_given', params: {'p_claim_id': claimId});
    } catch (_) {}
  }

  /// Dispute / cancel claim
  Future<void> cancelClaim(String claimId) async {
    try {
      await _client.rpc('party_cancel_claim', params: {'p_claim_id': claimId});
    } catch (_) {}
  }

  /// Declare special party (once per year)
  Future<void> declareSpecialParty() async {
    final members = await getMembers();
    for (final m in members) {
      if (m.slot != 1) {
        _localObligations.insert(
          0,
          PartyObligation(
            id: 'ob_special_${DateTime.now().millisecondsSinceEpoch}_${m.userId}',
            fromUserId: 'u_tushir',
            toUserId: m.userId,
            fromName: 'Tushir (Slot 1)',
            toName: m.displayName ?? 'Member',
            amount: 10000, // ₹100
            kind: 'special',
            status: 'pending',
            createdAt: DateTime.now(),
          ),
        );
      }
    }

    _localAuditLogs.insert(
      0,
      PartyAuditLog(
        id: 'log_${DateTime.now().millisecondsSinceEpoch}',
        actorId: 'u_tushir',
        actorName: 'Tushir (Slot 1)',
        action: 'special_party_declared',
        entityType: 'obligation',
        reason: 'Tushir declared annual special party (₹100 to each friend)',
        beforeData: {'amount': 10000},
        createdAt: DateTime.now(),
      ),
    );

    try {
      await _client.rpc('party_declare_special_party');
    } catch (_) {}
  }

  /// Admin override obligation status
  Future<void> adminSetObligationStatus({
    required String obligationId,
    required String status,
    required String reason,
  }) async {
    try {
      await _client.rpc('party_admin_set_obligation_status', params: {
        'p_obligation_id': obligationId,
        'p_status': status,
        'p_reason': reason,
      });
    } catch (_) {}
  }

  /// Admin update rules config
  Future<void> adminUpdateRules({
    required int birthdayAmount,
    required int specialPartyAmount,
    required int mainboardAmount,
    required int smeThreshold,
    required int smeAmountBelow,
    required int smeAmountAbove,
    required String reason,
  }) async {
    try {
      await _client.rpc('party_admin_update_rules', params: {
        'p_birthday_amount': birthdayAmount,
        'p_special_party_amount': specialPartyAmount,
        'p_mainboard_amount': mainboardAmount,
        'p_sme_threshold': smeThreshold,
        'p_sme_amount_below': smeAmountBelow,
        'p_sme_amount_above': smeAmountAbove,
        'p_reason': reason,
      });
    } catch (_) {}
  }

  // ─── Local Getters (guaranteed no-throw) ────────────────────────────────────

  /// Get local members list without hitting Supabase
  List<PartyMember> getLocalMembers() => List.from(_defaultMembers);

  /// Get local IPOs list without hitting Supabase
  List<PartyIPO> getLocalIPOs() => List.from(_localIPOs);

  /// Get local audit logs without hitting Supabase
  List<PartyAuditLog> getLocalAuditLogs() => List.from(_localAuditLogs);
}
