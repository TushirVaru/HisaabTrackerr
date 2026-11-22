import 'dart:math' as math;

/// Pure Dart Money utility for integer minor units (paise/cents).
/// Part 0 Rule 8, Part 7.2.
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

  /// Format minor units (paise/cents) into display string
  /// Example: format(5000, currency: 'INR') -> '₹50.00'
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

    if (decimals == 0) {
      final sign = isNegative ? '-' : '';
      return '$sign$symbol$absAmount';
    }

    final factor = math.pow(10, decimals).toInt();
    final major = absAmount ~/ factor;
    final minor = absAmount % factor;

    final minorString = minor.toString().padLeft(decimals, '0');

    if (compactZeroCents && minor == 0) {
      final sign = isNegative ? '-' : '';
      return '$sign$symbol$major';
    }

    final sign = isNegative ? '-' : '';
    return '$sign$symbol$major.$minorString';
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
