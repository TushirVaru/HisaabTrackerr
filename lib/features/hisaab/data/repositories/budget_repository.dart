import '../../domain/entities/budget.dart';

/// Abstract repository contract for monthly category budget persistence.
abstract class BudgetRepository {
  Future<List<Budget>> getBudgetsForMonth(String month);
  Future<void> setBudget({required int categoryId, required String month, required int amount});
  Future<void> deleteBudget(int categoryId, String month);
  Future<int> copyBudgetsFromPreviousMonth({required String currentMonth, required String previousMonth});
}