/// Input and form field validation helpers for auth and ledger forms.
class Validators {
  Validators._();

  static final RegExp _emailRegExp = RegExp(
    r'^[a-zA-Z0-9.!#$%&’*+/=?^_`{|}~-]+@[a-zA-Z0-9-]+(?:\.[a-zA-Z0-9-]+)+$',
  );

  static final RegExp _usernameRegExp = RegExp(r'^[a-zA-Z0-9_]{4,20}$');

  /// Validate email address
  static String? validateEmail(String? value) {
    final val = value?.trim() ?? '';
    if (val.isEmpty) return 'Email is required';
    if (!_emailRegExp.hasMatch(val)) return 'Please enter a valid email address';
    return null;
  }

  /// Validate username (4-20 alphanumeric characters or underscore)
  static String? validateUsername(String? value) {
    final val = value?.trim() ?? '';
    if (val.isEmpty) return 'Username is required';
    if (val.length < 4) return 'Username must be at least 4 characters';
    if (val.length > 20) return 'Username must be at most 20 characters';
    if (!_usernameRegExp.hasMatch(val)) {
      return 'Only letters, numbers, and underscores are allowed';
    }
    return null;
  }

  /// Validate password (at least 8 characters)
  static String? validatePassword(String? value) {
    final val = value ?? '';
    if (val.isEmpty) return 'Password is required';
    if (val.length < 8) return 'Password must be at least 8 characters';
    return null;
  }

  /// Validate required field
  static String? validateRequired(String? value, {String fieldName = 'This field'}) {
    final val = value?.trim() ?? '';
    if (val.isEmpty) return '$fieldName is required';
    return null;
  }

  /// Validate numeric amount
  static String? validateAmount(String? value) {
    final val = value?.trim() ?? '';
    if (val.isEmpty) return 'Amount is required';
    final parsed = double.tryParse(val);
    if (parsed == null || parsed <= 0) return 'Enter a valid amount greater than 0';
    if (parsed > 100000000) return 'Amount exceeds reasonable limit';
    return null;
  }

  // Short syntax aliases
  static String? email(String? value) => validateEmail(value);
  static String? username(String? value) => validateUsername(value);
  static String? password(String? value) => validatePassword(value);
  static String? required(String? value, [String fieldName = 'This field']) => validateRequired(value, fieldName: fieldName);
  static String? amount(String? value) => validateAmount(value);
}
