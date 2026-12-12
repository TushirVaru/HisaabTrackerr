import 'package:sqflite/sqflite.dart';
import '../db_constants.dart';
import '../../domain/entities/account.dart';
import 'account_repository.dart';
import 'hisaab_database_helper.dart';

/// SQLite-backed implementation of [AccountRepository].
class SqliteAccountRepository implements AccountRepository {
  Future<Database> get database async => HisaabDatabaseHelper.instance.database;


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

  /// Unlinks existing transaction references before deleting the account row.
  @override
  Future<void> deleteAccount(int accountId) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.update(
        DbConstants.tableRecords,
        {DbConstants.colRecordAccountId: null},
        where: '${DbConstants.colRecordAccountId} = ?',
        whereArgs: [accountId],
      );
      await txn.delete(
        DbConstants.tableAccounts,
        where: '${DbConstants.colAccountId} = ?',
        whereArgs: [accountId],
      );
    });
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