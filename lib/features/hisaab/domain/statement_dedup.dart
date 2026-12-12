/// Match strategy used when deduplicating imported bank statement rows.
enum DedupMatchReason {
  none,
  upiRefMatch,       // Pass 1: 12-digit UPI reference match
  sameDayAmountType, // Pass 2: Same calendar day + exact amount + transaction type
  windowMerchantMatch // Pass 3: +/- 72h window + merchant substring + amount + type
}

class ImportedStatementRow {
  final String rawText;
  final double amount;
  final String type; // 'debit' or 'credit'
  final DateTime dateTime;
  final String? merchant;
  final String? upiReference;

  ImportedStatementRow({
    required this.rawText,
    required this.amount,
    required this.type,
    required this.dateTime,
    this.merchant,
    this.upiReference,
  });
}

class ExistingRecordSummary {
  final int id;
  final double amount;
  final String type;
  final DateTime dateTime;
  final String? merchant;
  final String? rawSms;
  final String? upiReference;

  ExistingRecordSummary({
    required this.id,
    required this.amount,
    required this.type,
    required this.dateTime,
    this.merchant,
    this.rawSms,
    this.upiReference,
  });
}

class DedupResult {
  final ImportedStatementRow row;
  final bool isDuplicate;
  final DedupMatchReason reason;
  final String reasonDescription;
  final int? matchedRecordId;
  bool isSelectedForImport;

  DedupResult({
    required this.row,
    required this.isDuplicate,
    required this.reason,
    required this.reasonDescription,
    this.matchedRecordId,
    required this.isSelectedForImport,
  });
}

/// Pure Dart 3-Pass Deduplication Engine for Hisaab Statement Import (Part 5.9)
class StatementDedupEngine {
  StatementDedupEngine._();

  static final RegExp _upiRefRegex = RegExp(r'\b\d{12}\b');

  /// Extracts 12-digit UPI RRN / reference from text if present
  static String? extractUpiRef(String? text) {
    if (text == null || text.isEmpty) return null;
    final match = _upiRefRegex.firstMatch(text);
    return match?.group(0);
  }

  /// Runs 3-pass dedup over imported rows against existing records in SQLite
  static List<DedupResult> runDedup({
    required List<ImportedStatementRow> importedRows,
    required List<ExistingRecordSummary> existingRecords,
  }) {
    final results = <DedupResult>[];

    for (final row in importedRows) {
      final rowUpi = row.upiReference ?? extractUpiRef(row.rawText);
      bool matched = false;

      // PASS 1: 12-digit UPI reference match
      if (rowUpi != null) {
        for (final exist in existingRecords) {
          final existUpi = exist.upiReference ?? extractUpiRef(exist.rawSms);
          if (existUpi != null && existUpi == rowUpi) {
            results.add(DedupResult(
              row: row,
              isDuplicate: true,
              reason: DedupMatchReason.upiRefMatch,
              reasonDescription: 'UPI Reference #$rowUpi already exists in record #${exist.id}',
              matchedRecordId: exist.id,
              isSelectedForImport: false, // pre-flagged and unchecked
            ));
            matched = true;
            break;
          }
        }
      }
      if (matched) continue;

      // PASS 2: Same calendar day + amount + type match
      for (final exist in existingRecords) {
        final sameDay = row.dateTime.year == exist.dateTime.year &&
            row.dateTime.month == exist.dateTime.month &&
            row.dateTime.day == exist.dateTime.day;

        final sameAmount = (row.amount - exist.amount).abs() < 0.01;
        final sameType = row.type.toLowerCase() == exist.type.toLowerCase();

        if (sameDay && sameAmount && sameType) {
          results.add(DedupResult(
            row: row,
            isDuplicate: true,
            reason: DedupMatchReason.sameDayAmountType,
            reasonDescription: 'Same date, amount (₹${row.amount}) & type as record #${exist.id}',
            matchedRecordId: exist.id,
            isSelectedForImport: false,
          ));
          matched = true;
          break;
        }
      }
      if (matched) continue;

      // PASS 3: +/- 72 hour window + merchant substring + amount + type
      const windowHours = 72;
      for (final exist in existingRecords) {
        final diffHours = row.dateTime.difference(exist.dateTime).inHours.abs();
        if (diffHours <= windowHours) {
          final sameAmount = (row.amount - exist.amount).abs() < 0.01;
          final sameType = row.type.toLowerCase() == exist.type.toLowerCase();

          if (sameAmount && sameType) {
            final rowMerchant = row.merchant?.trim().toLowerCase() ?? '';
            final existMerchant = exist.merchant?.trim().toLowerCase() ?? '';

            if (rowMerchant.isNotEmpty && existMerchant.isNotEmpty) {
              final isSub = rowMerchant.contains(existMerchant) || existMerchant.contains(rowMerchant);
              if (isSub) {
                results.add(DedupResult(
                  row: row,
                  isDuplicate: true,
                  reason: DedupMatchReason.windowMerchantMatch,
                  reasonDescription: 'Within 72h window with matching merchant "$rowMerchant" (record #${exist.id})',
                  matchedRecordId: exist.id,
                  isSelectedForImport: false,
                ));
                matched = true;
                break;
              }
            }
          }
        }
      }
      if (matched) continue;

      // New row (not duplicate)
      results.add(DedupResult(
        row: row,
        isDuplicate: false,
        reason: DedupMatchReason.none,
        reasonDescription: 'New transaction',
        isSelectedForImport: true, // checked by default
      ));
    }

    return results;
  }
}
