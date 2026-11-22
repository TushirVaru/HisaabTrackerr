import 'package:flutter/services.dart';

/// Typed wrapper for the Android Kotlin native MethodChannel (Part 5.10)
/// Channel: `com.example.unified_app/native`
class HisaabNativeBridge {
  static const String channelName = 'com.example.unified_app/native';
  static const MethodChannel _channel = MethodChannel(channelName);

  HisaabNativeBridge._();
  static final HisaabNativeBridge instance = HisaabNativeBridge._();

  /// Refreshes home screen widgets with latest balances & transactions
  Future<bool> updateWidgets() async {
    try {
      final res = await _channel.invokeMethod<bool>('updateWidgets');
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Gets launch action if app was opened via widget button
  Future<String?> getLaunchAction() async {
    try {
      return await _channel.invokeMethod<String>('getLaunchAction');
    } catch (_) {
      return null;
    }
  }

  /// Check if SYSTEM_ALERT_WINDOW is granted
  Future<bool> canDrawOverlays() async {
    try {
      return await _channel.invokeMethod<bool>('canDrawOverlays') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> requestOverlayPermission() async {
    try {
      await _channel.invokeMethod('requestOverlayPermission');
    } catch (_) {}
  }

  Future<bool> areNotificationsEnabled() async {
    try {
      return await _channel.invokeMethod<bool>('areNotificationsEnabled') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> hasSmsPermission() async {
    try {
      return await _channel.invokeMethod<bool>('hasSmsPermission') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> requestSmsPermission() async {
    try {
      await _channel.invokeMethod('requestSmsPermission');
    } catch (_) {}
  }

  Future<bool> isBatteryOptimizationIgnored() async {
    try {
      return await _channel.invokeMethod<bool>('isBatteryOptimizationIgnored') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> requestIgnoreBatteryOptimization() async {
    try {
      await _channel.invokeMethod('requestIgnoreBatteryOptimization');
    } catch (_) {}
  }

  Future<void> openNotificationSettings() async {
    try {
      await _channel.invokeMethod('openNotificationSettings');
    } catch (_) {}
  }

  Future<void> openAppSettings() async {
    try {
      await _channel.invokeMethod('openAppSettings');
    } catch (_) {}
  }

  Future<Map<String, dynamic>?> exportCsvFile(String content) async {
    try {
      final res = await _channel.invokeMapMethod<String, dynamic>('exportCsvFile', {'content': content});
      return res;
    } catch (_) {
      return null;
    }
  }

  Future<Map<String, dynamic>?> backupDatabase() async {
    try {
      return await _channel.invokeMapMethod<String, dynamic>('backupDatabase');
    } catch (_) {
      return null;
    }
  }

  Future<Map<String, dynamic>?> restoreDatabase() async {
    try {
      return await _channel.invokeMapMethod<String, dynamic>('restoreDatabase');
    } catch (_) {
      return null;
    }
  }

  Future<Map<String, dynamic>?> scanTodaySms() async {
    try {
      return await _channel.invokeMapMethod<String, dynamic>('scanTodaySms');
    } catch (_) {
      return null;
    }
  }

  Future<Map<String, dynamic>?> getDailyStatementConfig() async {
    try {
      return await _channel.invokeMapMethod<String, dynamic>('getDailyStatementConfig');
    } catch (_) {
      return null;
    }
  }

  Future<bool> saveDailyStatementConfig(Map<String, dynamic> config) async {
    try {
      return await _channel.invokeMethod<bool>('saveDailyStatementConfig', config) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> isAccessibilityServiceEnabled() async {
    try {
      return await _channel.invokeMethod<bool>('isAccessibilityServiceEnabled') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> openAccessibilitySettings() async {
    try {
      await _channel.invokeMethod('openAccessibilitySettings');
    } catch (_) {}
  }

  Future<bool> canWriteSecureSettings() async {
    try {
      return await _channel.invokeMethod<bool>('canWriteSecureSettings') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> hasUsageStatsPermission() async {
    try {
      return await _channel.invokeMethod<bool>('hasUsageStatsPermission') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> openUsageStatsSettings() async {
    try {
      await _channel.invokeMethod('openUsageStatsSettings');
    } catch (_) {}
  }

  Future<bool> canScheduleExactAlarms() async {
    try {
      return await _channel.invokeMethod<bool>('canScheduleExactAlarms') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> openExactAlarmSettings() async {
    try {
      await _channel.invokeMethod('openExactAlarmSettings');
    } catch (_) {}
  }

  Future<Map<String, dynamic>?> testSendDailyStatement(String phone) async {
    try {
      return await _channel.invokeMapMethod<String, dynamic>('testSendDailyStatement', {'phone': phone});
    } catch (_) {
      return null;
    }
  }

  Future<Map<String, dynamic>?> pickAndExtractPdf() async {
    try {
      return await _channel.invokeMapMethod<String, dynamic>('pickAndExtractPdf');
    } catch (_) {
      return null;
    }
  }

  Future<Map<String, dynamic>?> exportPdfStatement({
    int? startDate,
    int? endDate,
    String language = 'en',
  }) async {
    try {
      final now = DateTime.now();
      return await _channel.invokeMapMethod<String, dynamic>('exportPdfStatement', {
        'startDate': startDate ?? now.subtract(const Duration(days: 30)).millisecondsSinceEpoch,
        'endDate': endDate ?? now.millisecondsSinceEpoch,
        'language': language,
      });
    } catch (_) {
      return null;
    }
  }
}
