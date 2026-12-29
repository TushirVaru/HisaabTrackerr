import '../domain/entities/party_models.dart';
import '../domain/party_logic.dart';
import 'party_api_client.dart';
import 'party_token_storage.dart';

/// Single boundary that talks to the PartyTracker website API and converts
/// money units (server: whole rupees ↔ Flutter `Money.format`: paise × 100).
class PartyApiRepository {
  final PartyApiClient _client;

  PartyApiRepository(this._client);

  /// Convert whole rupees from the API into paise for Flutter UI models.
  static int rupeesToPaise(dynamic value, {int fallbackPaise = 0}) {
    if (value is num) return (value.toDouble() * 100).round();
    if (value is String) {
      final parsed = double.tryParse(value.trim());
      if (parsed != null) return (parsed * 100).round();
    }
    return fallbackPaise;
  }

  /// Convert paise from Flutter models into whole rupees for the API.
  static int paiseToRupees(int paise) => (paise / 100).round();

  Future<({String token, PartySessionUser user})> login({
    required String username,
    required String password,
  }) async {
    final res = await _client.post(
      '/login',
      auth: false,
      body: {
        'username': username.trim(),
        'password': password,
      },
    );
    final token = (res['token'] ?? '').toString();
    final userJson = res['user'];
    if (token.isEmpty || userJson is! Map<String, dynamic>) {
      throw const PartyApiException('Invalid login response from server.');
    }
    return (token: token, user: PartySessionUser.fromJson(userJson));
  }

  Future<void> forgotPassword({required String username}) async {
    await _client.post(
      '/forgot-password',
      auth: false,
      body: {'username': username.trim()},
    );
  }

  Future<void> resetPassword({
    required String username,
    required String code,
    required String newPassword,
  }) async {
    await _client.post(
      '/reset-password',
      auth: false,
      body: {
        'username': username.trim(),
        'code': code.trim(),
        'newPassword': newPassword,
      },
    );
  }

  Future<PartyRulesConfig> fetchRulesConfig() async {
    final res = await _client.get('/rules-config');
    final cfg = res['config'] is Map<String, dynamic>
        ? res['config'] as Map<String, dynamic>
        : const <String, dynamic>{};
    return PartyRulesConfig(
      mainboardAmount: rupeesToPaise(cfg['mainboard_amount'], fallbackPaise: 500000),
      smeThreshold: rupeesToPaise(cfg['sme_threshold'], fallbackPaise: 10000000),
      smeAmountBelow: rupeesToPaise(cfg['sme_amount_below'], fallbackPaise: 500000),
      smeAmountAbove: rupeesToPaise(cfg['sme_amount_above'], fallbackPaise: 1000000),
      birthdayAmount: rupeesToPaise(cfg['birthday_amount'], fallbackPaise: 1000000),
      specialPartyAmount: rupeesToPaise(cfg['special_party_amount'], fallbackPaise: 2000000),
    );
  }

  Future<List<PartyObligation>> fetchObligations() async {
    final res = await _client.get('/obligations');
    final rows = res['obligations'] is List ? res['obligations'] as List : const [];
    return rows
        .whereType<Map>()
        .map((e) => mapObligationFromApi(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<List<PartyPerson>> fetchPersons() async {
    final res = await _client.get('/persons');
    final rows = res['persons'] is List ? res['persons'] as List : const [];
    return rows
        .whereType<Map>()
        .map((e) => mapPersonFromApi(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<List<PartyIPO>> fetchIPOs() async {
    final res = await _client.get('/ipos');
    final rows = res['ipos'] is List ? res['ipos'] as List : const [];
    return rows
        .whereType<Map>()
        .map((e) => mapIpoFromApi(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<List<PartyApplication>> fetchIpoApplications(String ipoId) async {
    final res = await _client.get('/ipos/$ipoId');
    final ipo = res['ipo'];
    if (ipo is! Map<String, dynamic>) return const [];
    final apps = ipo['applications'] is List ? ipo['applications'] as List : const [];
    return apps
        .whereType<Map>()
        .map((e) => mapApplicationFromApi(Map<String, dynamic>.from(e), ipoId))
        .toList();
  }

  Future<List<PartyAuditLog>> fetchAuditLogs() async {
    final res = await _client.get('/logs');
    final rows = res['logs'] is List ? res['logs'] as List : const [];
    return rows
        .whereType<Map>()
        .map((e) => mapAuditLogFromApi(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<void> addPerson({
    required int whichMember,
    required String name,
    required int birthDay,
    required int birthMonth,
    int? birthYear,
    List<Map<String, dynamic>> proofs = const [],
  }) async {
    await _client.post('/persons', body: {
      'whichMember': whichMember,
      'name': name.trim(),
      'birthDay': birthDay,
      'birthMonth': birthMonth,
      if (birthYear != null) 'birthYear': birthYear,
      'proofs': proofs,
    });
  }

  Future<void> votePerson({required String personId, required String vote}) async {
    await _client.post('/persons/$personId/vote', body: {'vote': vote});
  }

  Future<void> createIPO({
    required String name,
    required String type,
    required DateTime expectedAllotmentDate,
    bool applied = false,
  }) async {
    await _client.post('/ipos', body: {
      'name': name.trim(),
      'type': type,
      'expectedAllotmentDate': expectedAllotmentDate.toIso8601String().split('T').first,
      'applied': applied,
    });
  }

  Future<void> applyIPO(String ipoId) async {
    await _client.post('/ipos/$ipoId/apply');
  }

  Future<void> updateApplication({
    required String applicationId,
    required String status,
    int allotmentCount = 0,
    int? profitRupees,
  }) async {
    await _client.patch('/applications/$applicationId', body: {
      'status': status,
      'allotmentCount': allotmentCount,
      if (profitRupees != null) 'profit': profitRupees,
    });
  }

  Future<void> claimGiven(String obligationId) async {
    await _client.post('/obligations/$obligationId/claim-given');
  }

  Future<void> approveGiven(String obligationId) async {
    await _client.post('/obligations/$obligationId/approve-given');
  }

  Future<void> cancelClaim(String obligationId) async {
    await _client.post('/obligations/$obligationId/cancel-claim');
  }

  Future<void> declareSpecialParty() async {
    await _client.post('/profile/special-party');
  }

  // ---- Pure static mappers matching netlify/functions/api.ts shapes ----

  static PartyObligation mapObligationFromApi(Map<String, dynamic> m) {
    final fromObj = m['from'] is Map ? m['from'] as Map : null;
    final toObj = m['to'] is Map ? m['to'] as Map : null;
    final fromId = (m['from_user'] ?? fromObj?['id'] ?? '').toString();
    final toId = (m['to_user'] ?? toObj?['id'] ?? 'group').toString();

    String? displayFrom(Map? obj) {
      if (obj == null) return null;
      final dn = obj['display_name']?.toString().trim();
      if (dn != null && dn.isNotEmpty) return dn;
      final un = obj['username']?.toString().trim();
      if (un != null && un.isNotEmpty) return un;
      return null;
    }

    PartyClaim? claim;
    final claimJson = m['claim'];
    if (claimJson is Map<String, dynamic>) {
      final approvalsRaw = m['approvals'] is List ? m['approvals'] as List : const [];
      claim = PartyClaim(
        // Website API keys claim/approve/cancel routes by obligationId.
        id: (m['id'] ?? claimJson['obligation_id'] ?? '').toString(),
        obligationId: (claimJson['obligation_id'] ?? m['id'] ?? '').toString(),
        claimedBy: (claimJson['claimed_by'] ?? '').toString(),
        claimedByName: claimJson['claimed_by_name']?.toString(),
        claimedAt: claimJson['claimed_at'] != null
            ? (DateTime.tryParse(claimJson['claimed_at'].toString()) ?? DateTime.now())
            : DateTime.now(),
        status: 'active',
        approvals: approvalsRaw
            .whereType<Map>()
            .map((a) => (a['approver_id'] ?? '').toString())
            .where((id) => id.isNotEmpty)
            .toList(),
      );
    }

    return PartyObligation(
      id: (m['id'] ?? '').toString(),
      fromUserId: fromId,
      toUserId: toId,
      fromName: displayFrom(fromObj) ?? m['from_name']?.toString(),
      toName: displayFrom(toObj) ?? m['to_name']?.toString() ?? (toId == 'group' ? 'Group' : null),
      amount: rupeesToPaise(m['amount']),
      kind: (m['kind'] ?? 'birthday').toString(),
      entityId: m['ref_id']?.toString(),
      refId: (m['ref_id'] ?? m['id'] ?? '').toString(),
      status: (m['status'] ?? 'pending').toString(),
      createdAt: m['created_at'] != null
          ? (DateTime.tryParse(m['created_at'].toString()) ?? DateTime.now())
          : DateTime.now(),
      givenAt: m['given_at'] != null ? DateTime.tryParse(m['given_at'].toString()) : null,
      activeClaim: claim,
    );
  }

  static PartyPerson mapPersonFromApi(Map<String, dynamic> m) {
    final votesMap = <String, String>{};
    final votesRaw = m['votes'];
    if (votesRaw is List) {
      for (final item in votesRaw) {
        if (item is Map) {
          // Server netlify/functions/api.ts writes { voter_slot, vote, voted_at }.
          final key = (item['voter_slot'] ?? item['slot'] ?? item['user_id'] ?? '').toString();
          final val = item['vote']?.toString() ?? '';
          if (key.isNotEmpty && val.isNotEmpty) votesMap[key] = val;
        }
      }
    } else if (votesRaw is Map) {
      votesRaw.forEach((k, v) => votesMap[k.toString()] = v.toString());
    }

    return PartyPerson(
      id: (m['id'] ?? '').toString(),
      name: (m['name'] ?? 'Person').toString(),
      birthDay: (m['birth_day'] as num?)?.toInt() ?? 1,
      birthMonth: (m['birth_month'] as num?)?.toInt() ?? 1,
      birthYear: (m['birth_year'] as num?)?.toInt(),
      ownerId: (m['owner_id'] ?? m['created_by'] ?? '').toString(),
      ownerSlot: (m['owner_slot'] as num?)?.toInt() ?? 1,
      status: (m['status'] ?? 'pending').toString(),
      proofStrength: (m['proof_strength'] ?? 'weak').toString(),
      proofs: m['proofs'] is List ? m['proofs'] as List : const [],
      votes: votesMap,
      createdAt: m['created_at'] != null
          ? (DateTime.tryParse(m['created_at'].toString()) ?? DateTime.now())
          : DateTime.now(),
    );
  }

  static PartyIPO mapIpoFromApi(Map<String, dynamic> m) {
    final allotment = m['expected_allotment_date'] != null
        ? (DateTime.tryParse(m['expected_allotment_date'].toString()) ?? DateTime.now())
        : DateTime.now();
    final listing = m['listing_date'] != null
        ? (DateTime.tryParse(m['listing_date'].toString()) ?? allotment)
        : allotment;

    return PartyIPO(
      id: (m['id'] ?? '').toString(),
      name: (m['name'] ?? 'IPO').toString(),
      type: (m['type'] ?? 'mainboard').toString(),
      listingDate: listing,
      expectedAllotmentDate: allotment,
      status: (m['status'] ?? 'open').toString(),
      profit: m['profit'] is num ? rupeesToPaise(m['profit']) : null,
    );
  }

  static PartyApplication mapApplicationFromApi(Map<String, dynamic> m, String fallbackIpoId) {
    final userObj = m['user'] is Map ? m['user'] as Map : null;
    final userName = userObj?['display_name']?.toString().trim().isNotEmpty == true
        ? userObj!['display_name'].toString().trim()
        : userObj?['username']?.toString();
    return PartyApplication(
      id: (m['id'] ?? '').toString(),
      ipoId: (m['ipo_id'] ?? fallbackIpoId).toString(),
      userId: (m['user_id'] ?? userObj?['id'] ?? '').toString(),
      userSlot: (userObj?['slot'] as num?)?.toInt() ?? (m['user_slot'] as num?)?.toInt() ?? 1,
      userName: userName,
      status: (m['status'] ?? 'awaiting').toString(),
      allotmentCount: (m['allotment_count'] as num?)?.toInt() ?? 0,
      profit: rupeesToPaise(m['profit']),
      statusSetAt: m['status_set_at'] != null ? DateTime.tryParse(m['status_set_at'].toString()) : null,
      profitSetAt: m['profit_set_at'] != null ? DateTime.tryParse(m['profit_set_at'].toString()) : null,
    );
  }

  static PartyAuditLog mapAuditLogFromApi(Map<String, dynamic> m) {
    final actorObj = m['actor'] is Map ? m['actor'] as Map : null;
    final actorId = actorObj?['id']?.toString() ?? (m['actor'] is String ? m['actor'].toString() : '');
    final actorName = actorObj?['display_name']?.toString().trim().isNotEmpty == true
        ? actorObj!['display_name'].toString().trim()
        : actorObj?['username']?.toString();

    return PartyAuditLog(
      id: (m['id'] ?? '').toString(),
      actorId: actorId,
      actorName: actorName,
      action: (m['action'] ?? '').toString(),
      // Server audit_logs rows use `entity` and `reason`.
      entityType: (m['entity'] ?? m['entity_type'] ?? 'party').toString(),
      entityId: m['entity_id']?.toString(),
      beforeData: m['before'] is Map ? Map<String, dynamic>.from(m['before'] as Map) : null,
      afterData: m['after'] is Map ? Map<String, dynamic>.from(m['after'] as Map) : null,
      reason: m['reason']?.toString(),
      createdAt: m['created_at'] != null
          ? (DateTime.tryParse(m['created_at'].toString()) ?? DateTime.now())
          : DateTime.now(),
    );
  }
}
