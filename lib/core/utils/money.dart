import 'dart:math' as math;

/// Pure Dart utility for exact integer minor-unit (paise/cents) currency math.
class Money {
  Money._();

  static const Map<String, int> _exponentTable = {
    'INR': 2,
    'USD': 2,
    'EUR': 2,
    'GBP': 2,
    'CAD': 2,
    'AUD': 2,
    'SGD': 2,
    'AED': 2,
    'JPY': 0,
    'KRW': 0,
    'KWD': 3,
    'BHD': 3,
    'OMR': 3,
  };

  static const Map<String, String> _symbolTable = {
    'INR': '₹',
    'USD': '\$',
    'EUR': '€',
    'GBP': '£',
    'JPY': '¥',
    'KRW': '₩',
    'AED': 'AED ',
    'KWD': 'KD ',
  };

  /// Get the number of decimal places for a currency (default 2)
  static int getDecimals(String currency) {
    return _exponentTable[currency.toUpperCase()] ?? 2;
  }

  /// Get the currency symbol
  static String getSymbol(String currency) {
    return _symbolTable[currency.toUpperCase()] ?? '$currency ';
  }

  /// Group non-negative integer digits using the Indian numbering system (3,2,2...).
  static String _groupIndian(int value) {
    final s = value.toString();
    if (s.length <= 3) return s;
    final lastThree = s.substring(s.length - 3);
    var rest = s.substring(0, s.length - 3);
    final groups = <String>[];
    while (rest.length > 2) {
      groups.insert(0, rest.substring(rest.length - 2));
      rest = rest.substring(0, rest.length - 2);
    }
    if (rest.isNotEmpty) {
      groups.insert(0, rest);
    }
    return '${groups.join(',')},$lastThree';
  }

  /// Format minor units (paise/cents) into display string
  /// Example: format(5000, currency: 'INR') -> '₹50.00'
  /// Example: format(10000000, currency: 'INR') -> '₹1,00,000.00'
  /// Example: format(-1500, currency: 'INR') -> '-₹15.00'
  static String format(
    int minorUnits, {
    String currency = 'INR',
    bool includeSymbol = true,
    bool compactZeroCents = false,
  }) {
    final decimals = getDecimals(currency);
    final symbol = includeSymbol ? getSymbol(currency) : '';
    final isNegative = minorUnits < 0;
    final absAmount = minorUnits.abs();
    final isInr = currency.toUpperCase() == 'INR';

    if (decimals == 0) {
      final sign = isNegative ? '-' : '';
      return '$sign$symbol$absAmount';
    }

    final factor = math.pow(10, decimals).toInt();
    final major = absAmount ~/ factor;
    final minor = absAmount % factor;

    final majorString = isInr ? _groupIndian(major) : major.toString();
    final minorString = minor.toString().padLeft(decimals, '0');

    if (compactZeroCents && minor == 0) {
      final sign = isNegative ? '-' : '';
      return '$sign$symbol$majorString';
    }

    final sign = isNegative ? '-' : '';
    return '$sign$symbol$majorString.$minorString';
  }

  /// Parse user input string to integer minor units
  /// Example: '50.25' -> 5025
  static int parseToMinor(String text, {String currency = 'INR'}) {
    final cleaned = text.replaceAll(RegExp(r'[^\d.-]'), '').trim();
    if (cleaned.isEmpty) return 0;

    final decimals = getDecimals(currency);
    final factor = math.pow(10, decimals).toDouble();

    final val = double.tryParse(cleaned) ?? 0.0;
    return (val * factor).round();
  }

  /// Converts major double to minor units
  static int fromMajor(double major, {String currency = 'INR'}) {
    final decimals = getDecimals(currency);
    final factor = math.pow(10, decimals).toDouble();
    return (major * factor).round();
  }

  /// Converts minor units to major double
  static double toMajor(int minor, {String currency = 'INR'}) {
    final decimals = getDecimals(currency);
    final factor = math.pow(10, decimals).toDouble();
    return minor / factor;
  }
}
