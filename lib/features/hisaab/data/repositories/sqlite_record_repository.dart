import 'package:sqflite/sqflite.dart';
import '../db_constants.dart';
import '../../domain/entities/record.dart';
import 'record_repository.dart';
import 'hisaab_database_helper.dart';

/// SQLite-backed implementation of [RecordRepository].
class SqliteRecordRepository implements RecordRepository {
  Future<Database> get database async => HisaabDatabaseHelper.instance.database;


  @override
  Future<List<TransactionRecord>> getRecords({RecordFilter? filter}) async {
    final db = await database;
    List<String> conditions = [];
    List<dynamic> args = [];

    if (filter != null) {
      if (filter.startTimestamp != null) {
        conditions.add('${DbConstants.colRecordDatetime} >= ?');
        args.add(filter.startTimestamp);
      }
      if (filter.endTimestamp != null) {
        conditions.add('${DbConstants.colRecordDatetime} <= ?');
        args.add(filter.endTimestamp);
      }
      if (filter.status != null) {
        conditions.add('${DbConstants.colRecordStatus} = ?');
        args.add(filter.status);
      }
      if (filter.type != null) {
        conditions.add('LOWER(${DbConstants.colRecordType}) = ?');
        args.add(filter.type!.toLowerCase());
      }
      if (filter.minAmount != null) {
        conditions.add('${DbConstants.colRecordAmount} >= ?');
        args.add(filter.minAmount);
      }
      if (filter.maxAmount != null) {
        conditions.add('${DbConstants.colRecordAmount} <= ?');
        args.add(filter.maxAmount);
      }
      if (filter.categoryId != null) {
        conditions.add('${DbConstants.colRecordCategoryId} = ?');
        args.add(filter.categoryId);
      }
      if (filter.accountId != null) {
        conditions.add('${DbConstants.colRecordAccountId} = ?');
        args.add(filter.accountId);
      }
    }

    final where = conditions.isEmpty ? null : conditions.join(' AND ');

    final result = await db.query(
      DbConstants.tableRecords,
      where: where,
      whereArgs: args.isEmpty ? null : args,
      orderBy: '${DbConstants.colRecordDatetime} DESC',
    );

    return result.map((m) => TransactionRecord.fromMap(m)).toList();
  }

  @override
  Future<List<TransactionRecord>> getPendingRecords() {
    return getRecords(filter: const RecordFilter(status: 'pending'));
  }

  @override
  Future<List<TransactionRecord>> getUnparsedRecords() {
    return getRecords(filter: const RecordFilter(status: 'unparsed'));
  }

  @override
  Future<TransactionRecord> createRecord(TransactionRecord record) async {
    final db = await database;
    final id = await db.insert(DbConstants.tableRecords, record.toMap());
    return record.copyWith(id: id);
  }

  @override
  Future<TransactionRecord> updateRecord(TransactionRecord record) async {
    final db = await database;
    await db.update(
      DbConstants.tableRecords,
      record.toMap(),
      where: '${DbConstants.colRecordId} = ?',
      whereArgs: [record.id],
    );
    return record;
  }

  @override
  Future<void> deleteRecord(int recordId) async {
    final db = await database;
    await db.delete(
      DbConstants.tableRecords,
      where: '${DbConstants.colRecordId} = ?',
      whereArgs: [recordId],
    );
  }

  @override
  Future<int> deleteAllRecords() async {
    final db = await database;
    return db.delete(DbConstants.tableRecords);
  }

  @override
  Future<void> finalizeRecord({
    required int recordId,
    required int categoryId,
    String? note,
    String? merchant,
  }) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.update(
        DbConstants.tableRecords,
        {
          DbConstants.colRecordCategoryId: categoryId,
          if (note != null) DbConstants.colRecordNote: note,
          DbConstants.colRecordStatus: 'done',
        },
        where: '${DbConstants.colRecordId} = ?',
        whereArgs: [recordId],
      );

      if (merchant != null && merchant.trim().isNotEmpty) {
        final normalized = merchant.trim().toLowerCase();
        await txn.rawInsert('''
          INSERT INTO ${DbConstants.tableMerchantMap} (${DbConstants.colMapMerchantKey}, ${DbConstants.colMapCategoryId}, ${DbConstants.colMapUseCount})
          VALUES (?, ?, 1)
          ON CONFLICT(${DbConstants.colMapMerchantKey}) DO UPDATE SET
            ${DbConstants.colMapCategoryId} = excluded.${DbConstants.colMapCategoryId},
            ${DbConstants.colMapUseCount} = ${DbConstants.tableMerchantMap}.${DbConstants.colMapUseCount} + 1
        ''', [normalized, categoryId]);
      }
    });
  }

  @override
  Future<bool> checkIfRecordExists(int amount, int timestampMillis) async {
    final db = await database;
    final startWindow = timestampMillis - (24 * 3600 * 1000);
    final endWindow = timestampMillis + (24 * 3600 * 1000);
    final res = await db.rawQuery('''
      SELECT ${DbConstants.colRecordId}
      FROM ${DbConstants.tableRecords}
      WHERE ABS(${DbConstants.colRecordAmount} - ?) < 100
        AND ${DbConstants.colRecordDatetime} >= ?
        AND ${DbConstants.colRecordDatetime} <= ?
      LIMIT 1
    ''', [amount, startWindow, endWindow]);
    return res.isNotEmpty;
  }

  @override
  Future<int> insertStatementRecords(List<TransactionRecord> records) async {
    final db = await database;
    int count = 0;
    await db.transaction((txn) async {
      for (final rec in records) {
        await txn.insert(DbConstants.tableRecords, rec.toMap());
        count++;
      }
    });
    return count;
  }

  @override
  Future<String> exportToCsv() async {
    final records = await getRecords();

    final StringBuffer buffer = StringBuffer();
    buffer.writeln('ID,Date,Time,Type,Amount,Category,Account,Merchant,Status,Note,RawSMS');

    for (final r in records) {
      final dateStr = r.date.toLocal().toString().substring(0, 10);
      final timeStr = r.date.toLocal().toString().substring(11, 16);
      final merchant = (r.merchant ?? '').replaceAll('"', '""');
      final note = (r.note ?? '').replaceAll('"', '""');
      final rawSms = r.rawSms.replaceAll('"', '""').replaceAll('\n', ' ');

      buffer.writeln(
        '${r.id},"$dateStr","$timeStr","${r.type}",${r.amountInRupees.toStringAsFixed(2)},"","","$merchant","${r.status}","$note","$rawSms"',
      );
    }

    return buffer.toString();
  }
}