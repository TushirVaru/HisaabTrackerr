/// Domain model representing a single debit or credit ledger entry.
class TransactionRecord {
  final int? id;
  final int amount; // minor units (paise)
  final String type; // "debit" or "credit"
  final int? categoryId;
  final int? accountId;
  final String? merchant;
  final String? note;
  final int datetime; // milliseconds since epoch
  final String rawSms;
  final String status; // "pending", "done", "unparsed"
  final int parseConfidence; // 0-100

  const TransactionRecord({
    this.id,
    required this.amount,
    required this.type,
    this.categoryId,
    this.accountId,
    this.merchant,
    this.note,
    required this.datetime,
    required this.rawSms,
    required this.status,
    this.parseConfidence = 0,
  });

  bool get isPending => status == 'pending';
  bool get isUnparsed => status == 'unparsed';
  bool get isDone => status == 'done';
  bool get isDebit => type.toLowerCase() == 'debit';
  bool get isCredit => type.toLowerCase() == 'credit';

  DateTime get date => DateTime.fromMillisecondsSinceEpoch(datetime);

  /// Amount in rupees for display
  double get amountInRupees => amount / 100.0;

  TransactionRecord copyWith({
    int? id,
    int? amount,
    String? type,
    int? categoryId,
    int? accountId,
    String? merchant,
    String? note,
    int? datetime,
    String? rawSms,
    String? status,
    int? parseConfidence,
  }) {
    return TransactionRecord(
      id: id ?? this.id,
      amount: amount ?? this.amount,
      type: type ?? this.type,
      categoryId: categoryId ?? this.categoryId,
      accountId: accountId ?? this.accountId,
      merchant: merchant ?? this.merchant,
      note: note ?? this.note,
      datetime: datetime ?? this.datetime,
      rawSms: rawSms ?? this.rawSms,
      status: status ?? this.status,
      parseConfidence: parseConfidence ?? this.parseConfidence,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'amount': amount,
      'type': type,
      'category_id': categoryId,
      'account_id': accountId,
      'merchant': merchant,
      'note': note,
      'datetime': datetime,
      'raw_sms': rawSms,
      'status': status,
      'parse_confidence': parseConfidence,
    };
  }

  factory TransactionRecord.fromMap(Map<String, dynamic> map) {
    return TransactionRecord(
      id: map['id'] as int?,
      amount: (map['amount'] as num).toInt(),
      type: map['type'] as String,
      categoryId: map['category_id'] as int?,
      accountId: map['account_id'] as int?,
      merchant: map['merchant'] as String?,
      note: map['note'] as String?,
      datetime: map['datetime'] as int,
      rawSms: map['raw_sms'] as String,
      status: map['status'] as String,
      parseConfidence: (map['parse_confidence'] as num?)?.toInt() ?? 0,
    );
  }
}