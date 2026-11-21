import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../db_constants.dart';
import '../../domain/entities/account.dart';
import 'account_repository.dart';

/// SQLite implementation of AccountRepository
class SqliteAccountRepository implements AccountRepository {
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
      CREATE TABLE ${DbConstants.tableAccounts} (
        ${DbConstants.colAccountId} INTEGER PRIMARY KEY AUTOINCREMENT,
        ${DbConstants.colAccountName} TEXT NOT NULL,
        ${DbConstants.colAccountSenderIds} TEXT,
        ${DbConstants.colAccountIcon} TEXT,
        ${DbConstants.colAccountOpeningBalance} INTEGER DEFAULT 0
      )
    ''');

    // Seed default account
    await db.insert(DbConstants.tableAccounts, {
      DbConstants.colAccountName: 'Primary Account',
      DbConstants.colAccountSenderIds: '',
      DbConstants.colAccountIcon: 'account_balance',
      DbConstants.colAccountOpeningBalance: 0,
    });
  }

  @override
  Future<List<Account>> getAccounts() async {
    final db = await database;
    final result = await db.query(
      DbConstants.tableAccounts,
      orderBy: '${DbConstants.colAccountName} ASC',
    );
    return result.map((m) => Account.fromMap(m)).toList();
  }

  @override
  Future<Account> createAccount(Account account) async {
    final db = await database;
    final id = await db.insert(DbConstants.tableAccounts, account.toMap());
    return account.copyWith(id: id);
  }

  @override
  Future<Account> updateAccount(Account account) async {
    final db = await database;
    await db.update(
      DbConstants.tableAccounts,
      account.toMap(),
      where: '${DbConstants.colAccountId} = ?',
      whereArgs: [account.id],
    );
    return account;
  }

  @override
  Future<void> deleteAccount(int accountId) async {
    final db = await database;
    await db.delete(
      DbConstants.tableAccounts,
      where: '${DbConstants.colAccountId} = ?',
      whereArgs: [accountId],
    );
  }

  @override
  Future<Map<int, int>> getAccountBalances() async {
    final db = await database;
    final accounts = await getAccounts();
    final Map<int, int> balances = {};

    for (final acc in accounts) {
      if (acc.id == null) continue;
      int bal = acc.openingBalance;

      // Sum credits (minor units)
      final creditRes = await db.rawQuery(
        'SELECT SUM(${DbConstants.colRecordAmount}) as total FROM ${DbConstants.tableRecords} WHERE ${DbConstants.colRecordAccountId} = ? AND LOWER(${DbConstants.colRecordType}) = ?',
        [acc.id, 'credit'],
      );
      final int credits = (creditRes.first['total'] as num?)?.toInt() ?? 0;

      // Sum debits (minor units)
      final debitRes = await db.rawQuery(
        'SELECT SUM(${DbConstants.colRecordAmount}) as total FROM ${DbConstants.tableRecords} WHERE ${DbConstants.colRecordAccountId} = ? AND LOWER(${DbConstants.colRecordType}) = ?',
        [acc.id, 'debit'],
      );
      final int debits = (debitRes.first['total'] as num?)?.toInt() ?? 0;

      balances[acc.id!] = bal + credits - debits;
    }

    return balances;
  }
}