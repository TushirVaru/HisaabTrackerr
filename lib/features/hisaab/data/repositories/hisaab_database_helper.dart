import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import '../db_constants.dart';
import '../seed_categories.dart';

/// Singleton SQLite database helper managing schema creation and migrations.
class HisaabDatabaseHelper {
  static final HisaabDatabaseHelper instance = HisaabDatabaseHelper._init();
  static Database? _database;

  HisaabDatabaseHelper._init();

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
      onUpgrade: _onUpgrade,
      onOpen: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
        await _createTablesIfNotExist(db);
        await seedInitialDataIfEmpty(db);
      },
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
    );
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      // Convert legacy SMS-parsed records stored in rupees by native Kotlin into integer paise.
      await db.execute('''
        UPDATE ${DbConstants.tableRecords}
        SET ${DbConstants.colRecordAmount} = CAST(ROUND(${DbConstants.colRecordAmount} * 100.0) AS INTEGER)
        WHERE ${DbConstants.colRecordRawSms} NOT IN ('Manual entry', 'Manual transfer')
          AND ${DbConstants.colRecordRawSms} NOT LIKE 'Imported from %'
      ''');
    }
  }

  Future<void> _createTablesIfNotExist(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ${DbConstants.tableAccounts} (
        ${DbConstants.colAccountId} INTEGER PRIMARY KEY AUTOINCREMENT,
        ${DbConstants.colAccountName} TEXT NOT NULL,
        ${DbConstants.colAccountSenderIds} TEXT,
        ${DbConstants.colAccountIcon} TEXT,
        ${DbConstants.colAccountOpeningBalance} INTEGER DEFAULT 0
      )
    ''');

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
      CREATE TABLE IF NOT EXISTS ${DbConstants.tableRecords} (
        ${DbConstants.colRecordId} INTEGER PRIMARY KEY AUTOINCREMENT,
        ${DbConstants.colRecordAmount} INTEGER NOT NULL,
        ${DbConstants.colRecordType} TEXT NOT NULL,
        ${DbConstants.colRecordCategoryId} INTEGER,
        ${DbConstants.colRecordAccountId} INTEGER,
        ${DbConstants.colRecordMerchant} TEXT,
        ${DbConstants.colRecordNote} TEXT,
        ${DbConstants.colRecordDatetime} INTEGER NOT NULL,
        ${DbConstants.colRecordRawSms} TEXT NOT NULL,
        ${DbConstants.colRecordStatus} TEXT NOT NULL,
        ${DbConstants.colRecordParseConfidence} REAL DEFAULT 0.0,
        FOREIGN KEY (${DbConstants.colRecordCategoryId}) REFERENCES ${DbConstants.tableCategories}(${DbConstants.colCategoryId}),
        FOREIGN KEY (${DbConstants.colRecordAccountId}) REFERENCES ${DbConstants.tableAccounts}(${DbConstants.colAccountId})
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

    await db.execute('''
      CREATE TABLE IF NOT EXISTS ${DbConstants.tableBudgets} (
        ${DbConstants.colBudgetId} INTEGER PRIMARY KEY AUTOINCREMENT,
        ${DbConstants.colBudgetCategoryId} INTEGER NOT NULL,
        ${DbConstants.colBudgetMonth} TEXT NOT NULL,
        ${DbConstants.colBudgetAmount} INTEGER NOT NULL,
        UNIQUE(${DbConstants.colBudgetCategoryId}, ${DbConstants.colBudgetMonth}),
        FOREIGN KEY (${DbConstants.colBudgetCategoryId}) REFERENCES ${DbConstants.tableCategories}(${DbConstants.colCategoryId})
      )
    ''');
  }

  Future<void> _createDB(Database db, int version) async {
    await _createTablesIfNotExist(db);
    await seedInitialDataIfEmpty(db);
  }

  Future<void> seedInitialDataIfEmpty(Database db) async {
    // 1. Seed Accounts if empty
    final accCountRes = await db.rawQuery('SELECT COUNT(*) as count FROM ${DbConstants.tableAccounts}');
    final accCount = Sqflite.firstIntValue(accCountRes) ?? 0;
    if (accCount == 0) {
      await db.insert(DbConstants.tableAccounts, {
        DbConstants.colAccountName: 'Default Account',
        DbConstants.colAccountSenderIds: '',
        DbConstants.colAccountIcon: 'account_balance',
        DbConstants.colAccountOpeningBalance: 0,
      });
    }

    // 2. Seed Categories if empty
    final catCountRes = await db.rawQuery('SELECT COUNT(*) as count FROM ${DbConstants.tableCategories}');
    final catCount = Sqflite.firstIntValue(catCountRes) ?? 0;
    if (catCount == 0) {
      for (final cat in SeedCategories.expenseCategories) {
        await db.insert(DbConstants.tableCategories, cat.toMap());
      }
      for (final cat in SeedCategories.incomeCategories) {
        await db.insert(DbConstants.tableCategories, cat.toMap());
      }
    } else {
      // Ensure newly added Credit Card & Debit Card categories exist for existing users
      for (final cardCat in SeedCategories.expenseCategories.where(
        (c) => c.name == 'Credit Card' || c.name == 'Debit Card',
      )) {
        final existing = await db.query(
          DbConstants.tableCategories,
          where: 'LOWER(${DbConstants.colCategoryName}) = ? AND ${DbConstants.colCategoryType} = ?',
          whereArgs: [cardCat.name.toLowerCase(), cardCat.type],
          limit: 1,
        );
        if (existing.isEmpty) {
          await db.insert(DbConstants.tableCategories, cardCat.toMap());
        }
      }
    }
  }
}
