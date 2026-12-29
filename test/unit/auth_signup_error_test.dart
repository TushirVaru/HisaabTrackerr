import 'package:flutter_test/flutter_test.dart';
import 'package:unified_app/features/auth/presentation/controllers/auth_controller.dart';

void main() {
  group('formatSignUpErrorMessage', () {
    test('maps duplicate username error from DB trigger', () {
      expect(
        formatSignUpErrorMessage('Database error saving new user'),
        'That username is already taken. Please choose a different username.',
      );
    });

    test('maps explicit unique username errors', () {
      expect(
        formatSignUpErrorMessage(
          'duplicate key value violates unique constraint "profiles_username_lower_uidx"',
        ),
        'That username is already taken. Please choose a different username.',
      );
    });

    test('leaves unrelated auth errors unchanged', () {
      expect(
        formatSignUpErrorMessage('User already registered'),
        'User already registered',
      );
      expect(
        formatSignUpErrorMessage('Password should be at least 6 characters'),
        'Password should be at least 6 characters',
      );
    });
  });

  group('email confirmation helpers', () {
    test('detects unconfirmed email errors', () {
      expect(isEmailNotConfirmedError('Email not confirmed'), isTrue);
      expect(
        isEmailNotConfirmedError('Please confirm your email before signing in.'),
        isTrue,
      );
      expect(isEmailNotConfirmedError('Invalid login credentials'), isFalse);
    });

    test('formats unconfirmed sign-in message clearly', () {
      expect(
        formatSignInErrorMessage('Email not confirmed'),
        'Please confirm your email before signing in. Check your inbox or resend the confirmation email.',
      );
      expect(
        formatSignInErrorMessage('Invalid login credentials'),
        'Invalid login credentials',
      );
    });
  });
}
