/// Parsed transaction row extracted from an imported bank statement.
class ParsedStatementRecord {
  final DateTime dateTime;
  final double amount;
  final String type; // 'debit' or 'credit'
  final String narration;
  final String cleanMerchant;
  final String suggestedCategory;
  final String? refNumber;
  final double? balance;
  bool isSelected;
  bool isDuplicate;
  String? duplicateReason;
  int? assignedCategoryId;

  ParsedStatementRecord({
    required this.dateTime,
    required this.amount,
    required this.type,
    required this.narration,
    required this.cleanMerchant,
    required this.suggestedCategory,
    this.refNumber,
    this.balance,
    this.isSelected = true,
    this.isDuplicate = false,
    this.duplicateReason,
    this.assignedCategoryId,
  });

  bool get isDebit => type.toLowerCase() == 'debit';
  bool get isCredit => type.toLowerCase() == 'credit';

  DateTime get date => dateTime;
  String get description => narration;
  String? get merchant => cleanMerchant.isNotEmpty ? cleanMerchant : null;
  String? get detectedCategory => suggestedCategory.isNotEmpty ? suggestedCategory : null;
}

class StatementParseResult {
  final String bankName;
  final List<ParsedStatementRecord> records;
  final DateTime? startDate;
  final DateTime? endDate;
  final double totalDebit;
  final double totalCredit;
  final int totalCount;

  List<ParsedStatementRecord> get transactions => records;

  StatementParseResult({
    required this.bankName,
    required this.records,
    this.startDate,
    this.endDate,
    required this.totalDebit,
    required this.totalCredit,
    required this.totalCount,
  });
}

class BankStatementParser {
  static StatementParseResult parse(String text) {
    if (text.trim().isEmpty) {
      return StatementParseResult(
        bankName: 'Unknown Bank',
        records: [],
        totalDebit: 0,
        totalCredit: 0,
        totalCount: 0,
      );
    }

    final bankName = detectBankName(text);
    final rawLines = text.split(RegExp(r'\r?\n'));
    final cleanedLines = <String>[];

    for (final line in rawLines) {
      final trimmed = line.trim();
      if (trimmed.isNotEmpty) {
        cleanedLines.add(trimmed);
      }
    }

    final parsedRecords = <ParsedStatementRecord>[];

    final datePattern1 = RegExp(r'\b(\d{1,2})[\/\.-](\d{1,2})[\/\.-](\d{2,4})\b');
    final datePattern2 = RegExp(
      r'\b(\d{1,2})[\s\/\.-](Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec)[a-z]*[\s\/\.-](\d{2,4})\b',
      caseSensitive: false,
    );
    final datePattern3 = RegExp(r'\b(\d{4})[\/\.-](\d{1,2})[\/\.-](\d{1,2})\b');

    final amountPattern = RegExp(r'(?:₹\s*|INR\s*)?([0-9]{1,3}(?:,[0-9]{2,3})*(?:\.[0-9]{1,2})|[0-9]+(?:\.[0-9]{1,2}))');
    final timePattern = RegExp(r'\b(\d{1,2}):(\d{2})(?::(\d{2}))?\s*(AM|PM|am|pm)?\b');

    int lineIndex = 0;
    while (lineIndex < cleanedLines.length) {
      final line = cleanedLines[lineIndex];

      Match? dateMatch = datePattern1.firstMatch(line);
      DateTime? txnDate;

      if (dateMatch != null) {
        txnDate = _parseDatePattern1(dateMatch);
      } else {
        dateMatch = datePattern2.firstMatch(line);
        if (dateMatch != null) {
          txnDate = _parseDatePattern2(dateMatch);
        } else {
          dateMatch = datePattern3.firstMatch(line);
          if (dateMatch != null) {
            txnDate = _parseDatePattern3(dateMatch);
          }
        }
      }

      if (txnDate != null && dateMatch != null) {
        String fullText = line;
        int next = lineIndex + 1;
        while (next < cleanedLines.length) {
          final nextLine = cleanedLines[next];
          final hasNextDate = datePattern1.hasMatch(nextLine) ||
              datePattern2.hasMatch(nextLine) ||
              datePattern3.hasMatch(nextLine);
          if (hasNextDate) break;
          if (nextLine.toLowerCase().contains('statement of account') ||
              nextLine.toLowerCase().contains('page ') ||
              nextLine.toLowerCase().contains('opening balance')) {
            break;
          }
          fullText += ' ' + nextLine;
          lineIndex = next;
          next++;
          if (fullText.length > 250) break;
        }

        final timeMatch = timePattern.firstMatch(fullText);
        if (timeMatch != null) {
          txnDate = _applyTimeToDate(txnDate, timeMatch);
        } else {
          final offsetMinutes = (parsedRecords.length * 3) % 720;
          txnDate = txnDate.add(Duration(hours: 9, minutes: offsetMinutes));
        }

        final amounts = amountPattern.allMatches(fullText).map((m) {
          final raw = m.group(1)!.replaceAll(',', '');
          return double.tryParse(raw) ?? 0.0;
        }).where((a) => a > 0.0).toList();

        if (amounts.isNotEmpty) {
          final lower = fullText.toLowerCase();
          final isExplicitDebit = lower.contains(' dr') ||
              lower.contains('(dr)') ||
              lower.contains('/dr') ||
              lower.contains('debit') ||
              lower.contains('withdrawal') ||
              lower.contains('paid to') ||
              lower.contains('sent to');

          final isExplicitCredit = lower.contains(' cr') ||
              lower.contains('(cr)') ||
              lower.contains('/cr') ||
              lower.contains('credit') ||
              lower.contains('deposit') ||
              lower.contains('received from') ||
              lower.contains('refund');

          String type = 'debit';
          if (isExplicitCredit && !isExplicitDebit) {
            type = 'credit';
          } else if (isExplicitDebit) {
            type = 'debit';
          } else {
            type = 'debit';
          }

          final txnAmount = amounts.first;
          final balance = amounts.length > 1 ? amounts.last : null;

          if (txnAmount > 0.0 && txnAmount < 50000000) {
            final cleanMerchant = extractCleanMerchant(fullText);
            final suggestedCategory = suggestCategory(cleanMerchant, fullText, type);
            final refNumber = extractReferenceNumber(fullText);

            parsedRecords.add(
              ParsedStatementRecord(
                dateTime: txnDate,
                amount: txnAmount,
                type: type,
                narration: fullText,
                cleanMerchant: cleanMerchant,
                suggestedCategory: suggestedCategory,
                refNumber: refNumber,
                balance: balance,
              ),
            );
          }
        }
      }

      lineIndex++;
    }

    parsedRecords.sort((a, b) => a.dateTime.compareTo(b.dateTime));

    double totalDebit = 0.0;
    double totalCredit = 0.0;
    for (final r in parsedRecords) {
      if (r.isDebit) {
        totalDebit += r.amount;
      } else {
        totalCredit += r.amount;
      }
    }

    return StatementParseResult(
      bankName: bankName,
      records: parsedRecords,
      startDate: parsedRecords.isNotEmpty ? parsedRecords.first.dateTime : null,
      endDate: parsedRecords.isNotEmpty ? parsedRecords.last.dateTime : null,
      totalDebit: totalDebit,
      totalCredit: totalCredit,
      totalCount: parsedRecords.length,
    );
  }

  static String detectBankName(String text) {
    final lower = text.toLowerCase();
    if (lower.contains('hdfc')) return 'HDFC Bank';
    if (lower.contains('state bank of india') || lower.contains('sbi')) return 'State Bank of India';
    if (lower.contains('icici')) return 'ICICI Bank';
    if (lower.contains('axis bank') || lower.contains('axis')) return 'Axis Bank';
    if (lower.contains('kotak')) return 'Kotak Mahindra Bank';
    if (lower.contains('bank of baroda') || lower.contains('bob')) return 'Bank of Baroda';
    if (lower.contains('punjab national') || lower.contains('pnb')) return 'Punjab National Bank';
    if (lower.contains('canara')) return 'Canara Bank';
    if (lower.contains('paytm')) return 'Paytm Payments Bank';
    if (lower.contains('indusind')) return 'IndusInd Bank';
    if (lower.contains('federal bank')) return 'Federal Bank';
    if (lower.contains('yes bank')) return 'Yes Bank';
    if (lower.contains('idfc')) return 'IDFC FIRST Bank';
    return 'Bank Statement';
  }

  static DateTime _parseDatePattern1(Match match) {
    int day = int.parse(match.group(1)!);
    int month = int.parse(match.group(2)!);
    int year = int.parse(match.group(3)!);
    if (year < 100) year += 2000;
    if (month > 12 && day <= 12) {
      final tmp = day;
      day = month;
      month = tmp;
    }
    month = month.clamp(1, 12);
    day = day.clamp(1, 31);
    return DateTime(year, month, day);
  }

  static DateTime _parseDatePattern2(Match match) {
    int day = int.parse(match.group(1)!);
    final monthStr = match.group(2)!.toLowerCase().substring(0, 3);
    int year = int.parse(match.group(3)!);
    if (year < 100) year += 2000;

    final months = {
      'jan': 1, 'feb': 2, 'mar': 3, 'apr': 4, 'may': 5, 'jun': 6,
      'jul': 7, 'aug': 8, 'sep': 9, 'oct': 10, 'nov': 11, 'dec': 12,
    };
    int month = months[monthStr] ?? 1;
    day = day.clamp(1, 31);
    return DateTime(year, month, day);
  }

  static DateTime _parseDatePattern3(Match match) {
    int year = int.parse(match.group(1)!);
    int month = int.parse(match.group(2)!).clamp(1, 12);
    int day = int.parse(match.group(3)!).clamp(1, 31);
    return DateTime(year, month, day);
  }

  static DateTime _applyTimeToDate(DateTime date, Match timeMatch) {
    int hour = int.parse(timeMatch.group(1)!);
    int minute = int.parse(timeMatch.group(2)!);
    final ampm = timeMatch.group(4)?.toUpperCase();

    if (ampm == 'PM' && hour < 12) hour += 12;
    if (ampm == 'AM' && hour == 12) hour = 0;

    return DateTime(date.year, date.month, date.day, hour.clamp(0, 23), minute.clamp(0, 59));
  }

  static String extractCleanMerchant(String text) {
    final upiMatch1 = RegExp(r'UPI(?:\/P2M|\/P2A)?\/[^\/]+\/([^\/]+)', caseSensitive: false).firstMatch(text);
    if (upiMatch1 != null) {
      final m = upiMatch1.group(1)!.trim();
      if (m.isNotEmpty && !m.contains('@') && m.length > 2) {
        return _cleanName(m);
      }
    }

    final upiMatch2 = RegExp(r'UPI-([A-Za-z0-9\s]+?)-', caseSensitive: false).firstMatch(text);
    if (upiMatch2 != null) {
      return _cleanName(upiMatch2.group(1)!);
    }

    final posMatch = RegExp(r'POS\s+(?:[0-9X\s]+)?([A-Za-z0-9\s]{3,25})', caseSensitive: false).firstMatch(text);
    if (posMatch != null) {
      return _cleanName(posMatch.group(1)!);
    }

    final neftMatch = RegExp(r'(?:NEFT|IMPS|RTGS)[\s\/\-]+(?:CR|DR)?[\s\/\-]+(?:[A-Z0-9]+[\s\/\-]+)?([A-Za-z\s]{3,25})', caseSensitive: false).firstMatch(text);
    if (neftMatch != null) {
      return _cleanName(neftMatch.group(1)!);
    }

    if (text.toUpperCase().contains('ATM') || text.toUpperCase().contains('CASH WDL')) {
      return 'ATM Cash Withdrawal';
    }

    if (text.toUpperCase().contains('SALARY')) {
      return 'Salary Credit';
    }

    if (text.toUpperCase().contains('INT.PD') || text.toUpperCase().contains('INTEREST')) {
      return 'Bank Interest';
    }

    final cleanWords = text
        .replaceAll(RegExp(r'\b\d{1,2}[\/\.-]\d{1,2}[\/\.-]\d{2,4}\b'), '')
        .replaceAll(RegExp(r'\b[0-9]{1,3}(?:,[0-9]{2,3})*(?:\.[0-9]{1,2})\b'), '')
        .replaceAll(RegExp(r'[^A-Za-z0-9\s]'), ' ')
        .split(RegExp(r'\s+'))
        .where((w) => w.length > 2 && !RegExp(r'^\d+$').hasMatch(w))
        .take(3)
        .join(' ');

    return cleanWords.isNotEmpty ? _cleanName(cleanWords) : 'Transaction';
  }

  static String? extractReferenceNumber(String text) {
    final upiMatch = RegExp(r'(?:UPI|RRN|UTR)[/:\s-]*([0-9]{10,14})\b', caseSensitive: false).firstMatch(text);
    if (upiMatch != null) return upiMatch.group(1);

    final impsMatch = RegExp(r'IMPS[/:\s-]*([0-9]{10,14})\b', caseSensitive: false).firstMatch(text);
    if (impsMatch != null) return impsMatch.group(1);

    final neftMatch = RegExp(r'NEFT[/:\s-]*([A-Z0-9]{10,18})\b', caseSensitive: false).firstMatch(text);
    if (neftMatch != null) return neftMatch.group(1);

    final refMatch = RegExp(r'(?:Txn\s*ID|Ref(?:\s*No)?|Reference)[\s.:#-]*([A-Za-z0-9]{8,20})\b', caseSensitive: false).firstMatch(text);
    if (refMatch != null) return refMatch.group(1);

    final rrnMatch = RegExp(r'\b([2-9][0-9]{11})\b').firstMatch(text);
    if (rrnMatch != null) return rrnMatch.group(1);

    return null;
  }

  static String _cleanName(String name) {
    var cleaned = name
        .replaceAll(RegExp(r'^(UPI|POS|NEFT|IMPS|RTGS|ACH|BILL|CR|DR|NACH)[\/\s_-]+', caseSensitive: false), '')
        .trim();
    if (cleaned.isEmpty) return 'Transaction';
    return cleaned.split(' ').map((w) {
      if (w.isEmpty) return '';
      return w[0].toUpperCase() + (w.length > 1 ? w.substring(1).toLowerCase() : '');
    }).join(' ');
  }

  static String suggestCategory(String merchant, String fullText, String type) {
    final lower = (merchant + ' ' + fullText).toLowerCase();

    if (type.toLowerCase() == 'credit') {
      if (lower.contains('salary') || lower.contains('stipend') || lower.contains('payroll')) return 'Salary';
      if (lower.contains('interest') || lower.contains('dividend')) return 'Investments';
      if (lower.contains('cashback') || lower.contains('reward')) return 'Cashback';
      if (lower.contains('refund')) return 'Refund';
      return 'Salary';
    }

    if (lower.contains('swiggy') || lower.contains('zomato') || lower.contains('mcdonald') ||
        lower.contains('kfc') || lower.contains('burger') || lower.contains('pizza') ||
        lower.contains('starbucks') || lower.contains('restaurant') || lower.contains('cafe') ||
        lower.contains('hotel') || lower.contains('dining') || lower.contains('dhaba') ||
        lower.contains('bakery') || lower.contains('tea') || lower.contains('chai')) {
      return 'Food';
    }

    if (lower.contains('uber') || lower.contains('ola') || lower.contains('rapido') ||
        lower.contains('petrol') || lower.contains('diesel') || lower.contains('fuel') ||
        lower.contains('hpcl') || lower.contains('bpcl') || lower.contains('iocl') ||
        lower.contains('irctc') || lower.contains('makemytrip') || lower.contains('metro') ||
        lower.contains('toll') || lower.contains('fastag')) {
      return 'Transportation';
    }

    if (lower.contains('amazon') || lower.contains('flipkart') || lower.contains('myntra') ||
        lower.contains('ajio') || lower.contains('meesho') || lower.contains('nykaa') ||
        lower.contains('shopping') || lower.contains('retail') || lower.contains('zara') ||
        lower.contains('lifestyle') || lower.contains('trends')) {
      return 'Shopping';
    }

    if (lower.contains('airtel') || lower.contains('jio') || lower.contains('vodafone') ||
        lower.contains('recharge') || lower.contains('electricity') || lower.contains('bescom') ||
        lower.contains('tneb') || lower.contains('gas') || lower.contains('cylinder') ||
        lower.contains('water bill') || lower.contains('broadband') || lower.contains('wifi')) {
      return 'Bills';
    }

    if (lower.contains('netflix') || lower.contains('hotstar') || lower.contains('prime') ||
        lower.contains('spotify') || lower.contains('youtube') || lower.contains('bookmyshow') ||
        lower.contains('pvr') || lower.contains('inox') || lower.contains('cinema') ||
        lower.contains('movie')) {
      return 'Entertainment';
    }

    if (lower.contains('apollo') || lower.contains('netmeds') || lower.contains('1mg') ||
        lower.contains('pharmacy') || lower.contains('chemist') || lower.contains('doctor') ||
        lower.contains('hospital') || lower.contains('clinic') || lower.contains('diagnostics') ||
        lower.contains('medical')) {
      return 'Health';
    }

    return 'Other';
  }
}
