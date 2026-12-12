/// Seed definition for a default Hisaab income or expense category.
class SeedCategoryItem {
  final String name;
  final String icon;
  final String color;
  final String type;
  final int sortOrder;

  const SeedCategoryItem({
    required this.name,
    required this.icon,
    required this.color,
    required this.type,
    required this.sortOrder,
  });

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'icon': icon,
      'color': color,
      'type': type,
      'sort_order': sortOrder,
      'is_hidden': 0,
    };
  }
}

class SeedCategories {
  static const List<SeedCategoryItem> expenseCategories = [
    SeedCategoryItem(name: 'Food', icon: 'restaurant', color: '#FF5722', type: 'expense', sortOrder: 1),
    SeedCategoryItem(name: 'Transportation', icon: 'directions_bus', color: '#2196F3', type: 'expense', sortOrder: 2),
    SeedCategoryItem(name: 'Shopping', icon: 'shopping_bag', color: '#E91E63', type: 'expense', sortOrder: 3),
    SeedCategoryItem(name: 'Bills', icon: 'receipt_long', color: '#9C27B0', type: 'expense', sortOrder: 4),
    SeedCategoryItem(name: 'Recharge', icon: 'phone_android', color: '#00BCD4', type: 'expense', sortOrder: 5),
    SeedCategoryItem(name: 'Health', icon: 'medical_services', color: '#4CAF50', type: 'expense', sortOrder: 6),
    SeedCategoryItem(name: 'Education', icon: 'school', color: '#3F51B5', type: 'expense', sortOrder: 7),
    SeedCategoryItem(name: 'Entertainment', icon: 'movie', color: '#FF9800', type: 'expense', sortOrder: 8),
    SeedCategoryItem(name: 'Clothing', icon: 'checkroom', color: '#F06292', type: 'expense', sortOrder: 9),
    SeedCategoryItem(name: 'Electronics', icon: 'devices', color: '#607D8B', type: 'expense', sortOrder: 10),
    SeedCategoryItem(name: 'Home', icon: 'home', color: '#795548', type: 'expense', sortOrder: 11),
    SeedCategoryItem(name: 'Insurance', icon: 'security', color: '#009688', type: 'expense', sortOrder: 12),
    SeedCategoryItem(name: 'Social', icon: 'people', color: '#673AB7', type: 'expense', sortOrder: 13),
    SeedCategoryItem(name: 'Sport', icon: 'fitness_center', color: '#8BC34A', type: 'expense', sortOrder: 14),
    SeedCategoryItem(name: 'Tax', icon: 'account_balance', color: '#FF5252', type: 'expense', sortOrder: 15),
    SeedCategoryItem(name: 'Credit Card', icon: 'credit_card', color: '#6366F1', type: 'expense', sortOrder: 16),
    SeedCategoryItem(name: 'Debit Card', icon: 'debit_card', color: '#0EA5E9', type: 'expense', sortOrder: 17),
    SeedCategoryItem(name: 'Transfer', icon: 'swap_horiz', color: '#546E7A', type: 'expense', sortOrder: 18),
    SeedCategoryItem(name: 'Other', icon: 'category', color: '#9E9E9E', type: 'expense', sortOrder: 19),
  ];

  static const List<SeedCategoryItem> incomeCategories = [
    SeedCategoryItem(name: 'Salary', icon: 'payments', color: '#4CAF50', type: 'income', sortOrder: 1),
    SeedCategoryItem(name: 'Stipend', icon: 'account_balance_wallet', color: '#8BC34A', type: 'income', sortOrder: 2),
    SeedCategoryItem(name: 'Pocket Money', icon: 'savings', color: '#00BCD4', type: 'income', sortOrder: 3),
    SeedCategoryItem(name: 'Refunds', icon: 'replay', color: '#009688', type: 'income', sortOrder: 4),
    SeedCategoryItem(name: 'Rental', icon: 'real_estate_agent', color: '#3F51B5', type: 'income', sortOrder: 5),
    SeedCategoryItem(name: 'Sale', icon: 'storefront', color: '#FF9800', type: 'income', sortOrder: 6),
    SeedCategoryItem(name: 'Awards', icon: 'military_tech', color: '#FFC107', type: 'income', sortOrder: 7),
    SeedCategoryItem(name: 'Grants', icon: 'volunteer_activism', color: '#9C27B0', type: 'income', sortOrder: 8),
    SeedCategoryItem(name: 'Coupons', icon: 'loyalty', color: '#E91E63', type: 'income', sortOrder: 9),
    SeedCategoryItem(name: 'IPO', icon: 'trending_up', color: '#2196F3', type: 'income', sortOrder: 10),
    SeedCategoryItem(name: 'Other', icon: 'more_horiz', color: '#9E9E9E', type: 'income', sortOrder: 11),
  ];
}
