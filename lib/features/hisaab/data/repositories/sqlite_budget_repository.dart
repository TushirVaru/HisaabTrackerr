import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../db_constants.dart';
import '../../domain/entities/budget.dart';
import 'budget_repository.dart';

/// SQLite implementation of BudgetRepository
class SqliteBudgetRepository implements BudgetRepository {
  static Database? _database;

  Future<Database> get database async {
    _database ??= await _initDB();
    return _database!;
  }

  Future<Database> _initDB() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, DbConstants.databaseName);

    return await openDatabase(
      path,
      version: DbConstants.databaseVersion,
      onCreate: _createDB,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
    );
  }

  Future<void> _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE ${DbConstants.tableBudgets} (
        ${DbConstants.colBudgetId} INTEGER PRIMARY KEY AUTOINCREMENT,
        ${DbConstants.colBudgetCategoryId} INTEGER NOT NULL,
        ${DbConstants.colBudgetMonth} TEXT NOT NULL,
        ${DbConstants.colBudgetAmount} INTEGER NOT NULL,
        UNIQUE(${DbConstants.colBudgetCategoryId}, ${DbConstants.colBudgetMonth}),
        FOREIGN KEY (${DbConstants.colBudgetCategoryId}) REFERENCES ${DbConstants.tableCategories}(${DbConstants.colCategoryId})
      )
    ''');
  }

  @override
  Future<List<Budget>> getBudgetsForMonth(String month) async {
    final db = await database;
    final res = await db.query(
      DbConstants.tableBudgets,
      where: '${DbConstants.colBudgetMonth} = ?',
      whereArgs: [month],
    );
    return res.map((m) => Budget.fromMap(m)).toList();
  }

  @override
  Future<void> setBudget({required int categoryId, required String month, required int amount}) async {
    final db = await database;
    await db.rawInsert('''
      INSERT INTO ${DbConstants.tableBudgets} (${DbConstants.colBudgetCategoryId}, ${DbConstants.colBudgetMonth}, ${DbConstants.colBudgetAmount})
      VALUES (?, ?, ?)
      ON CONFLICT(${DbConstants.colBudgetCategoryId}, ${DbConstants.colBudgetMonth}) DO UPDATE SET
        ${DbConstants.colBudgetAmount} = excluded.${DbConstants.colBudgetAmount}
    ''', [categoryId, month, amount]);
  }

  @override
  Future<void> deleteBudget(int categoryId, String month) async {
    final db = await database;
    await db.delete(
      DbConstants.tableBudgets,
      where: '${DbConstants.colBudgetCategoryId} = ? AND ${DbConstants.colBudgetMonth} = ?',
      whereArgs: [categoryId, month],
    );
  }

  @override
  Future<int> copyBudgetsFromPreviousMonth({required String currentMonth, required String previousMonth}) async {
    final prevBudgets = await getBudgetsForMonth(previousMonth);
    if (prevBudgets.isEmpty) return 0;

    int copied = 0;
    for (final b in prevBudgets) {
      await setBudget(
        categoryId: b.categoryId,
        month: currentMonth,
        amount: b.amount,
      );
      copied++;
    }
    return copied;
  }
}