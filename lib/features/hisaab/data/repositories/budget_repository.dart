import '../../domain/entities/budget.dart';

/// Repository interface for Budget operations
abstract class BudgetRepository {
  Future<List<Budget>> getBudgetsForMonth(String month);
  Future<void> setBudget({required int categoryId, required String month, required int amount});
  Future<void> deleteBudget(int categoryId, String month);
  Future<int> copyBudgetsFromPreviousMonth({required String currentMonth, required String previousMonth});
}