import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Configuration and environment variables management.
/// Priority: `--dart-define` first, then `.env` fallback.
class Env {
  Env._();

  static const String _dartDefineUrl = String.fromEnvironment('BACKEND_URL');
  static const String _dartDefineAnonKey = String.fromEnvironment('BACKEND_ANON_KEY');
  static const String _dartDefineEnv = String.fromEnvironment('ENV', defaultValue: 'dev');
  static const String _dartDefinePartyApiUrl = String.fromEnvironment('PARTYTRACKER_API_BASE_URL');

  static String _backendUrl = '';
  static String _backendAnonKey = '';
  static String _environment = 'dev';
  static String _partyTrackerApiBaseUrl = '';

  static String get backendUrl => _backendUrl;
  static String get backendAnonKey => _backendAnonKey;
  static String get environment => _environment;
  static String get partyTrackerApiBaseUrl => _partyTrackerApiBaseUrl;
  static bool get isProduction => _environment == 'prod' || _environment == 'production';

  static String get emailApiKey =>
      const String.fromEnvironment('EMAIL_API_KEY').isNotEmpty
          ? const String.fromEnvironment('EMAIL_API_KEY')
          : (dotenv.isInitialized ? (dotenv.maybeGet('EMAIL_API_KEY') ?? '') : '');

  static String get emailApiUrl =>
      const String.fromEnvironment('EMAIL_API_URL').isNotEmpty
          ? const String.fromEnvironment('EMAIL_API_URL')
          : (dotenv.isInitialized ? (dotenv.maybeGet('EMAIL_API_URL') ?? '') : '');

  static String get emailFrom =>
      const String.fromEnvironment('EMAIL_FROM').isNotEmpty
          ? const String.fromEnvironment('EMAIL_FROM')
          : (dotenv.isInitialized ? (dotenv.maybeGet('EMAIL_FROM') ?? 'HisaabTrackerr <notifications@hisaabtrackerr.com>') : 'HisaabTrackerr <notifications@hisaabtrackerr.com>');

  /// Initialize environment configuration
  static Future<void> init() async {
    try {
      await dotenv.load(fileName: '.env');
    } catch (_) {
      // .env is optional when using --dart-define
    }

    _backendUrl = (_dartDefineUrl.isNotEmpty
        ? _dartDefineUrl
        : (dotenv.isInitialized ? (dotenv.maybeGet('SUPABASE_URL') ?? dotenv.maybeGet('BACKEND_URL')) : null) ?? '').trim();

    _backendAnonKey = (_dartDefineAnonKey.isNotEmpty
        ? _dartDefineAnonKey
        : (dotenv.isInitialized ? (dotenv.maybeGet('SUPABASE_ANON_KEY') ?? dotenv.maybeGet('BACKEND_ANON_KEY')) : null) ?? '').trim();

    _environment = (_dartDefineEnv.isNotEmpty
        ? _dartDefineEnv
        : (dotenv.isInitialized ? dotenv.maybeGet('ENV') : null) ?? 'dev').trim();

    _partyTrackerApiBaseUrl = (_dartDefinePartyApiUrl.isNotEmpty
            ? _dartDefinePartyApiUrl
            : (dotenv.isInitialized ? dotenv.maybeGet('PARTYTRACKER_API_BASE_URL') : null) ?? '')
        .trim()
        .replaceAll(RegExp(r'/+$'), '');
  }
}
