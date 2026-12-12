import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/services/app_logger.dart';
import '../../domain/entities/category.dart';
import '../../data/repositories/category_repository.dart';
import '../../data/repositories/sqlite_category_repository.dart';

/// Riverpod provider supplying the active [CategoryRepository].
final categoryRepositoryProvider = Provider<CategoryRepository>((ref) {
  return SqliteCategoryRepository();
});

/// State for categories
class CategoriesState {
  final List<Category> expenseCategories;
  final List<Category> incomeCategories;
  final bool isLoading;
  final String? error;

  const CategoriesState({
    this.expenseCategories = const [],
    this.incomeCategories = const [],
    this.isLoading = false,
    this.error,
  });

  CategoriesState copyWith({
    List<Category>? expenseCategories,
    List<Category>? incomeCategories,
    bool? isLoading,
    String? error,
  }) {
    return CategoriesState(
      expenseCategories: expenseCategories ?? this.expenseCategories,
      incomeCategories: incomeCategories ?? this.incomeCategories,
      isLoading: isLoading ?? this.isLoading,
      error: error,
    );
  }
}

/// Categories controller using Riverpod
class CategoriesController extends Notifier<CategoriesState> {
  @override
  CategoriesState build() {
    Future.microtask(() => loadCategories());
    return const CategoriesState(isLoading: true);
  }

  Future<void> loadCategories() async {
    state = state.copyWith(isLoading: true);
    try {
      final repo = ref.read(categoryRepositoryProvider);
      final expense = await repo.getCategories(type: 'expense');
      final income = await repo.getCategories(type: 'income');
      state = state.copyWith(
        expenseCategories: expense,
        incomeCategories: income,
        isLoading: false,
      );
    } catch (e) {
      AppLogger.instance.logError('CategoriesController.loadCategories', e);
      state = state.copyWith(error: e.toString(), isLoading: false);
    }
  }

  Future<void> addCategory(Category category) async {
    try {
      final repo = ref.read(categoryRepositoryProvider);
      await repo.createCategory(category);
      await loadCategories();
    } catch (e) {
      state = state.copyWith(error: e.toString());
    }
  }

  Future<void> createCategory({
    required String name,
    required String type,
    String icon = 'category',
    String color = '#00F0F0',
    int sortOrder = 0,
  }) async {
    final category = Category(
      name: name,
      type: type,
      icon: icon,
      color: color,
      sortOrder: sortOrder,
    );
    await addCategory(category);
  }

  Future<void> updateCategory(Category category) async {
    try {
      final repo = ref.read(categoryRepositoryProvider);
      await repo.updateCategory(category);
      await loadCategories();
    } catch (e) {
      state = state.copyWith(error: e.toString());
    }
  }

  Future<void> hideCategory(int categoryId, bool isHidden) async {
    try {
      final repo = ref.read(categoryRepositoryProvider);
      await repo.hideCategory(categoryId, isHidden);
      await loadCategories();
    } catch (e) {
      state = state.copyWith(error: e.toString());
    }
  }

  Future<void> deleteCategory(int categoryId) async {
    try {
      final repo = ref.read(categoryRepositoryProvider);
      await repo.deleteCategory(categoryId);
      await loadCategories();
    } catch (e) {
      state = state.copyWith(error: e.toString());
    }
  }
}

/// Provider for CategoriesController
final categoriesControllerProvider =
    NotifierProvider<CategoriesController, CategoriesState>(CategoriesController.new);