import '../../domain/entities/record.dart';

/// Query filter criteria for fetching Hisaab transaction records.
class RecordFilter {
  final int? startTimestamp;
  final int? endTimestamp;
  final String? status;
  final String? type;
  final int? minAmount;
  final int? maxAmount;
  final int? categoryId;
  final int? accountId;

  const RecordFilter({
    this.startTimestamp,
    this.endTimestamp,
    this.status,
    this.type,
    this.minAmount,
    this.maxAmount,
    this.categoryId,
    this.accountId,
  });
}

/// Repository interface for Record operations
abstract class RecordRepository {
  Future<List<TransactionRecord>> getRecords({RecordFilter? filter});
  Future<List<TransactionRecord>> getPendingRecords();
  Future<List<TransactionRecord>> getUnparsedRecords();
  Future<TransactionRecord> createRecord(TransactionRecord record);
  Future<TransactionRecord> updateRecord(TransactionRecord record);
  Future<void> deleteRecord(int recordId);
  /// Deletes all stored transaction records and returns the number of rows removed.
  Future<int> deleteAllRecords();
  Future<void> finalizeRecord({
    required int recordId,
    required int categoryId,
    String? note,
    String? merchant,
  });
  Future<bool> checkIfRecordExists(int amount, int timestampMillis);
  Future<int> insertStatementRecords(List<TransactionRecord> records);
  Future<String> exportToCsv();
}