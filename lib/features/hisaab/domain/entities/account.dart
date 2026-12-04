/// Domain model representing a bank account, card, wallet, or cash source.
class Account {
  final int? id;
  final String name;
  final String? senderIds;
  final String? icon;
  final int openingBalance; // minor units (paise)

  const Account({
    this.id,
    required this.name,
    this.senderIds,
    this.icon,
    this.openingBalance = 0,
  });

  /// Opening balance in rupees for display
  double get openingBalanceInRupees => openingBalance / 100.0;

  Account copyWith({
    int? id,
    String? name,
    String? senderIds,
    String? icon,
    int? openingBalance,
  }) {
    return Account(
      id: id ?? this.id,
      name: name ?? this.name,
      senderIds: senderIds ?? this.senderIds,
      icon: icon ?? this.icon,
      openingBalance: openingBalance ?? this.openingBalance,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'name': name,
      'sender_ids': senderIds,
      'icon': icon,
      'opening_balance': openingBalance,
    };
  }

  factory Account.fromMap(Map<String, dynamic> map) {
    return Account(
      id: map['id'] as int?,
      name: map['name'] as String,
      senderIds: map['sender_ids'] as String?,
      icon: map['icon'] as String?,
      openingBalance: (map['opening_balance'] as num?)?.toInt() ?? 0,
    );
  }
}