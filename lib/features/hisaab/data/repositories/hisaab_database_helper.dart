import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import '../db_constants.dart';
import '../seed_categories.dart';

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
        DbConstants.colAccountName: 'Bank Account',
        DbConstants.colAccountSenderIds: 'HDFCBK,SBIBNK',
        DbConstants.colAccountIcon: 'account_balance',
        DbConstants.colAccountOpeningBalance: 5000000, // ₹50,000.00
      });
      await db.insert(DbConstants.tableAccounts, {
        DbConstants.colAccountName: 'Indian Bank',
        DbConstants.colAccountSenderIds: 'IDIBNK',
        DbConstants.colAccountIcon: 'account_balance',
        DbConstants.colAccountOpeningBalance: 2500000, // ₹25,000.00
      });
      await db.insert(DbConstants.tableAccounts, {
        DbConstants.colAccountName: 'Paytm UPI',
        DbConstants.colAccountSenderIds: 'PYTM,PAYTM',
        DbConstants.colAccountIcon: 'account_balance_wallet',
        DbConstants.colAccountOpeningBalance: 1000000, // ₹10,000.00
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
    }

    // 3. Seed Sample Records if empty
    final recCountRes = await db.rawQuery('SELECT COUNT(*) as count FROM ${DbConstants.tableRecords}');
    final recCount = Sqflite.firstIntValue(recCountRes) ?? 0;
    if (recCount == 0) {
      final now = DateTime.now();
      final currentYear = now.year;
      final currentMonth = now.month;

      // Realistic sample transactions matching user screenshots:
      // Expense total = 7259782 paise (₹72,597.82)
      // Income total  = 6396934 paise (₹63,969.34)
      final sampleRecords = [
        // Income
        {
          DbConstants.colRecordAmount: 5000000, // ₹50,000.00
          DbConstants.colRecordType: 'credit',
          DbConstants.colRecordCategoryId: 18, // Salary
          DbConstants.colRecordAccountId: 1, // Bank Account
          DbConstants.colRecordMerchant: 'Acme Corp Salary',
          DbConstants.colRecordNote: 'Monthly Salary Credit',
          DbConstants.colRecordDatetime: DateTime(currentYear, currentMonth, 1, 9, 30).millisecondsSinceEpoch,
          DbConstants.colRecordRawSms: 'Your A/C ending 4589 credited by Rs 50,000.00 from Acme Corp',
          DbConstants.colRecordStatus: 'done',
          DbConstants.colRecordParseConfidence: 0.99,
        },
        {
          DbConstants.colRecordAmount: 1250000, // ₹12,500.00
          DbConstants.colRecordType: 'credit',
          DbConstants.colRecordCategoryId: 23, // Sale / Freelance
          DbConstants.colRecordAccountId: 1,
          DbConstants.colRecordMerchant: 'Freelance Consulting',
          DbConstants.colRecordNote: 'App Development Milestone',
          DbConstants.colRecordDatetime: DateTime(currentYear, currentMonth, 10, 14, 15).millisecondsSinceEpoch,
          DbConstants.colRecordRawSms: 'Rs 12,500.00 credited to A/C 4589 via IMPS',
          DbConstants.colRecordStatus: 'done',
          DbConstants.colRecordParseConfidence: 0.95,
        },
        {
          DbConstants.colRecordAmount: 146934, // ₹1,469.34
          DbConstants.colRecordType: 'credit',
          DbConstants.colRecordCategoryId: 21, // Refunds / Cashback
          DbConstants.colRecordAccountId: 3, // Paytm UPI
          DbConstants.colRecordMerchant: 'Google Pay Cashback',
          DbConstants.colRecordNote: 'UPI Merchant Cashback',
          DbConstants.colRecordDatetime: DateTime(currentYear, currentMonth, 15, 18, 20).millisecondsSinceEpoch,
          DbConstants.colRecordRawSms: 'Cashback of Rs 1469.34 added to your Paytm UPI wallet',
          DbConstants.colRecordStatus: 'done',
          DbConstants.colRecordParseConfidence: 0.90,
        },

        // Expense
        {
          DbConstants.colRecordAmount: 2500000, // ₹25,000.00
          DbConstants.colRecordType: 'debit',
          DbConstants.colRecordCategoryId: 11, // Home / Rent
          DbConstants.colRecordAccountId: 1,
          DbConstants.colRecordMerchant: 'Apartment Rent',
          DbConstants.colRecordNote: 'Monthly Flat Rent',
          DbConstants.colRecordDatetime: DateTime(currentYear, currentMonth, 2, 10, 00).millisecondsSinceEpoch,
          DbConstants.colRecordRawSms: 'Sent Rs 25,000.00 from Bank Account to Landlord via NEFT',
          DbConstants.colRecordStatus: 'done',
          DbConstants.colRecordParseConfidence: 0.98,
        },
        {
          DbConstants.colRecordAmount: 1452000, // ₹14,520.00
          DbConstants.colRecordType: 'debit',
          DbConstants.colRecordCategoryId: 1, // Food / Groceries
          DbConstants.colRecordAccountId: 1,
          DbConstants.colRecordMerchant: 'Nature Basket Groceries',
          DbConstants.colRecordNote: 'Monthly ration & organic produce',
          DbConstants.colRecordDatetime: DateTime(currentYear, currentMonth, 5, 16, 45).millisecondsSinceEpoch,
          DbConstants.colRecordRawSms: 'Paid Rs 14,520.00 to NATURE BASKET at POS 9982',
          DbConstants.colRecordStatus: 'done',
          DbConstants.colRecordParseConfidence: 0.95,
        },
        {
          DbConstants.colRecordAmount: 1285032, // ₹12,850.32
          DbConstants.colRecordType: 'debit',
          DbConstants.colRecordCategoryId: 3, // Shopping
          DbConstants.colRecordAccountId: 1,
          DbConstants.colRecordMerchant: 'Amazon India',
          DbConstants.colRecordNote: 'Electronics & mechanical keyboard',
          DbConstants.colRecordDatetime: DateTime(currentYear, currentMonth, 8, 20, 10).millisecondsSinceEpoch,
          DbConstants.colRecordRawSms: 'Rs 12850.32 debited on A/C 4589 for AMAZON PAY',
          DbConstants.colRecordStatus: 'done',
          DbConstants.colRecordParseConfidence: 0.96,
        },
        {
          DbConstants.colRecordAmount: 845050, // ₹8,450.50
          DbConstants.colRecordType: 'debit',
          DbConstants.colRecordCategoryId: 1, // Food
          DbConstants.colRecordAccountId: 3, // Paytm
          DbConstants.colRecordMerchant: 'Swiggy & Zomato',
          DbConstants.colRecordNote: 'Weekend food deliveries',
          DbConstants.colRecordDatetime: DateTime(currentYear, currentMonth, 12, 21, 30).millisecondsSinceEpoch,
          DbConstants.colRecordRawSms: 'Paid Rs 8,450.50 via UPI to Swiggy Bundl Tech',
          DbConstants.colRecordStatus: 'done',
          DbConstants.colRecordParseConfidence: 0.92,
        },
        {
          DbConstants.colRecordAmount: 432000, // ₹4,320.00
          DbConstants.colRecordType: 'debit',
          DbConstants.colRecordCategoryId: 4, // Bills
          DbConstants.colRecordAccountId: 2, // Indian Bank
          DbConstants.colRecordMerchant: 'Torrent Power',
          DbConstants.colRecordNote: 'Electricity bill payment',
          DbConstants.colRecordDatetime: DateTime(currentYear, currentMonth, 14, 11, 00).millisecondsSinceEpoch,
          DbConstants.colRecordRawSms: 'Electricity bill payment of Rs 4,320.00 processed',
          DbConstants.colRecordStatus: 'done',
          DbConstants.colRecordParseConfidence: 0.95,
        },
        {
          DbConstants.colRecordAmount: 425700, // ₹4,257.00
          DbConstants.colRecordType: 'debit',
          DbConstants.colRecordCategoryId: 2, // Transportation / Fuel
          DbConstants.colRecordAccountId: 3,
          DbConstants.colRecordMerchant: 'Indian Oil Fuel Pump',
          DbConstants.colRecordNote: 'Vehicle fuel refill',
          DbConstants.colRecordDatetime: DateTime(currentYear, currentMonth, 17, 9, 15).millisecondsSinceEpoch,
          DbConstants.colRecordRawSms: 'Fuel charge Rs 4,257.00 debited via UPI',
          DbConstants.colRecordStatus: 'done',
          DbConstants.colRecordParseConfidence: 0.91,
        },
        {
          DbConstants.colRecordAmount: 320000, // ₹3,200.00
          DbConstants.colRecordType: 'debit',
          DbConstants.colRecordCategoryId: 8, // Entertainment
          DbConstants.colRecordAccountId: 3,
          DbConstants.colRecordMerchant: 'PVR Inox Cinemas',
          DbConstants.colRecordNote: 'Movie tickets & snacks',
          DbConstants.colRecordDatetime: DateTime(currentYear, currentMonth, 19, 19, 45).millisecondsSinceEpoch,
          DbConstants.colRecordRawSms: 'Rs 3,200.00 spent at PVR INOX MUMBAI',
          DbConstants.colRecordStatus: 'done',
          DbConstants.colRecordParseConfidence: 0.93,
        },
      ];

      for (final rec in sampleRecords) {
        await db.insert(DbConstants.tableRecords, rec);
      }
    }
  }
}
