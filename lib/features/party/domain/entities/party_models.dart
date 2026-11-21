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
      role: json['role'] as String,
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
  final String status; // 'pending', 'approved', 'rejected'
  final DateTime createdAt;

  PartyPerson({
    required this.id,
    required this.name,
    required this.birthDay,
    required this.birthMonth,
    this.birthYear,
    required this.ownerId,
    required this.status,
    required this.createdAt,
  });

  factory PartyPerson.fromJson(Map<String, dynamic> json) {
    return PartyPerson(
      id: json['id'] as String,
      name: json['name'] as String,
      birthDay: json['birth_day'] as int,
      birthMonth: json['birth_month'] as int,
      birthYear: json['birth_year'] as int?,
      ownerId: json['owner_id'] as String,
      status: json['status'] as String,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }
}

class PartyIPO {
  final String id;
  final String name;
  final String type; // 'mainboard', 'sme'
  final DateTime listingDate;
  final String status; // 'open', 'settled'
  final int? profit; // in paise

  PartyIPO({
    required this.id,
    required this.name,
    required this.type,
    required this.listingDate,
    required this.status,
    this.profit,
  });

  factory PartyIPO.fromJson(Map<String, dynamic> json) {
    return PartyIPO(
      id: json['id'] as String,
      name: json['name'] as String,
      type: json['type'] as String,
      listingDate: DateTime.parse(json['listing_date'] as String),
      status: json['status'] as String,
      profit: json['profit'] as int?,
    );
  }
}

class PartyObligation {
  final String id;
  final String fromUserId;
  final String toUserId;
  final int amount; // in paise
  final String kind; // 'ipo', 'birthday', 'special'
  final String? entityId; // IPO ID or Person ID
  final String status; // 'pending', 'given', 'approved'
  final DateTime createdAt;

  PartyObligation({
    required this.id,
    required this.fromUserId,
    required this.toUserId,
    required this.amount,
    required this.kind,
    this.entityId,
    required this.status,
    required this.createdAt,
  });

  factory PartyObligation.fromJson(Map<String, dynamic> json) {
    return PartyObligation(
      id: json['id'] as String,
      fromUserId: json['from_user'] as String,
      toUserId: json['to_user'] as String,
      amount: json['amount'] as int,
      kind: json['kind'] as String,
      entityId: json['entity_id'] as String?,
      status: json['status'] as String,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }
}
