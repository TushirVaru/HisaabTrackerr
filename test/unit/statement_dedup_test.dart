import 'package:flutter_test/flutter_test.dart';
import 'package:unified_app/features/hisaab/domain/statement_dedup.dart';

void main() {
  group('Hisaab 3-Pass Statement Dedup Tests (Part 5.9)', () {
    final existingRecords = [
      ExistingRecordSummary(
        id: 101,
        amount: 250.0,
        type: 'debit',
        dateTime: DateTime(2026, 11, 20, 14, 30),
        merchant: 'Swiggy',
        rawSms: 'Paid Rs 250 to Swiggy UPI Ref 123456789012',
        upiReference: '123456789012',
      ),
      ExistingRecordSummary(
        id: 102,
        amount: 1200.0,
        type: 'debit',
        dateTime: DateTime(2026, 11, 21, 10, 0),
        merchant: 'D-Mart Store',
        rawSms: 'Debited Rs 1200 at D-Mart',
      ),
    ];

    test('Pass 1: Identifies duplicate by 12-digit UPI reference', () {
      final rows = [
        ImportedStatementRow(
          rawText: 'UPI/123456789012/Payment to food',
          amount: 250.0,
          type: 'debit',
          dateTime: DateTime(2026, 11, 22), // different day, but same UPI ref!
          merchant: 'Swiggy Online',
          upiReference: '123456789012',
        ),
      ];

      final results = StatementDedupEngine.runDedup(
        importedRows: rows,
        existingRecords: existingRecords,
      );

      expect(results.length, 1);
      expect(results.first.isDuplicate, isTrue);
      expect(results.first.reason, DedupMatchReason.upiRefMatch);
      expect(results.first.isSelectedForImport, isFalse);
    });

    test('Pass 2: Identifies duplicate by same day + amount + type', () {
      final rows = [
        ImportedStatementRow(
          rawText: 'POS Purchase 1200',
          amount: 1200.0,
          type: 'debit',
          dateTime: DateTime(2026, 11, 21, 18, 0), // Same day Nov 21
          merchant: 'Retail Store',
        ),
      ];

      final results = StatementDedupEngine.runDedup(
        importedRows: rows,
        existingRecords: existingRecords,
      );

      expect(results.length, 1);
      expect(results.first.isDuplicate, isTrue);
      expect(results.first.reason, DedupMatchReason.sameDayAmountType);
      expect(results.first.isSelectedForImport, isFalse);
    });

    test('Pass 3: Identifies duplicate by +/- 72h window with merchant substring', () {
      final rows = [
        ImportedStatementRow(
          rawText: 'Card swipe D-Mart 1200',
          amount: 1200.0,
          type: 'debit',
          dateTime: DateTime(2026, 11, 22, 10, 0), // 24h later (within 72h)
          merchant: 'D-Mart', // Substring of "D-Mart Store"
        ),
      ];

      final results = StatementDedupEngine.runDedup(
        importedRows: rows,
        existingRecords: existingRecords,
      );

      expect(results.length, 1);
      expect(results.first.isDuplicate, isTrue);
      expect(results.first.reason, DedupMatchReason.windowMerchantMatch);
      expect(results.first.isSelectedForImport, isFalse);
    });

    test('Flags unique new transaction as not duplicate and checked', () {
      final rows = [
        ImportedStatementRow(
          rawText: 'Metro transit Rs 30',
          amount: 30.0,
          type: 'debit',
          dateTime: DateTime(2026, 11, 22),
          merchant: 'Metro Rail',
        ),
      ];

      final results = StatementDedupEngine.runDedup(
        importedRows: rows,
        existingRecords: existingRecords,
      );

      expect(results.length, 1);
      expect(results.first.isDuplicate, isFalse);
      expect(results.first.reason, DedupMatchReason.none);
      expect(results.first.isSelectedForImport, isTrue);
    });
  });
}
