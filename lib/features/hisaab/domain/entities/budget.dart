/// Domain model representing a monthly spending limit for a category.
class Budget {
  final int? id;
  final int categoryId;
  final String month; // 'YYYY-MM'
  final int amount; // minor units (paise)

  const Budget({
    this.id,
    required this.categoryId,
    required this.month,
    required this.amount,
  });

  /// Amount in rupees for display
  double get amountInRupees => amount / 100.0;

  Budget copyWith({
    int? id,
    int? categoryId,
    String? month,
    int? amount,
  }) {
    return Budget(
      id: id ?? this.id,
      categoryId: categoryId ?? this.categoryId,
      month: month ?? this.month,
      amount: amount ?? this.amount,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'category_id': categoryId,
      'month': month,
      'amount': amount,
    };
  }

  factory Budget.fromMap(Map<String, dynamic> map) {
    return Budget(
      id: map['id'] as int?,
      categoryId: map['category_id'] as int,
      month: map['month'] as String,
      amount: (map['amount'] as num).toInt(),
    );
  }
}