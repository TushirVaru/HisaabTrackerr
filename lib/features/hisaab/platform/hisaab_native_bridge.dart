import 'package:flutter/services.dart';

/// MethodChannel bridge to the Android native Kotlin SMS/storage integration.
class HisaabNativeBridge {
  static const String channelName = 'com.example.unified_hub/native';
  static const MethodChannel _channel = MethodChannel(channelName);

  HisaabNativeBridge._();
  static final HisaabNativeBridge instance = HisaabNativeBridge._();

  static Future<T?> _invoke<T>(String method, [dynamic arguments]) async {
    try {
      return await _channel.invokeMethod<T>(method, arguments);
    } catch (_) {
      return null;
    }
  }

  static Future<Map<K, V>?> _invokeMapMethod<K, V>(String method, [dynamic arguments]) async {
    try {
      return await _channel.invokeMapMethod<K, V>(method, arguments);
    } catch (_) {
      return null;
    }
  }

  /// Ping the native bridge
  Future<String?> ping() async {
    return await _invoke<String>('ping');
  }

  /// Refreshes home screen widgets with latest balances & transactions
  Future<bool> updateWidgets() async {
    return await _invoke<bool>('updateWidgets') ?? false;
  }

  /// Gets launch action if app was opened via widget button
  Future<String?> getLaunchAction() async {
    return await _invoke<String>('getLaunchAction');
  }

  /// Check if SYSTEM_ALERT_WINDOW is granted
  Future<bool> canDrawOverlays() async {
    return await _invoke<bool>('canDrawOverlays') ?? false;
  }

  Future<void> requestOverlayPermission() async {
    await _invoke('requestOverlayPermission');
  }

  Future<bool> areNotificationsEnabled() async {
    return await _invoke<bool>('areNotificationsEnabled') ?? false;
  }

  Future<bool> hasSmsPermission() async {
    return await _invoke<bool>('hasSmsPermission') ?? false;
  }

  Future<void> requestSmsPermission() async {
    await _invoke('requestSmsPermission');
  }

  Future<bool> isBatteryOptimizationIgnored() async {
    return await _invoke<bool>('isBatteryOptimizationIgnored') ?? false;
  }

  Future<void> requestIgnoreBatteryOptimization() async {
    await _invoke('requestIgnoreBatteryOptimization');
  }

  Future<void> openNotificationSettings() async {
    await _invoke('openNotificationSettings');
  }

  Future<void> openAppSettings() async {
    await _invoke('openAppSettings');
  }

  Future<Map<String, dynamic>?> exportCsvFile(String content) async {
    return await _invokeMapMethod<String, dynamic>('exportCsvFile', {'content': content});
  }

  Future<Map<String, dynamic>?> backupDatabase() async {
    return await _invokeMapMethod<String, dynamic>('backupDatabase');
  }

  Future<Map<String, dynamic>?> restoreDatabase() async {
    return await _invokeMapMethod<String, dynamic>('restoreDatabase');
  }

  Future<Map<String, dynamic>?> scanTodaySms() async {
    return await _invokeMapMethod<String, dynamic>('scanTodaySms');
  }

  Future<Map<String, dynamic>?> getDailyStatementConfig() async {
    return await _invokeMapMethod<String, dynamic>('getDailyStatementConfig');
  }

  Future<bool> saveDailyStatementConfig(Map<String, dynamic> config) async {
    return await _invoke<bool>('saveDailyStatementConfig', config) ?? false;
  }

  Future<bool> isAccessibilityServiceEnabled() async {
    return await _invoke<bool>('isAccessibilityServiceEnabled') ?? false;
  }

  Future<void> openAccessibilitySettings() async {
    await _invoke('openAccessibilitySettings');
  }

  Future<bool> canWriteSecureSettings() async {
    return await _invoke<bool>('canWriteSecureSettings') ?? false;
  }

  Future<bool> hasUsageStatsPermission() async {
    return await _invoke<bool>('hasUsageStatsPermission') ?? false;
  }

  Future<void> openUsageStatsSettings() async {
    await _invoke('openUsageStatsSettings');
  }

  Future<bool> canScheduleExactAlarms() async {
    return await _invoke<bool>('canScheduleExactAlarms') ?? false;
  }

  Future<void> openExactAlarmSettings() async {
    await _invoke('openExactAlarmSettings');
  }

  Future<Map<String, dynamic>?> testSendDailyStatement(String phone) async {
    return await _invokeMapMethod<String, dynamic>('testSendDailyStatement', {'phone': phone});
  }

  Future<Map<String, dynamic>?> testTriggerAlarmIn5Seconds() async {
    return await _invokeMapMethod<String, dynamic>('testTriggerAlarmIn5Seconds');
  }

  Future<Map<String, dynamic>?> testA11yToggle() async {
    return await _invokeMapMethod<String, dynamic>('testA11yToggle');
  }

  Future<Map<String, dynamic>?> checkPreflight() async {
    return await _invokeMapMethod<String, dynamic>('checkPreflight');
  }

  Future<Map<String, dynamic>?> pickAndExtractPdf() async {
    return await _invokeMapMethod<String, dynamic>('pickAndExtractPdf');
  }

  Future<Map<String, dynamic>?> extractPdfWithPassword(String path, String password) async {
    return await _invokeMapMethod<String, dynamic>('extractPdfWithPassword', {
      'path': path,
      'password': password,
    });
  }

  Future<Map<String, dynamic>?> exportPdfStatement({
    int? startDate,
    int? endDate,
    String language = 'en',
  }) async {
    final now = DateTime.now();
    return await _invokeMapMethod<String, dynamic>('exportPdfStatement', {
      'startDate': startDate ?? now.subtract(const Duration(days: 30)).millisecondsSinceEpoch,
      'endDate': endDate ?? now.millisecondsSinceEpoch,
      'language': language,
    });
  }
}
