import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import '../db_constants.dart';
import 'seed_categories.dart';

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
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
    );
  }

  Future<void> _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE ${DbConstants.tableAccounts} (
        ${DbConstants.colAccountId} INTEGER PRIMARY KEY AUTOINCREMENT,
        ${DbConstants.colAccountName} TEXT NOT NULL,
        ${DbConstants.colAccountSenderIds} TEXT,
        ${DbConstants.colAccountIcon} TEXT,
        ${DbConstants.colAccountOpeningBalance} INTEGER DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE ${DbConstants.tableCategories} (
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
      CREATE TABLE ${DbConstants.tableRecords} (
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
      CREATE TABLE ${DbConstants.tableMerchantMap} (
        ${DbConstants.colMapMerchantKey} TEXT PRIMARY KEY,
        ${DbConstants.colMapCategoryId} INTEGER NOT NULL,
        ${DbConstants.colMapUseCount} INTEGER DEFAULT 1,
        FOREIGN KEY (${DbConstants.colMapCategoryId}) REFERENCES ${DbConstants.tableCategories}(${DbConstants.colCategoryId})
      )
    ''');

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

    // Seed Data
    // ... (Seeding logic)
  }
}
