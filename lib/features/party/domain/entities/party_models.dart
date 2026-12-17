/// Domain model representing a registered member in the Party module.
/// Domain model representing a Party module member slot.
class PartyMember {
  final String userId;
  final int? slot;
  final String role; // 'member', 'admin'
  final String? displayName;
  final String? username;

  PartyMember({
    required this.userId,
    this.slot,
    required this.role,
    this.displayName,
    this.username,
  });

  factory PartyMember.fromJson(Map<String, dynamic> json) {
    return PartyMember(
      userId: (json['user_id'] ?? json['id'] ?? '').toString(),
      slot: (json['slot'] as num?)?.toInt(),
      role: json['role']?.toString() ?? 'member',
      displayName: json['display_name']?.toString(),
      username: json['username']?.toString(),
    );
  }
}

class PartyPerson {
  final String id;
  final String name;
  final int birthDay;
  final int birthMonth;
  final int? birthYear;
  final String ownerId;
  final int ownerSlot;
  final String status; // 'pending', 'approved', 'rejected'
  final String proofStrength; // 'strong', 'weak', 'none'
  final List<dynamic> proofs;
  final Map<String, String> votes;
  final DateTime createdAt;

  int get day => birthDay;
  int get month => birthMonth;
  int? get year => birthYear;

  PartyPerson({
    required this.id,
    required this.name,
    required this.birthDay,
    required this.birthMonth,
    this.birthYear,
    required this.ownerId,
    this.ownerSlot = 1,
    required this.status,
    this.proofStrength = 'weak',
    this.proofs = const [],
    this.votes = const {},
    required this.createdAt,
  });

  factory PartyPerson.fromJson(Map<String, dynamic> json) {
    final votesMap = <String, String>{};
    if (json['votes'] is Map) {
      (json['votes'] as Map).forEach((k, v) => votesMap[k.toString()] = v.toString());
    }

    return PartyPerson(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? 'Person').toString(),
      birthDay: (json['birth_day'] as num?)?.toInt() ?? (json['day'] as num?)?.toInt() ?? 1,
      birthMonth: (json['birth_month'] as num?)?.toInt() ?? (json['month'] as num?)?.toInt() ?? 1,
      birthYear: (json['birth_year'] as num?)?.toInt() ?? (json['year'] as num?)?.toInt(),
      ownerId: (json['owner_id'] ?? json['created_by'] ?? '').toString(),
      ownerSlot: (json['owner_slot'] as num?)?.toInt() ?? 1,
      status: json['status']?.toString() ?? 'pending',
      proofStrength: json['proof_strength']?.toString() ?? 'weak',
      proofs: json['proofs'] is List ? json['proofs'] as List : const [],
      votes: votesMap,
      createdAt: json['created_at'] != null
          ? (DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now())
          : DateTime.now(),
    );
  }
}

class PartyIPO {
  final String id;
  final String name;
  final String type; // 'mainboard', 'sme'
  final DateTime listingDate;
  final DateTime expectedAllotmentDate;
  final String status; // 'open', 'settled'
  final int? profit; // in paise

  bool get isSME => type.toLowerCase() == 'sme';

  PartyIPO({
    required this.id,
    required this.name,
    required this.type,
    required this.listingDate,
    DateTime? expectedAllotmentDate,
    required this.status,
    this.profit,
  }) : expectedAllotmentDate = expectedAllotmentDate ?? listingDate;

  factory PartyIPO.fromJson(Map<String, dynamic> json) {
    final listing = json['listing_date'] != null
        ? (DateTime.tryParse(json['listing_date'].toString()) ?? DateTime.now())
        : DateTime.now();

    final allotment = json['expected_allotment_date'] != null
        ? (DateTime.tryParse(json['expected_allotment_date'].toString()) ?? listing)
        : listing;

    return PartyIPO(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? 'IPO').toString(),
      type: json['type']?.toString() ?? 'mainboard',
      listingDate: listing,
      expectedAllotmentDate: allotment,
      status: json['status']?.toString() ?? 'open',
      profit: (json['profit'] as num?)?.toInt(),
    );
  }
}

class PartyClaim {
  final String id;
  final String obligationId;
  final String claimedBy;
  final String? claimedByName;
  final DateTime claimedAt;
  final String status; // 'active', 'cancelled', 'settled'
  final List<String> approvals;

  PartyClaim({
    required this.id,
    required this.obligationId,
    required this.claimedBy,
    this.claimedByName,
    required this.claimedAt,
    required this.status,
    this.approvals = const [],
  });

  dynamic operator [](String key) {
    switch (key) {
      case 'id':
        return id;
      case 'obligation_id':
        return obligationId;
      case 'claimed_by':
        return claimedBy;
      case 'claimed_by_name':
        return claimedByName;
      case 'status':
        return status;
      case 'approvals':
        return approvals;
      default:
        return null;
    }
  }

  factory PartyClaim.fromJson(Map<String, dynamic> json) {
    return PartyClaim(
      id: json['id'] as String,
      obligationId: json['obligation_id'] as String? ?? '',
      claimedBy: json['claimed_by'] as String? ?? '',
      claimedByName: json['claimed_by_name'] as String?,
      claimedAt: json['claimed_at'] != null ? DateTime.parse(json['claimed_at'] as String) : DateTime.now(),
      status: json['status'] as String? ?? 'active',
      approvals: (json['approvals'] as List? ?? []).map((e) => e.toString()).toList(),
    );
  }
}

class PartyObligation {
  final String id;
  final String fromUserId;
  final String toUserId;
  final String? fromName;
  final String? toName;
  final int amount; // in paise
  final String kind; // 'ipo', 'birthday', 'special'
  final String? entityId; // IPO ID or Person ID
  final String refId;
  final String status; // 'pending', 'given', 'approved'
  final DateTime createdAt;
  final DateTime? givenAt;
  final PartyClaim? activeClaim;

  String get fromUser => fromUserId;
  String get toUser => toUserId;
  bool get isSettled => status == 'given' || status == 'approved';
  bool get hasActiveClaim => activeClaim != null;

  PartyObligation({
    required this.id,
    required this.fromUserId,
    required this.toUserId,
    this.fromName,
    this.toName,
    required this.amount,
    required this.kind,
    this.entityId,
    String? refId,
    required this.status,
    required this.createdAt,
    this.givenAt,
    this.activeClaim,
  }) : refId = refId ?? entityId ?? id;

  factory PartyObligation.fromJson(Map<String, dynamic> json) {
    PartyClaim? claim;
    if (json['active_claim'] != null && json['active_claim'] is Map) {
      claim = PartyClaim.fromJson(json['active_claim'] as Map<String, dynamic>);
    }

    return PartyObligation(
      id: (json['id'] ?? '').toString(),
      fromUserId: (json['from_user'] ??
              json['from_user_id'] ??
              json['from_slot'] ??
              json['giver_id'] ??
              json['giver_slot'] ??
              '')
          .toString(),
      toUserId: (json['to_user'] ??
              json['to_user_id'] ??
              json['to_slot'] ??
              json['receiver_id'] ??
              json['receiver_slot'] ??
              'group')
          .toString(),
      fromName: json['from_name']?.toString(),
      toName: json['to_name']?.toString(),
      amount: (json['amount'] as num?)?.toInt() ?? 0,
      kind: json['kind']?.toString() ?? 'birthday',
      entityId: json['entity_id']?.toString(),
      refId: (json['ref_id'] ?? json['entity_id'] ?? json['id'] ?? '').toString(),
      status: json['status']?.toString() ?? 'pending',
      createdAt: json['created_at'] != null
          ? (DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now())
          : DateTime.now(),
      givenAt: json['given_at'] != null ? DateTime.tryParse(json['given_at'].toString()) : null,
      activeClaim: claim,
    );
  }
}

class PartyApplication {
  final String id;
  final String ipoId;
  final String userId;
  final int userSlot;
  final String? userName;
  final String status; // 'awaiting', 'allotted', 'not_allotted'
  final int allotmentCount;
  final int profit; // in paise
  final DateTime? statusSetAt;
  final DateTime? profitSetAt;

  PartyApplication({
    required this.id,
    required this.ipoId,
    required this.userId,
    required this.userSlot,
    this.userName,
    required this.status,
    this.allotmentCount = 0,
    this.profit = 0,
    this.statusSetAt,
    this.profitSetAt,
  });

  factory PartyApplication.fromJson(Map<String, dynamic> json) {
    return PartyApplication(
      id: json['id'] as String,
      ipoId: json['ipo_id'] as String? ?? '',
      userId: json['user_id'] as String? ?? '',
      userSlot: json['user_slot'] as int? ?? 1,
      userName: json['user_name'] as String?,
      status: json['status'] as String? ?? 'awaiting',
      allotmentCount: json['allotment_count'] as int? ?? 0,
      profit: json['profit'] as int? ?? 0,
      statusSetAt: json['status_set_at'] != null ? DateTime.parse(json['status_set_at'] as String) : null,
      profitSetAt: json['profit_set_at'] != null ? DateTime.parse(json['profit_set_at'] as String) : null,
    );
  }
}

class PartyAuditLog {
  final String id;
  final String actorId;
  final String? actorName;
  final String action;
  final String entityType;
  final String? entityId;
  final Map<String, dynamic>? beforeData;
  final Map<String, dynamic>? afterData;
  final String? reason;
  final DateTime createdAt;

  String get entity => entityType;

  PartyAuditLog({
    required this.id,
    required this.actorId,
    this.actorName,
    required this.action,
    required this.entityType,
    this.entityId,
    this.beforeData,
    this.afterData,
    this.reason,
    required this.createdAt,
  });

  factory PartyAuditLog.fromJson(Map<String, dynamic> json) {
    return PartyAuditLog(
      id: (json['id'] ?? '').toString(),
      actorId: (json['actor_id'] ?? json['user_id'] ?? '').toString(),
      actorName: json['actor_name']?.toString(),
      action: json['action']?.toString() ?? '',
      entityType: json['entity_type']?.toString() ?? 'party',
      entityId: json['entity_id']?.toString(),
      beforeData: json['before_data'] is Map ? Map<String, dynamic>.from(json['before_data'] as Map) : null,
      afterData: json['after_data'] is Map ? Map<String, dynamic>.from(json['after_data'] as Map) : null,
      reason: json['reason']?.toString() ?? json['details']?.toString(),
      createdAt: json['created_at'] != null
          ? (DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now())
          : DateTime.now(),
    );
  }
}

class PartyMemberSummary {
  final String name;
  final int slot;
  final int bdayOwed; // in paise
  final int bdayCount;
  final int ipoOwed; // in paise
  final int ipoCount;
  final int totalOwed; // in paise
  final int totalCount;

  const PartyMemberSummary({
    required this.name,
    required this.slot,
    this.bdayOwed = 0,
    this.bdayCount = 0,
    this.ipoOwed = 0,
    this.ipoCount = 0,
    this.totalOwed = 0,
    this.totalCount = 0,
  });
}

class PartyDashboardData {
  final int groupTotalPaise;
  final int pendingTreatsCount;
  final int birthdayObligationsCount;
  final int birthdayObligationsPaise;
  final int ipoObligationsCount;
  final int ipoObligationsPaise;
  final List<PartyPerson> upcomingBirthdays;
  final List<PartyObligation> activeObligations;
  final List<PartyPerson> needsVotePersons;
  final List<PartyIPO> recentIPOs;
  final List<PartyMemberSummary> memberSummaries;
  final int? userSlot;

  int get totalDue => groupTotalPaise;
  int get bdayCount => birthdayObligationsCount;
  int get bdayTotal => birthdayObligationsPaise;
  int get ipoCount => ipoObligationsCount;
  int get ipoTotal => ipoObligationsPaise;
  int get pendingTreatCount => pendingTreatsCount;
  int get needsVoteCount => needsVotePersons.length;
  int get awaitingProfitCount => recentIPOs.where((i) => i.profit == null).length;
  int get totalOutstanding => groupTotalPaise;

  PartyDashboardData({
    required this.groupTotalPaise,
    required this.pendingTreatsCount,
    required this.birthdayObligationsCount,
    required this.birthdayObligationsPaise,
    required this.ipoObligationsCount,
    required this.ipoObligationsPaise,
    required this.upcomingBirthdays,
    required this.activeObligations,
    required this.needsVotePersons,
    required this.recentIPOs,
    this.memberSummaries = const [],
    this.userSlot,
  });
}
