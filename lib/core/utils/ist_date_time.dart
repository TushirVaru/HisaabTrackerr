/// Pure Dart date and time utilities for IST (Asia/Kolkata, UTC+5:30).
/// Part 0 Rule 9.
class ISTDateTime {
  ISTDateTime._();

  static const Duration istOffset = Duration(hours: 5, minutes: 30);

  /// Current time in IST
  static DateTime now() {
    return DateTime.now().toUtc().add(istOffset);
  }

  /// Convert a UTC or local DateTime to IST
  static DateTime toIST(DateTime dateTime) {
    return dateTime.toUtc().add(istOffset);
  }

  /// Convert an IST DateTime to UTC for database storage
  static DateTime toUTC(DateTime istDateTime) {
    return istDateTime.subtract(istOffset);
  }

  /// Check if a year is a leap year
  static bool isLeapYear(int year) {
    if (year % 4 != 0) return false;
    if (year % 100 != 0) return true;
    return year % 400 == 0;
  }

  /// Calculate the next birthday for a person given their day and month of birth.
  /// Handles Feb 29 (falls on Feb 28 in non-leap years per BDY-3).
  static DateTime getNextBirthday(int day, int month, {DateTime? from}) {
    final current = from != null ? toIST(from) : now();
    final today = DateTime(current.year, current.month, current.day);

    int targetDay = day;
    // In non-leap year, Feb 29 maps to Feb 28
    if (month == 2 && day == 29 && !isLeapYear(current.year)) {
      targetDay = 28;
    }

    var nextBday = DateTime(current.year, month, targetDay);

    // If today is after the birthday this year, next birthday is next year
    if (nextBday.isBefore(today)) {
      final nextYear = current.year + 1;
      targetDay = day;
      if (month == 2 && day == 29 && !isLeapYear(nextYear)) {
        targetDay = 28;
      }
      nextBday = DateTime(nextYear, month, targetDay);
    }

    return nextBday;
  }

  /// Calculate days remaining until the next birthday
  static int getDaysUntilBirthday(int day, int month, {DateTime? from}) {
    final current = from != null ? toIST(from) : now();
    final today = DateTime(current.year, current.month, current.day);
    final nextBday = getNextBirthday(day, month, from: current);

    return nextBday.difference(today).inDays;
  }

  /// Format an IST date into standard readable string
  /// e.g. "21 Nov 2026"
  static String formatDate(DateTime dateTime) {
    final ist = toIST(dateTime);
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return '${ist.day.toString().padLeft(2, '0')} ${months[ist.month - 1]} ${ist.year}';
  }

  /// Get start of today in IST
  static DateTime startOfToday() {
    final n = now();
    return DateTime(n.year, n.month, n.day);
  }
}
