import 'package:flutter_test/flutter_test.dart';
import 'package:unified_app/core/utils/validators.dart';

void main() {
  group('Validators tests', () {
    test('Email validator', () {
      expect(Validators.validateEmail(''), isNotNull);
      expect(Validators.validateEmail('invalid-email'), isNotNull);
      expect(Validators.validateEmail('user@test'), isNotNull);
      expect(Validators.validateEmail('user@test.com'), isNull);
    });

    test('Username validator (4-20 chars alphanumeric + underscore)', () {
      expect(Validators.validateUsername(''), isNotNull);
      expect(Validators.validateUsername('abc'), isNotNull); // Too short
      expect(Validators.validateUsername('this_is_a_very_long_username_exceeding_limit'), isNotNull);
      expect(Validators.validateUsername('user-invalid'), isNotNull); // Hyphen not allowed
      expect(Validators.validateUsername('valid_user_123'), isNull);
    });

    test('Password validator (8+ chars)', () {
      expect(Validators.validatePassword(''), isNotNull);
      expect(Validators.validatePassword('1234567'), isNotNull); // 7 chars
      expect(Validators.validatePassword('password123'), isNull);
    });

    test('Amount validator', () {
      expect(Validators.validateAmount(''), isNotNull);
      expect(Validators.validateAmount('-50'), isNotNull);
      expect(Validators.validateAmount('0'), isNotNull);
      expect(Validators.validateAmount('abc'), isNotNull);
      expect(Validators.validateAmount('150.50'), isNull);
    });
  });
}
