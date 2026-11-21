import '../domain/entities/category.dart';

class SeedCategories {
  static final List<Category> expenseCategories = [
    Category(name: 'Food', icon: 'restaurant', color: '#FF5722', type: 'expense', sortOrder: 1),
    // ...
  ];
  static final List<Category> incomeCategories = [
    Category(name: 'Salary', icon: 'work', color: '#4CAF50', type: 'income', sortOrder: 1),
    // ...
  ];
}
