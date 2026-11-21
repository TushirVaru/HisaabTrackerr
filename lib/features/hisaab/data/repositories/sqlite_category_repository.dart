import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../db_constants.dart';
import '../../domain/entities/category.dart';
import 'category_repository.dart';

/// SQLite implementation of CategoryRepository
class SqliteCategoryRepository implements CategoryRepository {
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
      onOpen: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
        await _createTables(db);
      },
    );
  }

  Future<void> _createTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ${DbConstants.tableCategories} (
        ${DbConstants.colCategoryId} INTEGER PRIMARY KEY AUTOINCREMENT,
        ${DbConstants.colCategoryName} TEXT NOT NULL,
        ${DbConstants.colCategoryIcon} TEXT NOT NULL,
        ${DbConstants.colCategoryColor} TEXT NOT NULL,
        ${DbConstants.colCategoryType} TEXT NOT NULL,
        ${DbConstants.colCategorySortOrder} INTEGER NOT NULL,
        ${DbConstants.colCategoryIsHidden} INTEGER DEFAULT 0
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ${DbConstants.tableMerchantMap} (
        ${DbConstants.colMapMerchantKey} TEXT PRIMARY KEY,
        ${DbConstants.colMapCategoryId} INTEGER NOT NULL,
        ${DbConstants.colMapUseCount} INTEGER DEFAULT 1,
        FOREIGN KEY (${DbConstants.colMapCategoryId}) REFERENCES ${DbConstants.tableCategories}(${DbConstants.colCategoryId})
      )
    ''');
  }

  Future<void> _createDB(Database db, int version) async {
    await _createTables(db);
    // Seed default expense categories ... (rest of seeding)

    // Seed default expense categories
    final expenseCategories = [
      {'name': 'Food', 'icon': 'restaurant', 'color': '#FF5722', 'type': 'expense', 'sort_order': 1},
      {'name': 'Transport', 'icon': 'directions_car', 'color': '#2196F3', 'type': 'expense', 'sort_order': 2},
      {'name': 'Shopping', 'icon': 'shopping_bag', 'color': '#9C27B0', 'type': 'expense', 'sort_order': 3},
      {'name': 'Entertainment', 'icon': 'movie', 'color': '#E91E63', 'type': 'expense', 'sort_order': 4},
      {'name': 'Bills', 'icon': 'receipt', 'color': '#FF9800', 'type': 'expense', 'sort_order': 5},
      {'name': 'Health', 'icon': 'local_hospital', 'color': '#4CAF50', 'type': 'expense', 'sort_order': 6},
      {'name': 'Education', 'icon': 'school', 'color': '#3F51B5', 'type': 'expense', 'sort_order': 7},
      {'name': 'Other', 'icon': 'more_horiz', 'color': '#607D8B', 'type': 'expense', 'sort_order': 8},
    ];

    // Seed default income categories
    final incomeCategories = [
      {'name': 'Salary', 'icon': 'work', 'color': '#4CAF50', 'type': 'income', 'sort_order': 1},
      {'name': 'Freelance', 'icon': 'laptop', 'color': '#00BCD4', 'type': 'income', 'sort_order': 2},
      {'name': 'Investment', 'icon': 'trending_up', 'color': '#8BC34A', 'type': 'income', 'sort_order': 3},
      {'name': 'Gift', 'icon': 'card_giftcard', 'color': '#E91E63', 'type': 'income', 'sort_order': 4},
      {'name': 'Other Income', 'icon': 'attach_money', 'color': '#795548', 'type': 'income', 'sort_order': 5},
    ];

    for (final cat in expenseCategories) {
      await db.insert(DbConstants.tableCategories, cat);
    }
    for (final cat in incomeCategories) {
      await db.insert(DbConstants.tableCategories, cat);
    }
  }

  @override
  Future<List<Category>> getCategories({String? type, bool includeHidden = false}) async {
    final db = await database;
    String whereClause = '';
    List<dynamic> whereArgs = [];

    if (!includeHidden) {
      whereClause = '${DbConstants.colCategoryIsHidden} = 0';
    }

    if (type != null) {
      if (whereClause.isNotEmpty) whereClause += ' AND ';
      whereClause += '${DbConstants.colCategoryType} = ?';
      whereArgs.add(type);
    }

    final result = await db.query(
      DbConstants.tableCategories,
      where: whereClause.isEmpty ? null : whereClause,
      whereArgs: whereArgs.isEmpty ? null : whereArgs,
      orderBy: '${DbConstants.colCategorySortOrder} ASC, ${DbConstants.colCategoryName} ASC',
    );

    return result.map((m) => Category.fromMap(m)).toList();
  }

  @override
  Future<Category> createCategory(Category category) async {
    final db = await database;
    final id = await db.insert(DbConstants.tableCategories, category.toMap());
    return category.copyWith(id: id);
  }

  @override
  Future<Category> updateCategory(Category category) async {
    final db = await database;
    await db.update(
      DbConstants.tableCategories,
      category.toMap(),
      where: '${DbConstants.colCategoryId} = ?',
      whereArgs: [category.id],
    );
    return category;
  }

  @override
  Future<void> hideCategory(int categoryId, bool isHidden) async {
    final db = await database;
    await db.update(
      DbConstants.tableCategories,
      {DbConstants.colCategoryIsHidden: isHidden ? 1 : 0},
      where: '${DbConstants.colCategoryId} = ?',
      whereArgs: [categoryId],
    );
  }

  @override
  Future<int> getRecordCountForCategory(int categoryId) async {
    final db = await database;
    final res = await db.rawQuery(
      'SELECT COUNT(*) as count FROM ${DbConstants.tableRecords} WHERE ${DbConstants.colRecordCategoryId} = ?',
      [categoryId],
    );
    return Sqflite.firstIntValue(res) ?? 0;
  }

  @override
  Future<void> reassignCategoryAndRemove(int oldCategoryId, int newCategoryId) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.update(
        DbConstants.tableRecords,
        {DbConstants.colRecordCategoryId: newCategoryId},
        where: '${DbConstants.colRecordCategoryId} = ?',
        whereArgs: [oldCategoryId],
      );
      await txn.delete(
        DbConstants.tableCategories,
        where: '${DbConstants.colCategoryId} = ?',
        whereArgs: [oldCategoryId],
      );
    });
  }

  @override
  Future<void> updateCategoriesOrder(List<Category> categories) async {
    final db = await database;
    await db.transaction((txn) async {
      for (int i = 0; i < categories.length; i++) {
        await txn.update(
          DbConstants.tableCategories,
          {DbConstants.colCategorySortOrder: i + 1},
          where: '${DbConstants.colCategoryId} = ?',
          whereArgs: [categories[i].id],
        );
      }
    });
  }

  @override
  Future<void> deleteCategory(int categoryId) async {
    final db = await database;
    await db.delete(
      DbConstants.tableCategories,
      where: '${DbConstants.colCategoryId} = ?',
      whereArgs: [categoryId],
    );
  }
}

// Forward declaration to avoid circular import
class TransactionRecord {
  // This is just a forward declaration, actual class is in domain/entities
}