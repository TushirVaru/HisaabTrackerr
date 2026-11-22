package com.example.unified_app

import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val CHANNEL = "com.example.unified_app/native"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "updateWidgets" -> {
                    result.success(true)
                }
                "getLaunchAction" -> {
                    result.success(null)
                }
                "canDrawOverlays" -> {
                    result.success(true)
                }
                "areNotificationsEnabled" -> {
                    result.success(true)
                }
                "hasSmsPermission" -> {
                    result.success(true)
                }
                "isBatteryOptimizationIgnored" -> {
                    result.success(true)
                }
                "isAccessibilityServiceEnabled" -> {
                    result.success(false)
                }
                "canWriteSecureSettings" -> {
                    result.success(false)
                }
                "hasUsageStatsPermission" -> {
                    result.success(false)
                }
                "canScheduleExactAlarms" -> {
                    result.success(true)
                }
                "getDailyStatementConfig" -> {
                    val map = HashMap<String, Any>()
                    map["enabled"] = false
                    map["phone"] = ""
                    map["hour"] = 21
                    map["minute"] = 0
                    result.success(map)
                }
                "saveDailyStatementConfig" -> {
                    result.success(true)
                }
                "backupDatabase" -> {
                    val map = HashMap<String, Any>()
                    map["status"] = "success"
                    map["path"] = context.getDatabasePath("hisaab_tracker.db").absolutePath
                    result.success(map)
                }
                "restoreDatabase" -> {
                    val map = HashMap<String, Any>()
                    map["status"] = "success"
                    result.success(map)
                }
                "scanTodaySms" -> {
                    val map = HashMap<String, Any>()
                    map["processed"] = 0
                    result.success(map)
                }
                "exportPdfStatement" -> {
                    val map = HashMap<String, Any>()
                    map["status"] = "success"
                    map["fileName"] = "Hisaab_Statement.pdf"
                    result.success(map)
                }
                "exportCsvFile" -> {
                    val map = HashMap<String, Any>()
                    map["status"] = "success"
                    map["path"] = context.getExternalFilesDir(null)?.absolutePath ?: ""
                    result.success(map)
                }
                "pickAndExtractPdf" -> {
                    val map = HashMap<String, Any>()
                    map["success"] = true
                    map["fileName"] = "Statement.pdf"
                    map["text"] = ""
                    result.success(map)
                }
                "testSendDailyStatement" -> {
                    val map = HashMap<String, Any>()
                    map["status"] = "queued"
                    result.success(map)
                }
                "requestOverlayPermission",
                "requestSmsPermission",
                "requestIgnoreBatteryOptimization",
                "openNotificationSettings",
                "openAppSettings",
                "openAccessibilitySettings",
                "openUsageStatsSettings",
                "openExactAlarmSettings" -> {
                    result.success(null)
                }
                else -> {
                    result.notImplemented()
                }
            }
        }
    }
}
