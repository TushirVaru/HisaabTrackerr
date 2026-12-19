/// Domain model representing a shared expense group in the Split module.
class SplitGroup {
  final String id;
  final String name;
  final String type; // 'home', 'trip', 'couple', 'other'
  final String defaultCurrency;
  final bool simplifyDebts;
  final String inviteCode;
  final String? coverPath;
  final String? createdBy;
  final DateTime createdAt;
  final DateTime? deletedAt;

  String get inviteLink => 'hisaabtrackerr://split/join?code=$inviteCode';

  const SplitGroup({
    required this.id,
    required this.name,
    this.type = 'other',
    this.defaultCurrency = 'INR',
    this.simplifyDebts = true,
    this.inviteCode = '',
    this.coverPath,
    this.createdBy,
    required this.createdAt,
    this.deletedAt,
  });

  factory SplitGroup.fromJson(Map<String, dynamic> json) {
    final rawId = json['id'] as String;
    return SplitGroup(
      id: rawId,
      name: json['name'] as String,
      type: json['type'] as String? ?? 'other',
      defaultCurrency: json['default_currency'] as String? ?? 'INR',
      simplifyDebts: json['simplify_debts'] as bool? ?? true,
      inviteCode: json['invite_code'] as String? ?? (rawId.length >= 8 ? rawId.substring(0, 8).toUpperCase() : rawId.toUpperCase()),
      coverPath: json['cover_path'] as String?,
      createdBy: json['created_by'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String),
      deletedAt: json['deleted_at'] != null ? DateTime.parse(json['deleted_at'] as String) : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'type': type,
      'default_currency': defaultCurrency,
      'simplify_debts': simplifyDebts,
      'invite_code': inviteCode,
      'cover_path': coverPath,
      'created_by': createdBy,
      'created_at': createdAt.toIso8601String(),
      'deleted_at': deletedAt?.toIso8601String(),
    };
  }
}

class SplitGroupMember {
  final String id;
  final String groupId;
  final String? userId;
  final String? placeholderName;
  final String name;
  final String? username;
  final String? invitedEmail;
  final DateTime joinedAt;
  final DateTime? leftAt;

  bool get isPlaceholder => userId == null || userId!.isEmpty || placeholderName != null;

  const SplitGroupMember({
    required this.id,
    required this.groupId,
    this.userId,
    this.placeholderName,
    required this.name,
    this.username,
    this.invitedEmail,
    required this.joinedAt,
    this.leftAt,
  });

  factory SplitGroupMember.fromJson(Map<String, dynamic> json) {
    return SplitGroupMember(
      id: json['id'] as String,
      groupId: json['group_id'] as String? ?? '',
      userId: json['user_id'] as String?,
      placeholderName: json['placeholder_name'] as String?,
      name: (json['display_name'] ?? json['name'] ?? json['placeholder_name'] ?? 'Member') as String,
      username: json['username'] as String?,
      invitedEmail: json['invited_email'] as String?,
      joinedAt: json['joined_at'] != null ? DateTime.parse(json['joined_at'] as String) : DateTime.now(),
      leftAt: json['left_at'] != null ? DateTime.parse(json['left_at'] as String) : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'group_id': groupId,
      'user_id': userId,
      'placeholder_name': placeholderName,
      'name': name,
      'invited_email': invitedEmail,
      'joined_at': joinedAt.toIso8601String(),
      'left_at': leftAt?.toIso8601String(),
    };
  }
}

class SplitExpense {
  final String id;
  final String groupId;
  final String description;
  final int total; // in minor units (paise)
  final String currency;
  final DateTime expenseDate;
  final String? category;
  final String? notes;
  final String? receiptPath;
  final String splitType;
  final String? createdBy;
  final DateTime createdAt;
  final String? updatedBy;
  final DateTime? updatedAt;
  final DateTime? deletedAt;
  final String? recurringId;
  final List<SplitExpensePayer> payers;
  final List<SplitExpenseShare> shares;

  const SplitExpense({
    required this.id,
    required this.groupId,
    required this.description,
    required this.total,
    this.currency = 'INR',
    required this.expenseDate,
    this.category,
    this.notes,
    this.receiptPath,
    required this.splitType,
    this.createdBy,
    required this.createdAt,
    this.updatedBy,
    this.updatedAt,
    this.deletedAt,
    this.recurringId,
    this.payers = const [],
    this.shares = const [],
  });

  factory SplitExpense.fromJson(Map<String, dynamic> json) {
    final payersRaw = json['payers'] as List? ?? [];
    final sharesRaw = json['shares'] as List? ?? [];

    return SplitExpense(
      id: json['id'] as String,
      groupId: json['group_id'] as String? ?? '',
      description: json['description'] as String? ?? '',
      total: ((json['total'] ?? json['amount']) as num?)?.toInt() ?? 0,
      currency: json['currency'] as String? ?? 'INR',
      expenseDate: json['expense_date'] != null
          ? DateTime.parse(json['expense_date'] as String)
          : DateTime.now(),
      category: json['category'] as String?,
      notes: json['notes'] as String?,
      receiptPath: json['receipt_path'] as String?,
      splitType: json['split_type'] as String? ?? 'equal',
      createdBy: json['created_by'] as String?,
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'] as String)
          : DateTime.now(),
      updatedBy: json['updated_by'] as String?,
      updatedAt: json['updated_at'] != null ? DateTime.parse(json['updated_at'] as String) : null,
      deletedAt: json['deleted_at'] != null ? DateTime.parse(json['deleted_at'] as String) : null,
      recurringId: json['recurring_id'] as String?,
      payers: payersRaw.map((p) => SplitExpensePayer.fromJson(p as Map<String, dynamic>)).toList(),
      shares: sharesRaw.map((s) => SplitExpenseShare.fromJson(s as Map<String, dynamic>)).toList(),
    );
  }
}

class SplitExpensePayer {
  final String expenseId;
  final String memberId;
  final int paid; // in minor units
  final String? payerName;

  String get name => payerName ?? memberId;

  const SplitExpensePayer({
    required this.expenseId,
    required this.memberId,
    required this.paid,
    this.payerName,
  });

  factory SplitExpensePayer.fromJson(Map<String, dynamic> json) {
    return SplitExpensePayer(
      expenseId: json['expense_id'] as String? ?? '',
      memberId: json['member_id'] as String,
      paid: ((json['paid'] ?? json['amount']) as num).toInt(),
      payerName: json['name'] as String? ?? json['display_name'] as String? ?? json['placeholder_name'] as String?,
    );
  }
}

class SplitExpenseShare {
  final String expenseId;
  final String memberId;
  final int owed; // in minor units
  final double? inputPercent;
  final double? inputShares;
  final int? inputAdjust;

  const SplitExpenseShare({
    required this.expenseId,
    required this.memberId,
    required this.owed,
    this.inputPercent,
    this.inputShares,
    this.inputAdjust,
  });

  factory SplitExpenseShare.fromJson(Map<String, dynamic> json) {
    return SplitExpenseShare(
      expenseId: json['expense_id'] as String? ?? '',
      memberId: json['member_id'] as String,
      owed: ((json['owed'] ?? json['amount']) as num).toInt(),
      inputPercent: (json['input_percent'] as num?)?.toDouble(),
      inputShares: (json['input_shares'] as num?)?.toDouble(),
      inputAdjust: (json['input_adjust'] as num?)?.toInt(),
    );
  }
}

class SplitGroupBalance {
  final String memberId;
  final String displayName;
  final int net; // in minor units (positive = owed money, negative = owes money)
  final String currency;

  const SplitGroupBalance({
    required this.memberId,
    required this.displayName,
    required this.net,
    this.currency = 'INR',
  });

  factory SplitGroupBalance.fromJson(Map<String, dynamic> json) {
    return SplitGroupBalance(
      memberId: json['member_id'] as String,
      displayName: (json['display_name'] ?? json['name'] ?? 'Member') as String,
      net: (json['net'] as num?)?.toInt() ?? 0,
      currency: json['currency'] as String? ?? 'INR',
    );
  }
}

class SplitSettlement {
  final String id;
  final String groupId;
  final String fromMember;
  final String toMember;
  final String? fromName;
  final String? toName;
  final int amount; // in minor units
  final String currency;
  final DateTime paidOn;
  final String? method;
  final String? note;
  final String? createdBy;
  final DateTime createdAt;
  final DateTime? deletedAt;

  const SplitSettlement({
    required this.id,
    required this.groupId,
    required this.fromMember,
    required this.toMember,
    this.fromName,
    this.toName,
    required this.amount,
    this.currency = 'INR',
    required this.paidOn,
    this.method,
    this.note,
    this.createdBy,
    required this.createdAt,
    this.deletedAt,
  });

  factory SplitSettlement.fromJson(Map<String, dynamic> json) {
    return SplitSettlement(
      id: json['id'] as String,
      groupId: json['group_id'] as String? ?? '',
      fromMember: json['from_member'] as String,
      toMember: json['to_member'] as String,
      fromName: json['from_name'] as String?,
      toName: json['to_name'] as String?,
      amount: (json['amount'] as num).toInt(),
      currency: json['currency'] as String? ?? 'INR',
      paidOn: json['paid_on'] != null ? DateTime.parse(json['paid_on'] as String) : DateTime.now(),
      method: json['method'] as String?,
      note: json['note'] as String?,
      createdBy: json['created_by'] as String?,
      createdAt: json['created_at'] != null ? DateTime.parse(json['created_at'] as String) : DateTime.now(),
      deletedAt: json['deleted_at'] != null ? DateTime.parse(json['deleted_at'] as String) : null,
    );
  }
}

class SplitFriend {
  final String id;
  final String userA;
  final String userB;
  final String otherUserId;
  final String name;
  final String? username;
  final String? email;
  final String? avatarUrl;
  final int netBalance; // positive = they owe you, negative = you owe them
  final String currency;
  final String status;
  final bool isIncoming;
  final bool? _isPending;

  String get userId => otherUserId;
  String get displayName => name;
  bool get isPending => _isPending ?? (status == 'pending');
  bool get isAccepted => status == 'accepted';

  const SplitFriend({
    this.id = '',
    this.userA = '',
    this.userB = '',
    String? otherUserId,
    String? userId,
    String? name,
    String? displayName,
    this.username,
    this.email,
    this.avatarUrl,
    this.netBalance = 0,
    this.currency = 'INR',
    this.status = 'accepted',
    this.isIncoming = false,
    bool? isPending,
  })  : otherUserId = otherUserId ?? userId ?? '',
        name = name ?? displayName ?? 'Friend',
        _isPending = isPending;

  factory SplitFriend.fromJson(
    Map<String, dynamic> json, {
    String? currentUserId,
    String? currentUserEmail,
  }) {
    final rowUserId = json['user_id']?.toString() ?? '';
    final rowFriendId = json['friend_id']?.toString() ?? '';
    final rowContact = json['contact_info']?.toString() ?? '';
    final matchesByEmail = currentUserEmail != null &&
        currentUserEmail.isNotEmpty &&
        rowContact.trim().toLowerCase() == currentUserEmail.trim().toLowerCase();
    final incoming = currentUserId != null &&
        currentUserId.isNotEmpty &&
        rowUserId != currentUserId &&
        (rowFriendId == currentUserId || matchesByEmail);
    final resolvedOtherId = incoming
        ? rowUserId
        : (rowFriendId.isNotEmpty
            ? rowFriendId
            : (json['other_user_id']?.toString() ?? ''));

    return SplitFriend(
      id: json['id']?.toString() ?? '',
      userA: json['user_a']?.toString() ?? rowUserId,
      userB: json['user_b']?.toString() ?? rowFriendId,
      otherUserId: resolvedOtherId,
      name: json['resolved_name']?.toString() ??
          json['friend_name']?.toString() ??
          json['name']?.toString() ??
          json['display_name']?.toString() ??
          'Friend',
      username: json['resolved_username']?.toString() ?? json['username']?.toString(),
      email: json['resolved_email']?.toString() ??
          json['email']?.toString() ??
          json['contact_info']?.toString(),
      avatarUrl: json['avatar_url']?.toString(),
      netBalance: (json['net_balance'] as num?)?.toInt() ?? 0,
      currency: json['currency']?.toString() ?? 'INR',
      status: json['status']?.toString() ?? 'accepted',
      isIncoming: incoming,
      isPending: json['status'] == 'pending',
    );
  }
}

class SplitActivity {
  final String id;
  final String? groupId;
  final String actor;
  final String actorName;
  final String type;
  final String? entityId;
  final Map<String, dynamic>? payload;
  final DateTime createdAt;

  const SplitActivity({
    required this.id,
    this.groupId,
    required this.actor,
    required this.actorName,
    required this.type,
    this.entityId,
    this.payload,
    required this.createdAt,
  });

  factory SplitActivity.fromJson(Map<String, dynamic> json) {
    final rawPayload = json['details'] ?? json['payload'];
    final payloadMap = rawPayload is Map
        ? Map<String, dynamic>.from(rawPayload)
        : null;
    final actorId = (json['actor_id'] ?? json['actor'] ?? '').toString();
    final actionType = (json['action'] ?? json['type'] ?? 'activity').toString();
    final resolvedActor = (json['resolved_actor_name'] ??
            json['actor_name'] ??
            payloadMap?['actor_name'] ??
            payloadMap?['sender_name'] ??
            '')
        .toString()
        .trim();
    return SplitActivity(
      id: json['id']?.toString() ?? '',
      groupId: json['group_id']?.toString(),
      actor: actorId,
      actorName: resolvedActor,
      type: actionType,
      entityId: json['entity_id']?.toString(),
      payload: payloadMap,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }
}

class SplitComment {
  final String id;
  final String expenseId;
  final String userId;
  final String userName;
  final String body;
  final DateTime createdAt;
  final DateTime? deletedAt;

  const SplitComment({
    required this.id,
    required this.expenseId,
    required this.userId,
    required this.userName,
    required this.body,
    required this.createdAt,
    this.deletedAt,
  });

  factory SplitComment.fromJson(Map<String, dynamic> json) {
    return SplitComment(
      id: json['id'] as String,
      expenseId: json['expense_id'] as String? ?? '',
      userId: json['user_id'] as String? ?? '',
      userName: (json['user_name'] ?? 'User') as String,
      body: json['body'] as String? ?? '',
      createdAt: json['created_at'] != null ? DateTime.parse(json['created_at'] as String) : DateTime.now(),
      deletedAt: json['deleted_at'] != null ? DateTime.parse(json['deleted_at'] as String) : null,
    );
  }
}

class CalculatedShare {
  final String memberId;
  final int owed; // in minor units
  final double? inputPercent;
  final double? inputShares;
  final int? inputAdjust;
  final int? exactAmount;

  String get userId => memberId;
  int get owedMinor => owed;
  int? get inputAdjustment => inputAdjust;

  const CalculatedShare({
    required this.memberId,
    required this.owed,
    this.inputPercent,
    this.inputShares,
    this.inputAdjust,
    this.exactAmount,
  });
}
