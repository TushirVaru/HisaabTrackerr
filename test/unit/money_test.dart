import 'package:flutter_test/flutter_test.dart';
import 'package:unified_app/core/utils/money.dart';

void main() {
  group('Money utility tests', () {
    test('Formats positive INR minor units correctly', () {
      expect(Money.format(5000, currency: 'INR'), '₹50.00');
      expect(Money.format(50, currency: 'INR'), '₹0.50');
      expect(Money.format(10050, currency: 'INR'), '₹100.50');
    });

    test('Formats INR amounts using Indian numbering system', () {
      expect(Money.format(100000, currency: 'INR'), '₹1,000.00');
      expect(Money.format(10000000, currency: 'INR'), '₹1,00,000.00');
      expect(Money.format(-46653955, currency: 'INR'), '-₹4,66,539.55');
      expect(Money.format(1234567890, currency: 'INR'), '₹1,23,45,678.90');
    });

    test('Formats negative minor units correctly', () {
      expect(Money.format(-5000, currency: 'INR'), '-₹50.00');
      expect(Money.format(-75, currency: 'INR'), '-₹0.75');
    });

    test('Zero decimal currencies (e.g. JPY)', () {
      expect(Money.format(500, currency: 'JPY'), '¥500');
      expect(Money.format(-1200, currency: 'JPY'), '-¥1200');
    });

    test('Three decimal currencies (e.g. KWD)', () {
      expect(Money.format(1500, currency: 'KWD'), 'KD 1.500');
    });

    test('Parses formatted strings to minor units', () {
      expect(Money.parseToMinor('50.00', currency: 'INR'), 5000);
      expect(Money.parseToMinor('₹100.50', currency: 'INR'), 10050);
      expect(Money.parseToMinor('-25.25', currency: 'INR'), -2525);
    });

    test('Major and minor unit conversions', () {
      expect(Money.fromMajor(50.0, currency: 'INR'), 5000);
      expect(Money.toMajor(5000, currency: 'INR'), 50.0);
    });
  });
}
