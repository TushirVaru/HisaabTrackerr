import 'package:unified_app/features/hisaab/data/repositories/account_repository.dart';
import 'package:unified_app/features/hisaab/data/repositories/budget_repository.dart';
import 'package:unified_app/features/hisaab/data/repositories/category_repository.dart';
import 'package:unified_app/features/hisaab/data/repositories/record_repository.dart';
import 'package:unified_app/features/hisaab/domain/entities/account.dart';
import 'package:unified_app/features/hisaab/domain/entities/budget.dart';
import 'package:unified_app/features/hisaab/domain/entities/category.dart';
import 'package:unified_app/features/hisaab/domain/entities/record.dart';

class FakeRecordRepository implements RecordRepository {
  final List<TransactionRecord> _records = [];

  @override
  Future<List<TransactionRecord>> getRecords({RecordFilter? filter}) async {
    return List.from(_records);
  }

  @override
  Future<List<TransactionRecord>> getPendingRecords() async {
    return _records.where((r) => r.isPending).toList();
  }

  @override
  Future<List<TransactionRecord>> getUnparsedRecords() async {
    return _records.where((r) => r.isPending && (r.categoryId == null || r.categoryId == 0)).toList();
  }

  @override
  Future<TransactionRecord> createRecord(TransactionRecord record) async {
    final created = record.copyWith(id: _records.length + 1);
    _records.add(created);
    return created;
  }

  @override
  Future<TransactionRecord> updateRecord(TransactionRecord record) async {
    final idx = _records.indexWhere((r) => r.id == record.id);
    if (idx != -1) {
      _records[idx] = record;
    }
    return record;
  }

  @override
  Future<void> deleteRecord(int recordId) async {
    _records.removeWhere((r) => r.id == recordId);
  }

  @override
  Future<int> deleteAllRecords() async {
    final count = _records.length;
    _records.clear();
    return count;
  }

  @override
  Future<void> finalizeRecord({
    required int recordId,
    required int categoryId,
    String? note,
    String? merchant,
  }) async {
    final idx = _records.indexWhere((r) => r.id == recordId);
    if (idx != -1) {
      _records[idx] = _records[idx].copyWith(
        categoryId: categoryId,
        status: 'done',
        note: note ?? _records[idx].note,
        merchant: merchant ?? _records[idx].merchant,
      );
    }
  }

  @override
  Future<bool> checkIfRecordExists(int amount, int timestampMillis) async {
    return _records.any((r) => r.amount == amount && r.datetime == timestampMillis);
  }

  @override
  Future<int> insertStatementRecords(List<TransactionRecord> records) async {
    for (final r in records) {
      await createRecord(r);
    }
    return records.length;
  }

  @override
  Future<String> exportToCsv() async => '';
}

class FakeCategoryRepository implements CategoryRepository {
  final List<Category> _categories = [
    const Category(id: 1, name: 'Food', color: '#FF5722', icon: 'restaurant', type: 'expense', sortOrder: 0),
    const Category(id: 2, name: 'Salary', color: '#4CAF50', icon: 'work', type: 'income', sortOrder: 1),
  ];

  @override
  Future<List<Category>> getCategories({String? type, bool includeHidden = false}) async {
    var result = List<Category>.from(_categories);
    if (type != null) {
      result = result.where((c) => c.type == type).toList();
    }
    if (!includeHidden) {
      result = result.where((c) => !c.isHidden).toList();
    }
    return result;
  }

  @override
  Future<Category> createCategory(Category category) async {
    final created = category.copyWith(id: _categories.length + 1);
    _categories.add(created);
    return created;
  }

  @override
  Future<Category> updateCategory(Category category) async {
    final idx = _categories.indexWhere((c) => c.id == category.id);
    if (idx != -1) _categories[idx] = category;
    return category;
  }

  @override
  Future<void> hideCategory(int categoryId, bool isHidden) async {
    final idx = _categories.indexWhere((c) => c.id == categoryId);
    if (idx != -1) {
      _categories[idx] = _categories[idx].copyWith(isHidden: isHidden);
    }
  }

  @override
  Future<int> getRecordCountForCategory(int categoryId) async => 0;

  @override
  Future<void> reassignCategoryAndRemove(int oldCategoryId, int newCategoryId) async {
    _categories.removeWhere((c) => c.id == oldCategoryId);
  }

  @override
  Future<void> updateCategoriesOrder(List<Category> categories) async {
    for (var i = 0; i < categories.length; i++) {
      final idx = _categories.indexWhere((c) => c.id == categories[i].id);
      if (idx != -1) {
        _categories[idx] = _categories[idx].copyWith(sortOrder: i);
      }
    }
  }

  @override
  Future<void> deleteCategory(int categoryId) async {
    _categories.removeWhere((c) => c.id == categoryId);
  }
}

class FakeAccountRepository implements AccountRepository {
  final List<Account> _accounts = [
    const Account(id: 1, name: 'Primary Bank', openingBalance: 1000000, icon: 'account_balance'),
  ];

  @override
  Future<List<Account>> getAccounts() async => List.from(_accounts);

  @override
  Future<Account> createAccount(Account account) async {
    final created = account.copyWith(id: _accounts.length + 1);
    _accounts.add(created);
    return created;
  }

  @override
  Future<Account> updateAccount(Account account) async {
    final idx = _accounts.indexWhere((a) => a.id == account.id);
    if (idx != -1) _accounts[idx] = account;
    return account;
  }

  @override
  Future<void> deleteAccount(int accountId) async {
    _accounts.removeWhere((a) => a.id == accountId);
  }

  @override
  Future<Map<int, int>> getAccountBalances() async {
    return {for (final a in _accounts) a.id!: a.openingBalance};
  }
}

class FakeBudgetRepository implements BudgetRepository {
  final List<Budget> _budgets = [];

  @override
  Future<List<Budget>> getBudgetsForMonth(String month) async {
    return _budgets.where((b) => b.month == month).toList();
  }

  @override
  Future<void> setBudget({required int categoryId, required String month, required int amount}) async {
    _budgets.removeWhere((b) => b.categoryId == categoryId && b.month == month);
    _budgets.add(Budget(id: _budgets.length + 1, categoryId: categoryId, month: month, amount: amount));
  }

  @override
  Future<void> deleteBudget(int categoryId, String month) async {
    _budgets.removeWhere((b) => b.categoryId == categoryId && b.month == month);
  }

  @override
  Future<int> copyBudgetsFromPreviousMonth({required String currentMonth, required String previousMonth}) async {
    final prev = await getBudgetsForMonth(previousMonth);
    for (final b in prev) {
      await setBudget(categoryId: b.categoryId, month: currentMonth, amount: b.amount);
    }
    return prev.length;
  }
}
