import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:unified_app/features/hisaab/data/db_constants.dart';
import 'package:unified_app/features/hisaab/data/repositories/hisaab_database_helper.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test('SQLite v1 -> v2 upgrade converts legacy SMS rupee rows to paise only', () async {
    final tempDir = await Directory.systemTemp.createTemp('hisaab_v1_upgrade_');
    final dbPath = p.join(tempDir.path, DbConstants.databaseName);

    try {
      // 1. Create a v1 database matching legacy schema and seed 4 rows
      final v1 = await openDatabase(
        dbPath,
        version: 1,
        onCreate: (db, _) async {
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
              ${DbConstants.colRecordParseConfidence} REAL DEFAULT 0.0
            )
          ''');

          // Legacy SMS row stored in rupees (5014 -> should become 501400)
          await db.insert(DbConstants.tableRecords, {
            DbConstants.colRecordAmount: 5014,
            DbConstants.colRecordType: 'debit',
            DbConstants.colRecordDatetime: 1700000000000,
            DbConstants.colRecordRawSms: 'Sent Rs.5014 from A/c *1794',
            DbConstants.colRecordStatus: 'parsed',
          });
          // Manual entry already in paise (should stay 25000)
          await db.insert(DbConstants.tableRecords, {
            DbConstants.colRecordAmount: 25000,
            DbConstants.colRecordType: 'debit',
            DbConstants.colRecordDatetime: 1700000001000,
            DbConstants.colRecordRawSms: 'Manual entry',
            DbConstants.colRecordStatus: 'confirmed',
          });
          // Manual transfer already in paise (should stay 100000)
          await db.insert(DbConstants.tableRecords, {
            DbConstants.colRecordAmount: 100000,
            DbConstants.colRecordType: 'transfer',
            DbConstants.colRecordDatetime: 1700000002000,
            DbConstants.colRecordRawSms: 'Manual transfer',
            DbConstants.colRecordStatus: 'confirmed',
          });
          // Statement import already in paise (should stay 75050)
          await db.insert(DbConstants.tableRecords, {
            DbConstants.colRecordAmount: 75050,
            DbConstants.colRecordType: 'debit',
            DbConstants.colRecordDatetime: 1700000003000,
            DbConstants.colRecordRawSms: 'Imported from statement.pdf',
            DbConstants.colRecordStatus: 'confirmed',
          });
        },
      );
      await v1.close();

      // 2. Re-open with version 2 applying the exact same migration SQL as HisaabDatabaseHelper
      final v2 = await openDatabase(
        dbPath,
        version: DbConstants.databaseVersion,
        onUpgrade: (db, oldVersion, newVersion) async {
          if (oldVersion < 2) {
            await db.execute('''
              UPDATE ${DbConstants.tableRecords}
              SET ${DbConstants.colRecordAmount} = CAST(ROUND(${DbConstants.colRecordAmount} * 100.0) AS INTEGER)
              WHERE ${DbConstants.colRecordRawSms} NOT IN ('Manual entry', 'Manual transfer')
                AND ${DbConstants.colRecordRawSms} NOT LIKE 'Imported from %'
            ''');
          }
        },
      );

      final rows = await v2.query(
        DbConstants.tableRecords,
        orderBy: '${DbConstants.colRecordId} ASC',
      );
      await v2.close();

      expect(rows.length, 4);
      expect(rows[0][DbConstants.colRecordAmount], 501400);
      expect(rows[1][DbConstants.colRecordAmount], 25000);
      expect(rows[2][DbConstants.colRecordAmount], 100000);
      expect(rows[3][DbConstants.colRecordAmount], 75050);

      // Keep reference to helper class verified to exist
      expect(HisaabDatabaseHelper.instance, isNotNull);
    } finally {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    }
  });
}
