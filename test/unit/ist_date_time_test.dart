import 'package:flutter_test/flutter_test.dart';
import 'package:unified_app/core/utils/ist_date_time.dart';

void main() {
  group('ISTDateTime utility tests', () {
    test('Converts UTC to IST (+5:30 offset)', () {
      final utc = DateTime.utc(2026, 11, 21, 18, 30); // 18:30 UTC
      final ist = ISTDateTime.toIST(utc);

      expect(ist.year, 2026);
      expect(ist.month, 11);
      expect(ist.day, 22);
      expect(ist.hour, 0);
      expect(ist.minute, 0);
    });

    test('Leap year detection', () {
      expect(ISTDateTime.isLeapYear(2024), isTrue);
      expect(ISTDateTime.isLeapYear(2026), isFalse);
      expect(ISTDateTime.isLeapYear(2000), isTrue);
      expect(ISTDateTime.isLeapYear(1900), isFalse);
    });

    test('Feb 29 birthday in non-leap year falls on Feb 28 (BDY-3)', () {
      final referenceDate = DateTime.utc(2025, 1, 1);
      final nextBday = ISTDateTime.getNextBirthday(29, 2, from: referenceDate);

      // 2025 is non-leap year, must fall on Feb 28
      expect(nextBday.year, 2025);
      expect(nextBday.month, 2);
      expect(nextBday.day, 28);
    });

    test('Feb 29 birthday in leap year stays Feb 29', () {
      final referenceDate = DateTime.utc(2024, 1, 1);
      final nextBday = ISTDateTime.getNextBirthday(29, 2, from: referenceDate);

      // 2024 is leap year
      expect(nextBday.year, 2024);
      expect(nextBday.month, 2);
      expect(nextBday.day, 29);
    });

    test('Days until birthday calculation', () {
      final from = DateTime.utc(2026, 5, 10);
      final days = ISTDateTime.getDaysUntilBirthday(15, 5, from: from);
      expect(days, 5);
    });
  });
}
