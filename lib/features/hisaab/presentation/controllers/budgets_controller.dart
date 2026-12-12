import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/services/app_logger.dart';
import '../../domain/entities/budget.dart';
import '../../data/repositories/budget_repository.dart';
import '../../data/repositories/sqlite_budget_repository.dart';

/// Riverpod provider supplying the active [BudgetRepository].
final budgetRepositoryProvider = Provider<BudgetRepository>((ref) {
  return SqliteBudgetRepository();
});

/// State for budgets
class BudgetsState {
  final String currentMonth;
  final List<Budget> budgets;
  final bool isLoading;
  final String? error;

  const BudgetsState({
    this.currentMonth = '',
    this.budgets = const [],
    this.isLoading = false,
    this.error,
  });

  BudgetsState copyWith({
    String? currentMonth,
    List<Budget>? budgets,
    bool? isLoading,
    String? error,
  }) {
    return BudgetsState(
      currentMonth: currentMonth ?? this.currentMonth,
      budgets: budgets ?? this.budgets,
      isLoading: isLoading ?? this.isLoading,
      error: error,
    );
  }
}

/// Budgets controller using Riverpod
class BudgetsController extends Notifier<BudgetsState> {
  @override
  BudgetsState build() {
    final now = DateTime.now();
    final month = '${now.year}-${now.month.toString().padLeft(2, '0')}';
    Future.microtask(() => loadBudgets(month));
    return BudgetsState(currentMonth: month, isLoading: true);
  }

  Future<void> loadBudgets(String month) async {
    state = state.copyWith(isLoading: true, currentMonth: month);
    try {
      final repo = ref.read(budgetRepositoryProvider);
      final budgets = await repo.getBudgetsForMonth(month);
      state = state.copyWith(budgets: budgets, isLoading: false);
    } catch (e) {
      AppLogger.instance.logError('BudgetsController.loadBudgets', e);
      state = state.copyWith(error: e.toString(), isLoading: false);
    }
  }

  Future<void> setBudget({required int categoryId, required String month, required int amount}) async {
    try {
      final repo = ref.read(budgetRepositoryProvider);
      await repo.setBudget(categoryId: categoryId, month: month, amount: amount);
      await loadBudgets(month);
    } catch (e) {
      state = state.copyWith(error: e.toString());
    }
  }

  Future<void> deleteBudget(int categoryId, String month) async {
    try {
      final repo = ref.read(budgetRepositoryProvider);
      await repo.deleteBudget(categoryId, month);
      await loadBudgets(month);
    } catch (e) {
      state = state.copyWith(error: e.toString());
    }
  }

  Future<int> copyFromLastMonth(String currentMonth) async {
    try {
      final parts = currentMonth.split('-');
      final year = int.parse(parts[0]);
      final month = int.parse(parts[1]);
      final prevDate = DateTime(year, month - 1);
      final prevMonth = '${prevDate.year}-${prevDate.month.toString().padLeft(2, '0')}';

      final repo = ref.read(budgetRepositoryProvider);
      final prevBudgets = await repo.getBudgetsForMonth(prevMonth);
      int copiedCount = 0;
      for (final b in prevBudgets) {
        await repo.setBudget(categoryId: b.categoryId, month: currentMonth, amount: b.amount);
        copiedCount++;
      }
      await loadBudgets(currentMonth);
      return copiedCount;
    } catch (e) {
      state = state.copyWith(error: e.toString());
      return 0;
    }
  }

  void setMonth(String month) {
    loadBudgets(month);
  }
}

/// Provider for BudgetsController
final budgetsControllerProvider =
    NotifierProvider<BudgetsController, BudgetsState>(BudgetsController.new);