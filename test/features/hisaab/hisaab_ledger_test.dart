import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:unified_app/features/hisaab/data/repositories/hisaab_database_helper.dart';
import 'package:unified_app/features/hisaab/data/repositories/sqlite_account_repository.dart';
import 'package:unified_app/features/hisaab/data/repositories/sqlite_budget_repository.dart';
import 'package:unified_app/features/hisaab/data/repositories/sqlite_category_repository.dart';
import 'package:unified_app/features/hisaab/data/repositories/sqlite_record_repository.dart';
import 'package:unified_app/features/hisaab/domain/entities/account.dart';
import 'package:unified_app/features/hisaab/domain/entities/category.dart';
import 'package:unified_app/features/hisaab/domain/entities/record.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  setUp(() async {
    databaseFactory = databaseFactoryFfi;
    final db = await HisaabDatabaseHelper.instance.database;
    await db.delete('records');
    await db.delete('budgets');
  });

  test('Slice H1 Acceptance: Ledger Core End-to-End Persistence', () async {
    final accountRepo = SqliteAccountRepository();
    final categoryRepo = SqliteCategoryRepository();
    final recordRepo = SqliteRecordRepository();
    final budgetRepo = SqliteBudgetRepository();

    // 1. Initial State: Default account exists (seeded)
    final accounts = await accountRepo.getAccounts();
    expect(accounts.isNotEmpty, true);
    final defaultAcc = accounts.first;
    expect(defaultAcc.name, 'Default Account');

    // 2. Add Category: Food (expense) and Salary (income)
    final foodCat = await categoryRepo.createCategory(
      const Category(
        name: 'Food',
        icon: 'fastfood',
        color: '#FFAA00',
        type: 'expense',
        sortOrder: 1,
      ),
    );
    expect(foodCat.id, isNotNull);

    final salaryCat = await categoryRepo.createCategory(
      const Category(
        name: 'Salary',
        icon: 'attach_money',
        color: '#00AAFF',
        type: 'income',
        sortOrder: 2,
      ),
    );
    expect(salaryCat.id, isNotNull);

    // 3. Add Expense (450) and Income (5000)
    final expense = TransactionRecord(
      amount: 45000, // minor units = Rs 450
      type: 'debit',
      categoryId: foodCat.id,
      accountId: defaultAcc.id!,
      merchant: 'Swiggy',
      note: 'Dinner',
      datetime: DateTime.now().millisecondsSinceEpoch,
      rawSms: '',
      status: 'done',
    );
    final createdExpense = await recordRepo.createRecord(expense);
    expect(createdExpense.id, isNotNull);

    final income = TransactionRecord(
      amount: 500000, // minor units = Rs 5000
      type: 'credit',
      categoryId: salaryCat.id,
      accountId: defaultAcc.id!,
      merchant: 'Employer',
      note: 'Salary',
      datetime: DateTime.now().millisecondsSinceEpoch,
      rawSms: '',
      status: 'done',
    );
    final createdIncome = await recordRepo.createRecord(income);
    expect(createdIncome.id, isNotNull);

    var records = await recordRepo.getRecords();
    expect(records.length, 2);

    // 4. Edit Expense to 500
    final updatedExpense = createdExpense.copyWith(amount: 50000);
    await recordRepo.updateRecord(updatedExpense);
    records = await recordRepo.getRecords();
    final foundUpdated = records.firstWhere((r) => r.id == createdExpense.id);
    expect(foundUpdated.amount, 50000);

    // 5. Delete Income
    await recordRepo.deleteRecord(createdIncome.id!);
    records = await recordRepo.getRecords();
    expect(records.length, 1);
    expect(records.first.id, createdExpense.id);

    // 6. Budgets
    final nowMonth = "${DateTime.now().year}-${DateTime.now().month.toString().padLeft(2, '0')}";
    await budgetRepo.setBudget(categoryId: foodCat.id!, month: nowMonth, amount: 100000);
    final budgets = await budgetRepo.getBudgetsForMonth(nowMonth);
    expect(budgets.length, 1);
    expect(budgets.first.amount, 100000);

    // 7. Add second account
    final newAccount = await accountRepo.createAccount(
      const Account(name: 'Savings Account', openingBalance: 100000, icon: 'savings'),
    );
    expect(newAccount.id, isNotNull);
    final allAccounts = await accountRepo.getAccounts();
    expect(allAccounts.length >= 2, true);
  });
}
