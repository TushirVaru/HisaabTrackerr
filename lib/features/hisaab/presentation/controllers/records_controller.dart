import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/entities/record.dart';
import '../../data/repositories/record_repository.dart';
import '../../data/repositories/sqlite_record_repository.dart';
import '../../../notifications/presentation/controllers/transaction_alert_provider.dart';
import '../../../../core/services/app_logger.dart';

/// Riverpod provider supplying the active [RecordRepository].
final recordRepositoryProvider = Provider<RecordRepository>((ref) {
  return SqliteRecordRepository();
});

/// State for records list
class RecordsState {
  final List<TransactionRecord> records;
  final bool isLoading;
  final String? error;
  final RecordFilter? filter;

  const RecordsState({
    this.records = const [],
    this.isLoading = false,
    this.error,
    this.filter,
  });

  RecordsState copyWith({
    List<TransactionRecord>? records,
    bool? isLoading,
    String? error,
    RecordFilter? filter,
  }) {
    return RecordsState(
      records: records ?? this.records,
      isLoading: isLoading ?? this.isLoading,
      error: error,
      filter: filter ?? this.filter,
    );
  }
}

/// Records controller using Riverpod
class RecordsController extends Notifier<RecordsState> {
  @override
  RecordsState build() {
    return const RecordsState();
  }

  Future<void> loadRecords({RecordFilter? filter}) async {
    state = state.copyWith(isLoading: true, filter: filter);
    try {
      final repo = ref.read(recordRepositoryProvider);
      final records = await repo.getRecords(filter: filter);
      state = state.copyWith(records: records, isLoading: false);
    } catch (e) {
      state = state.copyWith(error: e.toString(), isLoading: false);
    }
  }

  Future<void> addRecord(TransactionRecord record) async {
    try {
      final repo = ref.read(recordRepositoryProvider);
      await repo.createRecord(record);
      await loadRecords(filter: state.filter);
      AppLogger.instance.log(
        'LEDGER',
        'Transaction added',
        details: {'type': record.type, 'amountPaise': record.amount, 'merchant': record.merchant},
      );

      // Emit auto-popup & notification feed event for debit/credit operations
      final alert = TransactionAlertEvent(
        id: '${DateTime.now().microsecondsSinceEpoch}',
        type: record.type,
        amountPaise: record.amount,
        title: record.isCredit ? 'Money received' : 'Money spent',
        subtitle: record.merchant ?? record.note ?? (record.isCredit ? 'Credit recorded' : 'Debit recorded'),
        timestamp: record.date,
      );
      ref.read(localTransactionAlertsProvider.notifier).addAlert(alert);
      if (ref.read(autoPopupEnabledProvider)) {
        ref.read(latestTransactionAlertProvider.notifier).state = alert;
      }
    } catch (e) {
      state = state.copyWith(error: e.toString());
    }
  }

  Future<void> updateRecord(TransactionRecord record) async {
    try {
      final repo = ref.read(recordRepositoryProvider);
      await repo.updateRecord(record);
      await loadRecords(filter: state.filter);
    } catch (e) {
      state = state.copyWith(error: e.toString());
    }
  }

  Future<void> deleteRecord(int recordId) async {
    try {
      final repo = ref.read(recordRepositoryProvider);
      await repo.deleteRecord(recordId);
      await loadRecords(filter: state.filter);
    } catch (e) {
      state = state.copyWith(error: e.toString());
    }
  }

  /// Deletes all transaction records from local storage and refreshes state.
  Future<int> clearAllRecords() async {
    try {
      final repo = ref.read(recordRepositoryProvider);
      final deleted = await repo.deleteAllRecords();
      await loadRecords(filter: state.filter);
      AppLogger.instance.log('LEDGER', 'Cleared all history', details: {'deletedCount': deleted});
      return deleted;
    } catch (e) {
      state = state.copyWith(error: e.toString());
      return 0;
    }
  }

  Future<void> finalizeRecord({
    required int recordId,
    required int categoryId,
    String? note,
    String? merchant,
  }) async {
    try {
      final repo = ref.read(recordRepositoryProvider);
      await repo.finalizeRecord(
        recordId: recordId,
        categoryId: categoryId,
        note: note,
        merchant: merchant,
      );
      await loadRecords(filter: state.filter);
    } catch (e) {
      state = state.copyWith(error: e.toString());
    }
  }

  void setFilter(RecordFilter? filter) {
    loadRecords(filter: filter);
  }
}

/// Provider for RecordsController
final recordsControllerProvider =
    NotifierProvider<RecordsController, RecordsState>(RecordsController.new);

/// Provider for all unfiltered records (used by Analysis & Budgets without clobbering RecordsScreen's month filter)
final allRecordsProvider = FutureProvider<List<TransactionRecord>>((ref) async {
  ref.watch(recordsControllerProvider);
  final repo = ref.read(recordRepositoryProvider);
  return repo.getRecords();
});

/// Provider for pending records
final pendingRecordsProvider = FutureProvider<List<TransactionRecord>>((ref) async {
  final repo = ref.read(recordRepositoryProvider);
  return repo.getPendingRecords();
});