/// Domain model representing a registered member in the Party module.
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
      userId: json['user_id'] as String,
      slot: json['slot'] as int?,
      role: json['role'] as String? ?? 'member',
      displayName: json['display_name'] as String?,
      username: json['username'] as String?,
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
      id: json['id'] as String,
      name: json['name'] as String,
      birthDay: json['birth_day'] as int? ?? json['day'] as int? ?? 1,
      birthMonth: json['birth_month'] as int? ?? json['month'] as int? ?? 1,
      birthYear: json['birth_year'] as int? ?? json['year'] as int?,
      ownerId: json['owner_id'] as String? ?? json['created_by'] as String? ?? '',
      ownerSlot: json['owner_slot'] as int? ?? 1,
      status: json['status'] as String? ?? 'pending',
      proofStrength: json['proof_strength'] as String? ?? 'weak',
      proofs: json['proofs'] as List? ?? [],
      votes: votesMap,
      createdAt: json['created_at'] != null ? DateTime.parse(json['created_at'] as String) : DateTime.now(),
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
        ? DateTime.parse(json['listing_date'] as String)
        : DateTime.now();

    final allotment = json['expected_allotment_date'] != null
        ? DateTime.parse(json['expected_allotment_date'] as String)
        : listing;

    return PartyIPO(
      id: json['id'] as String,
      name: json['name'] as String,
      type: json['type'] as String? ?? 'mainboard',
      listingDate: listing,
      expectedAllotmentDate: allotment,
      status: json['status'] as String? ?? 'open',
      profit: json['profit'] as int?,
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
      id: json['id'] as String,
      fromUserId: (json['from_user'] ?? json['from_user_id'] ?? '') as String,
      toUserId: (json['to_user'] ?? json['to_user_id'] ?? '') as String,
      fromName: json['from_name'] as String?,
      toName: json['to_name'] as String?,
      amount: (json['amount'] as num?)?.toInt() ?? 0,
      kind: json['kind'] as String? ?? 'birthday',
      entityId: json['entity_id'] as String?,
      refId: json['ref_id'] as String? ?? json['entity_id'] as String? ?? json['id'] as String,
      status: json['status'] as String? ?? 'pending',
      createdAt: json['created_at'] != null ? DateTime.parse(json['created_at'] as String) : DateTime.now(),
      givenAt: json['given_at'] != null ? DateTime.parse(json['given_at'] as String) : null,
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
      id: json['id'] as String,
      actorId: json['actor_id'] as String? ?? '',
      actorName: json['actor_name'] as String?,
      action: json['action'] as String? ?? '',
      entityType: json['entity_type'] as String? ?? '',
      entityId: json['entity_id'] as String?,
      beforeData: json['before_data'] as Map<String, dynamic>?,
      afterData: json['after_data'] as Map<String, dynamic>?,
      reason: json['reason'] as String?,
      createdAt: json['created_at'] != null ? DateTime.parse(json['created_at'] as String) : DateTime.now(),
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
