import '../../domain/entities/category.dart';

/// Abstract repository contract for expense and income category management.
abstract class CategoryRepository {
  Future<List<Category>> getCategories({String? type, bool includeHidden = false});
  Future<Category> createCategory(Category category);
  Future<Category> updateCategory(Category category);
  Future<void> hideCategory(int categoryId, bool isHidden);
  Future<int> getRecordCountForCategory(int categoryId);
  Future<void> reassignCategoryAndRemove(int oldCategoryId, int newCategoryId);
  Future<void> updateCategoriesOrder(List<Category> categories);
  Future<void> deleteCategory(int categoryId);
}