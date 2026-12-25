package com.example.unified_hub

import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import com.example.unified_hub.parser.RuleRepository

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.app.NotificationManagerCompat
import com.example.unified_hub.ui.OverlayService
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

class MainActivity: FlutterActivity() {
    private val CHANNEL = "com.example.unified_hub/native"

    private var launchAction: String? = null
    private var pendingResult: MethodChannel.Result? = null
    private var pendingCsvContent: String? = null
    private var pendingPdfExportConfig: Map<String, Any?>? = null

    companion object {
        private const val REQUEST_CODE_EXPORT_CSV = 9001
        private const val REQUEST_CODE_BACKUP_DB = 9002
        private const val REQUEST_CODE_RESTORE_DB = 9003
        private const val REQUEST_CODE_PICK_PDF = 9004
        private const val REQUEST_CODE_EXPORT_PDF_STATEMENT = 9005
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        RuleRepository.initFromContext(applicationContext)
        try {
            com.tom_roush.pdfbox.android.PDFBoxResourceLoader.init(applicationContext)
        } catch (_: Exception) {}

        // State recovery: Clean up any stale dispatch from a mid-flight crash or reboot
        try {
            val prefs = getSharedPreferences("daily_statement_prefs", android.content.Context.MODE_PRIVATE)
            if (prefs.getString("dispatch_state", "idle") == "running") {
                prefs.edit().putString("dispatch_state", "idle").apply()
                com.example.unified_hub.util.A11yToggler.disable(applicationContext)
                com.example.unified_hub.receiver.FailsafeReceiver.cancelFailsafe(applicationContext)
            }
        } catch (_: Exception) {}

        launchAction = intent?.getStringExtra("action")
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val action = intent.getStringExtra("action")
        if (action != null) {
            launchAction = action
            flutterEngine?.dartExecutor?.binaryMessenger?.let { messenger ->
                MethodChannel(messenger, CHANNEL).invokeMethod("onWidgetAction", action)
            }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "updateWidgets" -> {
                    com.example.unified_hub.widget.HisaabWidgetProvider.updateAllWidgets(this)
                    result.success(true)
                }
                "getLaunchAction" -> {
                    val act = launchAction
                    launchAction = null
                    result.success(act)
                }
                "ping" -> {
                    result.success("pong")
                }
                "hasPartyPassword" -> {
                    val prefs = getSharedPreferences("party_lock_prefs", android.content.Context.MODE_PRIVATE)
                    result.success(!prefs.getString("password_hash", null).isNullOrEmpty())
                }
                "isPartyBiometricEnabled" -> {
                    val prefs = getSharedPreferences("party_lock_prefs", android.content.Context.MODE_PRIVATE)
                    result.success(prefs.getBoolean("biometric_enabled", false))
                }
                "setPartyBiometricEnabled" -> {
                    val enabled = call.argument<Boolean>("enabled") ?: false
                    val prefs = getSharedPreferences("party_lock_prefs", android.content.Context.MODE_PRIVATE)
                    prefs.edit().putBoolean("biometric_enabled", enabled).apply()
                    result.success(true)
                }
                "setPartyPassword" -> {
                    val password = call.argument<String>("password") ?: ""
                    if (password.length < 4) {
                        result.success(false)
                    } else {
                        val saltBytes = ByteArray(16)
                        java.security.SecureRandom().nextBytes(saltBytes)
                        val saltHex = saltBytes.joinToString("") { "%02x".format(it) }
                        val md = java.security.MessageDigest.getInstance("SHA-256")
                        val hashHex = md.digest("$saltHex:$password".toByteArray(Charsets.UTF_8))
                            .joinToString("") { "%02x".format(it) }
                        val recoveryB64 = android.util.Base64.encodeToString(
                            password.toByteArray(Charsets.UTF_8),
                            android.util.Base64.NO_WRAP
                        )
                        val prefs = getSharedPreferences("party_lock_prefs", android.content.Context.MODE_PRIVATE)
                        prefs.edit()
                            .putString("password_hash", "$saltHex:$hashHex")
                            .putString("password_recovery_b64", recoveryB64)
                            .apply()
                        result.success(true)
                    }
                }
                "getPartyPasswordForRecovery" -> {
                    val prefs = getSharedPreferences("party_lock_prefs", android.content.Context.MODE_PRIVATE)
                    val recoveryB64 = prefs.getString("password_recovery_b64", null)
                    if (recoveryB64.isNullOrEmpty()) {
                        result.success(null)
                    } else {
                        try {
                            val decoded = String(
                                android.util.Base64.decode(recoveryB64, android.util.Base64.NO_WRAP),
                                Charsets.UTF_8
                            )
                            result.success(decoded)
                        } catch (_: Exception) {
                            result.success(null)
                        }
                    }
                }
                "clearPartyPassword" -> {
                    val prefs = getSharedPreferences("party_lock_prefs", android.content.Context.MODE_PRIVATE)
                    prefs.edit()
                        .remove("password_hash")
                        .remove("password_recovery_b64")
                        .putBoolean("biometric_enabled", false)
                        .apply()
                    result.success(true)
                }
                "verifyPartyPassword" -> {
                    val password = call.argument<String>("password") ?: ""
                    val prefs = getSharedPreferences("party_lock_prefs", android.content.Context.MODE_PRIVATE)
                    val stored = prefs.getString("password_hash", null)
                    if (stored.isNullOrEmpty() || !stored.contains(":")) {
                        result.success(false)
                    } else {
                        val parts = stored.split(":", limit = 2)
                        val saltHex = parts[0]
                        val expectedHex = parts[1]
                        val md = java.security.MessageDigest.getInstance("SHA-256")
                        val actualHex = md.digest("$saltHex:$password".toByteArray(Charsets.UTF_8))
                            .joinToString("") { "%02x".format(it) }
                        result.success(
                            java.security.MessageDigest.isEqual(
                                expectedHex.toByteArray(Charsets.UTF_8),
                                actualHex.toByteArray(Charsets.UTF_8)
                            )
                        )
                    }
                }
                "canUseBiometric" -> {
                    val km = getSystemService(android.content.Context.KEYGUARD_SERVICE) as android.app.KeyguardManager
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                        val bm = getSystemService(android.hardware.biometrics.BiometricManager::class.java)
                        val authenticators =
                            android.hardware.biometrics.BiometricManager.Authenticators.BIOMETRIC_STRONG or
                                android.hardware.biometrics.BiometricManager.Authenticators.BIOMETRIC_WEAK or
                                android.hardware.biometrics.BiometricManager.Authenticators.DEVICE_CREDENTIAL
                        val canAuth = bm?.canAuthenticate(authenticators) ==
                            android.hardware.biometrics.BiometricManager.BIOMETRIC_SUCCESS
                        result.success(canAuth || km.isDeviceSecure)
                    } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                        result.success(km.isDeviceSecure)
                    } else {
                        result.success(false)
                    }
                }
                "authenticateBiometric" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                        try {
                            val cancelSignal = android.os.CancellationSignal()
                            val executor = mainExecutor
                            var replied = false
                            val safeReply: (Boolean) -> Unit = { ok ->
                                if (!replied) {
                                    replied = true
                                    runOnUiThread { result.success(ok) }
                                }
                            }
                            val promptBuilder = android.hardware.biometrics.BiometricPrompt.Builder(this)
                                .setTitle("Unlock Party Tracker")
                                .setSubtitle("Use your device biometric or screen lock")
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                                // Note: Do NOT call setNegativeButton when DEVICE_CREDENTIAL is included.
                                promptBuilder.setAllowedAuthenticators(
                                    android.hardware.biometrics.BiometricManager.Authenticators.BIOMETRIC_STRONG or
                                        android.hardware.biometrics.BiometricManager.Authenticators.BIOMETRIC_WEAK or
                                        android.hardware.biometrics.BiometricManager.Authenticators.DEVICE_CREDENTIAL
                                )
                            } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                                promptBuilder.setDeviceCredentialAllowed(true)
                            } else {
                                promptBuilder.setNegativeButton("Cancel", executor) { _, _ ->
                                    safeReply(false)
                                }
                            }
                            val prompt = promptBuilder.build()
                            prompt.authenticate(
                                cancelSignal,
                                executor,
                                object : android.hardware.biometrics.BiometricPrompt.AuthenticationCallback() {
                                    override fun onAuthenticationSucceeded(authResult: android.hardware.biometrics.BiometricPrompt.AuthenticationResult?) {
                                        safeReply(true)
                                    }
                                    override fun onAuthenticationError(errorCode: Int, errString: CharSequence?) {
                                        android.util.Log.w("PartyBiometric", "Biometric error $errorCode: $errString")
                                        safeReply(false)
                                    }
                                    override fun onAuthenticationFailed() {
                                        // Allow user to retry biometric
                                    }
                                }
                            )
                        } catch (e: Exception) {
                            android.util.Log.e("PartyBiometric", "BiometricPrompt failed", e)
                            result.success(false)
                        }
                    } else {
                        result.success(false)
                    }
                }
                "canDrawOverlays" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                        result.success(Settings.canDrawOverlays(this))
                    } else {
                        result.success(true)
                    }
                }
                "requestOverlayPermission" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                        val intent = Intent(
                            Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                            Uri.parse("package:$packageName")
                        )
                        startActivity(intent)
                    }
                    result.success(true)
                }
                "showChatNotification" -> {
                    val title = call.argument<String>("title") ?: "HisaabTrackerr"
                    val body = call.argument<String>("body") ?: ""
                    val groupName = call.argument<String>("groupName") ?: title
                    val senderName = call.argument<String>("senderName") ?: "Member"
                    val messageText = call.argument<String>("messageText") ?: body
                    val isChat = call.argument<Boolean>("isChat") ?: false
                    val notifId = call.argument<Int>("id") ?: (System.currentTimeMillis() and 0x7fffffff).toInt()
                    try {
                        val nm = getSystemService(android.content.Context.NOTIFICATION_SERVICE) as android.app.NotificationManager
                        val channelId = "split_chat_channel"
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            val channel = android.app.NotificationChannel(
                                channelId,
                                "Split Group Chat",
                                android.app.NotificationManager.IMPORTANCE_HIGH
                            ).apply {
                                description = "WhatsApp-style notifications for Split group messages and mentions"
                                enableVibration(true)
                                enableLights(true)
                            }
                            nm.createNotificationChannel(channel)
                        }
                        val launchIntent = packageManager.getLaunchIntentForPackage(packageName)?.apply {
                            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
                        }
                        val pendingIntent = if (launchIntent != null) {
                            android.app.PendingIntent.getActivity(
                                this,
                                notifId,
                                launchIntent,
                                android.app.PendingIntent.FLAG_UPDATE_CURRENT or android.app.PendingIntent.FLAG_IMMUTABLE
                            )
                        } else null

                        val builder = androidx.core.app.NotificationCompat.Builder(this, channelId)
                            .setSmallIcon(R.mipmap.ic_launcher)
                            .setColor(0xFF00F5D4.toInt())
                            .setCategory(androidx.core.app.NotificationCompat.CATEGORY_MESSAGE)
                            .setDefaults(androidx.core.app.NotificationCompat.DEFAULT_ALL)
                            .setPriority(androidx.core.app.NotificationCompat.PRIORITY_HIGH)
                            .setAutoCancel(true)
                            .setShowWhen(true)

                        if (isChat) {
                            val me = androidx.core.app.Person.Builder().setName("You").build()
                            val sender = androidx.core.app.Person.Builder().setName(senderName).build()
                            val msgStyle = androidx.core.app.NotificationCompat.MessagingStyle(me)
                                .setConversationTitle(groupName)
                                .setGroupConversation(true)
                                .addMessage(messageText, System.currentTimeMillis(), sender)
                            builder
                                .setStyle(msgStyle)
                                .setContentTitle(groupName)
                                .setContentText("$senderName: $messageText")
                                .setSubText("Split Chat")
                        } else {
                            builder
                                .setContentTitle(title)
                                .setContentText(body)
                                .setStyle(androidx.core.app.NotificationCompat.BigTextStyle().bigText(body))
                        }

                        if (pendingIntent != null) builder.setContentIntent(pendingIntent)

                        if (NotificationManagerCompat.from(this).areNotificationsEnabled()) {
                            nm.notify(notifId, builder.build())
                        }
                        result.success(true)
                    } catch (e: Exception) {
                        result.success(false)
                    }
                }
                "getAllPermissionStatuses" -> {
                    val receiveSms = androidx.core.content.ContextCompat.checkSelfPermission(
                        this, android.Manifest.permission.RECEIVE_SMS
                    ) == android.content.pm.PackageManager.PERMISSION_GRANTED
                    val readSms = androidx.core.content.ContextCompat.checkSelfPermission(
                        this, android.Manifest.permission.READ_SMS
                    ) == android.content.pm.PackageManager.PERMISSION_GRANTED
                    val notifEnabled = NotificationManagerCompat.from(this).areNotificationsEnabled()
                    val overlay = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                        Settings.canDrawOverlays(this)
                    } else true
                    val batteryIgnored = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                        val pm = getSystemService(android.content.Context.POWER_SERVICE) as android.os.PowerManager
                        pm.isIgnoringBatteryOptimizations(packageName)
                    } else true
                    val exactAlarm = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                        val am = getSystemService(android.content.Context.ALARM_SERVICE) as android.app.AlarmManager
                        am.canScheduleExactAlarms()
                    } else true

                    result.success(
                        mapOf(
                            "sms" to (receiveSms && readSms),
                            "notifications" to notifEnabled,
                            "overlay" to overlay,
                            "battery" to batteryIgnored,
                            "exactAlarm" to exactAlarm
                        )
                    )
                }
                "requestNotificationPermission" -> {
                    val prefs = getSharedPreferences("permission_prefs", android.content.Context.MODE_PRIVATE)
                    val askedBefore = prefs.getBoolean("asked_notif_perm", false)
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                        val granted = androidx.core.content.ContextCompat.checkSelfPermission(
                            this, android.Manifest.permission.POST_NOTIFICATIONS
                        ) == android.content.pm.PackageManager.PERMISSION_GRANTED
                        val canShowRationale = androidx.core.app.ActivityCompat.shouldShowRequestPermissionRationale(
                            this, android.Manifest.permission.POST_NOTIFICATIONS
                        )
                        if (!granted && (!askedBefore || canShowRationale)) {
                            prefs.edit().putBoolean("asked_notif_perm", true).apply()
                            androidx.core.app.ActivityCompat.requestPermissions(
                                this,
                                arrayOf(android.Manifest.permission.POST_NOTIFICATIONS),
                                102
                            )
                            result.success(true)
                            return@setMethodCallHandler
                        }
                    }
                    if (!NotificationManagerCompat.from(this).areNotificationsEnabled()) {
                        val intent = Intent().apply {
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                                action = Settings.ACTION_APP_NOTIFICATION_SETTINGS
                                putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                            } else {
                                action = "android.settings.APP_NOTIFICATION_SETTINGS"
                                putExtra("app_package", packageName)
                                putExtra("app_uid", applicationInfo.uid)
                            }
                        }
                        try {
                            startActivity(intent)
                        } catch (_: Exception) {
                            startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName")))
                        }
                    }
                    result.success(true)
                }
                "areNotificationsEnabled" -> {
                    result.success(NotificationManagerCompat.from(this).areNotificationsEnabled())
                }

                "hasSmsPermission" -> {
                    val receiveGranted = androidx.core.content.ContextCompat.checkSelfPermission(
                        this, android.Manifest.permission.RECEIVE_SMS
                    ) == android.content.pm.PackageManager.PERMISSION_GRANTED
                    val readGranted = androidx.core.content.ContextCompat.checkSelfPermission(
                        this, android.Manifest.permission.READ_SMS
                    ) == android.content.pm.PackageManager.PERMISSION_GRANTED
                    result.success(receiveGranted && readGranted)
                }
                "requestSmsPermission" -> {
                    androidx.core.app.ActivityCompat.requestPermissions(
                        this,
                        arrayOf(android.Manifest.permission.RECEIVE_SMS, android.Manifest.permission.READ_SMS),
                        101
                    )
                    result.success(true)
                }
                "isBatteryOptimizationIgnored" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                        val pm = getSystemService(android.content.Context.POWER_SERVICE) as android.os.PowerManager
                        result.success(pm.isIgnoringBatteryOptimizations(packageName))
                    } else {
                        result.success(true)
                    }
                }
                "requestIgnoreBatteryOptimization" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                        try {
                            val intent = Intent(
                                Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS,
                                Uri.parse("package:$packageName")
                            )
                            startActivity(intent)
                        } catch (e: Exception) {
                            val intent = Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)
                            startActivity(intent)
                        }
                    }
                    result.success(true)
                }
                "openNotificationSettings" -> {
                    val intent = Intent().apply {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            action = Settings.ACTION_APP_NOTIFICATION_SETTINGS
                            putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                        } else {
                            action = "android.settings.APP_NOTIFICATION_SETTINGS"
                            putExtra("app_package", packageName)
                            putExtra("app_uid", applicationInfo.uid)
                        }
                    }
                    try {
                        startActivity(intent)
                    } catch (e: Exception) {
                        val fallbackIntent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName"))
                        startActivity(fallbackIntent)
                    }
                    result.success(true)
                }
                "openAppSettings" -> {
                    val intent = Intent(
                        Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                        Uri.parse("package:$packageName")
                    )
                    startActivity(intent)
                    result.success(true)
                }
                "exportCsvFile" -> {
                    val content = call.argument<String>("content") ?: ""
                    val fileName = "hisaab_export_${SimpleDateFormat("yyyyMMdd_HHmmss", Locale.getDefault()).format(Date())}.csv"
                    pendingCsvContent = content
                    pendingResult?.error("SUPERSEDED", "New action initiated", null)
                    pendingResult = result
                    val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                        addCategory(Intent.CATEGORY_OPENABLE)
                        type = "text/csv"
                        putExtra(Intent.EXTRA_TITLE, fileName)
                    }
                    try {
                        startActivityForResult(intent, REQUEST_CODE_EXPORT_CSV)
                    } catch (e: Exception) {
                        pendingResult = null
                        pendingCsvContent = null
                        result.error("EXPORT_ERROR", e.message, null)
                    }
                }
                "backupDatabase" -> {
                    val fileName = "hisaab_backup_${SimpleDateFormat("yyyyMMdd_HHmmss", Locale.getDefault()).format(Date())}.db"
                    pendingResult?.error("SUPERSEDED", "New action initiated", null)
                    pendingResult = result
                    val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                        addCategory(Intent.CATEGORY_OPENABLE)
                        type = "application/octet-stream"
                        putExtra(Intent.EXTRA_TITLE, fileName)
                    }
                    try {
                        startActivityForResult(intent, REQUEST_CODE_BACKUP_DB)
                    } catch (e: Exception) {
                        pendingResult = null
                        result.error("BACKUP_ERROR", e.message, null)
                    }
                }
                "restoreDatabase" -> {
                    pendingResult?.error("SUPERSEDED", "New action initiated", null)
                    pendingResult = result
                    val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                        addCategory(Intent.CATEGORY_OPENABLE)
                        type = "*/*"
                    }
                    try {
                        startActivityForResult(intent, REQUEST_CODE_RESTORE_DB)
                    } catch (e: Exception) {
                        pendingResult = null
                        result.error("RESTORE_ERROR", e.message, null)
                    }
                }
                "scanTodaySms" -> {
                    Thread {
                        try {
                            val dbHelper = com.example.unified_hub.data.AppDatabaseHelper.getInstance(this)
                            val stats = dbHelper.scanTodaySms(this)
                            runOnUiThread {
                                result.success(stats)
                            }
                        } catch (e: Exception) {
                            runOnUiThread {
                                result.error("SCAN_ERROR", e.message, null)
                            }
                        }
                    }.start()
                }
                "getDailyStatementConfig" -> {
                    val isEnabled = com.example.unified_hub.scheduler.DailyStatementScheduler.isEnabled(this)
                    val phone = com.example.unified_hub.scheduler.DailyStatementScheduler.getPhone(this)
                    val hour = com.example.unified_hub.scheduler.DailyStatementScheduler.getHour(this)
                    val minute = com.example.unified_hub.scheduler.DailyStatementScheduler.getMinute(this)
                    result.success(
                        mapOf(
                            "enabled" to isEnabled,
                            "phone" to phone,
                            "hour" to hour,
                            "minute" to minute
                        )
                    )
                }
                "saveDailyStatementConfig" -> {
                    val enabled = call.argument<Boolean>("enabled") ?: false
                    val phone = call.argument<String>("phone") ?: ""
                    val hour = call.argument<Int>("hour") ?: 21
                    val minute = call.argument<Int>("minute") ?: 0

                    com.example.unified_hub.scheduler.DailyStatementScheduler.saveConfig(
                        this, enabled, phone, hour, minute
                    )
                    result.success(true)
                }
                "isAccessibilityServiceEnabled" -> {
                    try {
                        val expectedServiceName = "${packageName}/com.example.unified_hub.service.WhatsAppAutoSendService"
                        val enabledServices = Settings.Secure.getString(
                            contentResolver,
                            Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES
                        ) ?: ""
                        val isEnabled = enabledServices.contains(expectedServiceName, ignoreCase = true) ||
                                enabledServices.contains("WhatsAppAutoSendService", ignoreCase = true) ||
                                com.example.unified_hub.service.WhatsAppAutoSendService.isServiceRunning
                        result.success(isEnabled)
                    } catch (e: Exception) {
                        result.success(com.example.unified_hub.service.WhatsAppAutoSendService.isServiceRunning)
                    }
                }
                "openAccessibilitySettings" -> {
                    val intent = Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS).apply {
                        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    }
                    startActivity(intent)
                    result.success(true)
                }
                "canWriteSecureSettings" -> {
                    val canWrite = com.example.unified_hub.util.A11yToggler.canWriteSecureSettings(this)
                    result.success(canWrite)
                }
                "hasUsageStatsPermission" -> {
                    val hasPerm = com.example.unified_hub.util.PreflightChecker.hasUsageStatsPermission(this)
                    result.success(hasPerm)
                }
                "openUsageStatsSettings" -> {
                    try {
                        val intent = Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS).apply {
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        }
                        startActivity(intent)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("USAGE_SETTINGS_ERROR", e.message, null)
                    }
                }
                "testA11yToggle" -> {
                    val enable = call.argument<Boolean>("enable") ?: true
                    val success = if (enable) {
                        com.example.unified_hub.util.A11yToggler.enable(this)
                    } else {
                        com.example.unified_hub.util.A11yToggler.disable(this)
                    }
                    result.success(success)
                }
                "checkPreflight" -> {
                    val res = com.example.unified_hub.util.PreflightChecker.check(this)
                    result.success(
                        mapOf(
                            "canProceed" to res.canProceed,
                            "isInteractive" to res.isInteractive,
                            "isUnlocked" to res.isUnlocked,
                            "foregroundPackage" to res.foregroundPackage,
                            "isPaymentAppForeground" to res.isPaymentAppForeground,
                            "failureReason" to res.failureReason
                        )
                    )
                }
                "testSendDailyStatement" -> {
                    val phone = call.argument<String>("phone") ?: com.example.unified_hub.scheduler.DailyStatementScheduler.getPhone(this)
                    Thread {
                        val sendResult = com.example.unified_hub.scheduler.DailyStatementScheduler.generateAndSendStatement(this, phone)
                        runOnUiThread {
                            result.success(sendResult)
                        }
                    }.start()
                }
                "canScheduleExactAlarms" -> {
                    val canSchedule = com.example.unified_hub.scheduler.DailyStatementScheduler.canScheduleExactAlarms(this)
                    result.success(canSchedule)
                }
                "openExactAlarmSettings" -> {
                    try {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                            val intent = Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM).apply {
                                data = Uri.parse("package:$packageName")
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(intent)
                        } else {
                            val intent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName"))
                            startActivity(intent)
                        }
                        result.success(true)
                    } catch (e: Exception) {
                        val intent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName"))
                        startActivity(intent)
                        result.success(true)
                    }
                }
                "testTriggerAlarmIn5Seconds" -> {
                    com.example.unified_hub.scheduler.DailyStatementScheduler.scheduleTestAlarm(this, 5)
                    result.success(true)
                }
                "exportPdfStatement" -> {
                    val startDate = (call.argument<Number>("startDate")?.toLong()) ?: 0L
                    val endDate = (call.argument<Number>("endDate")?.toLong()) ?: System.currentTimeMillis()
                    val language = call.argument<String>("language") ?: "en"

                    pendingPdfExportConfig = mapOf(
                        "startDate" to startDate,
                        "endDate" to endDate,
                        "language" to language
                    )
                    pendingResult?.error("SUPERSEDED", "New action initiated", null)
                    pendingResult = result

                    val startFormat = SimpleDateFormat("yyyyMMdd", Locale.getDefault()).format(Date(startDate))
                    val endFormat = SimpleDateFormat("yyyyMMdd", Locale.getDefault()).format(Date(endDate))
                    val defaultName = "Hisaab_Statement_${startFormat}_to_${endFormat}.pdf"

                    val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                        addCategory(Intent.CATEGORY_OPENABLE)
                        type = "application/pdf"
                        putExtra(Intent.EXTRA_TITLE, defaultName)
                    }
                    try {
                        startActivityForResult(intent, REQUEST_CODE_EXPORT_PDF_STATEMENT)
                    } catch (e: Exception) {
                        pendingResult = null
                        pendingPdfExportConfig = null
                        result.error("EXPORT_PDF_ERROR", e.localizedMessage, null)
                    }
                }
                "pickAndExtractPdf" -> {
                    pendingResult?.error("SUPERSEDED", "New action initiated", null)
                    pendingResult = result
                    val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                        addCategory(Intent.CATEGORY_OPENABLE)
                        type = "application/pdf"
                    }
                    try {
                        startActivityForResult(intent, REQUEST_CODE_PICK_PDF)
                    } catch (e: Exception) {
                        pendingResult = null
                        result.error("PICK_PDF_ERROR", e.localizedMessage, null)
                    }
                }
                "extractPdfWithPassword" -> {
                    val uriString = call.argument<String>("uri") ?: ""
                    val password = call.argument<String>("password") ?: ""
                    Thread {
                        try {
                            val uri = Uri.parse(uriString)
                            val stream = contentResolver.openInputStream(uri)
                            if (stream == null) {
                                runOnUiThread {
                                    result.error("FILE_ERROR", "Could not open PDF file", null)
                                }
                                return@Thread
                            }
                            val doc = com.tom_roush.pdfbox.pdmodel.PDDocument.load(stream, password)
                            val stripper = com.tom_roush.pdfbox.text.PDFTextStripper()
                            val text = stripper.getText(doc)
                            val pageCount = doc.numberOfPages
                            doc.close()
                            stream.close()

                            runOnUiThread {
                                result.success(mapOf(
                                    "success" to true,
                                    "text" to text,
                                    "pageCount" to pageCount,
                                    "uri" to uriString
                                ))
                            }
                        } catch (e: com.tom_roush.pdfbox.pdmodel.encryption.InvalidPasswordException) {
                            runOnUiThread {
                                result.success(mapOf(
                                    "success" to false,
                                    "needsPassword" to true,
                                    "error" to "Incorrect PDF password. Please try again."
                                ))
                            }
                        } catch (e: Exception) {
                            runOnUiThread {
                                result.error("EXTRACT_ERROR", e.localizedMessage, null)
                            }
                        }
                    }.start()
                }
                else -> {
                    result.notImplemented()
                }
            }
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        val res = pendingResult ?: return
        pendingResult = null

        if (resultCode != Activity.RESULT_OK || data?.data == null) {
            pendingCsvContent = null
            res.success(mapOf("success" to false, "cancelled" to true))
            return
        }

        val uri = data.data!!

        when (requestCode) {
            REQUEST_CODE_EXPORT_CSV -> {
                val csvData = pendingCsvContent ?: ""
                pendingCsvContent = null
                Thread {
                    try {
                        contentResolver.openOutputStream(uri)?.use { output ->
                            output.write(csvData.toByteArray(Charsets.UTF_8))
                            output.flush()
                        }
                        val fileName = uri.lastPathSegment ?: "export.csv"
                        runOnUiThread {
                            res.success(mapOf("success" to true, "path" to fileName))
                        }
                    } catch (e: Exception) {
                        runOnUiThread {
                            res.error("EXPORT_FAILED", e.message, null)
                        }
                    }
                }.start()
            }
            REQUEST_CODE_BACKUP_DB -> {
                Thread {
                    try {
                        val currentDb = getDatabasePath("hisaab_tracker.db")
                        if (!currentDb.exists()) {
                            runOnUiThread {
                                res.error("DB_NOT_FOUND", "Database file does not exist", null)
                            }
                            return@Thread
                        }
                        contentResolver.openOutputStream(uri)?.use { outputStream ->
                            currentDb.inputStream().use { inputStream ->
                                inputStream.copyTo(outputStream)
                            }
                            outputStream.flush()
                        }
                        val fileName = uri.lastPathSegment ?: "backup.db"
                        runOnUiThread {
                            res.success(mapOf("success" to true, "path" to fileName))
                        }
                    } catch (e: Exception) {
                        runOnUiThread {
                            res.error("BACKUP_FAILED", e.message, null)
                        }
                    }
                }.start()
            }
            REQUEST_CODE_RESTORE_DB -> {
                Thread {
                    try {
                        // Close any active helper connection before copying
                        try {
                            com.example.unified_hub.data.AppDatabaseHelper.getInstance(this).close()
                        } catch (_: Exception) {}

                        val currentDb = getDatabasePath("hisaab_tracker.db")
                        currentDb.parentFile?.mkdirs()

                        contentResolver.openInputStream(uri)?.use { inputStream ->
                            currentDb.outputStream().use { outputStream ->
                                inputStream.copyTo(outputStream)
                            }
                        }

                        // Update widgets with restored database content
                        com.example.unified_hub.widget.HisaabWidgetProvider.updateAllWidgets(this)

                        val fileName = uri.lastPathSegment ?: "backup.db"
                        runOnUiThread {
                            res.success(mapOf("success" to true, "path" to fileName))
                        }
                    } catch (e: Exception) {
                        runOnUiThread {
                            res.error("RESTORE_FAILED", e.message, null)
                        }
                    }
                }.start()
            }
            REQUEST_CODE_PICK_PDF -> {
                Thread {
                    try {
                        val fileName = uri.lastPathSegment ?: "statement.pdf"
                        val stream = contentResolver.openInputStream(uri)
                        if (stream == null) {
                            runOnUiThread {
                                res.error("FILE_ERROR", "Could not read selected PDF file", null)
                            }
                            return@Thread
                        }

                        var needsPassword = false
                        var doc: com.tom_roush.pdfbox.pdmodel.PDDocument? = null
                        try {
                            doc = com.tom_roush.pdfbox.pdmodel.PDDocument.load(stream)
                        } catch (e: com.tom_roush.pdfbox.pdmodel.encryption.InvalidPasswordException) {
                            needsPassword = true
                        } catch (e: Exception) {
                            if (e.message?.contains("password", ignoreCase = true) == true ||
                                e.message?.contains("encrypted", ignoreCase = true) == true) {
                                needsPassword = true
                            } else {
                                throw e
                            }
                        }

                        if (needsPassword) {
                            runOnUiThread {
                                res.success(mapOf(
                                    "success" to false,
                                    "needsPassword" to true,
                                    "uri" to uri.toString(),
                                    "fileName" to fileName
                                ))
                            }
                            return@Thread
                        }

                        val stripper = com.tom_roush.pdfbox.text.PDFTextStripper()
                        val text = stripper.getText(doc)
                        val pageCount = doc?.numberOfPages ?: 1
                        doc?.close()
                        stream.close()

                        runOnUiThread {
                            res.success(mapOf(
                                "success" to true,
                                "text" to text,
                                "pageCount" to pageCount,
                                "uri" to uri.toString(),
                                "fileName" to fileName
                            ))
                        }
                    } catch (e: Exception) {
                        runOnUiThread {
                            res.error("EXTRACT_FAILED", e.localizedMessage, null)
                        }
                    }
                }.start()
            }
            REQUEST_CODE_EXPORT_PDF_STATEMENT -> {
                val config = pendingPdfExportConfig
                pendingPdfExportConfig = null
                if (config == null) {
                    res.error("CONFIG_ERROR", "Export configuration was not found", null)
                    return
                }

                Thread {
                    try {
                        val startDate = (config["startDate"] as? Long) ?: 0L
                        val endDate = (config["endDate"] as? Long) ?: System.currentTimeMillis()
                        val language = (config["language"] as? String) ?: "en"

                        val dbHelper = com.example.unified_hub.data.AppDatabaseHelper.getInstance(this)
                        val records = dbHelper.getRecordsForRange(startDate, endDate)

                        val outputStream = contentResolver.openOutputStream(uri)
                        if (outputStream == null) {
                            runOnUiThread {
                                res.error("STREAM_ERROR", "Could not open destination file for writing", null)
                            }
                            return@Thread
                        }

                        outputStream.use { stream ->
                            com.example.unified_hub.pdf.PdfStatementGenerator.generateCustomRangeStatement(
                                context = this,
                                startDateMillis = startDate,
                                endDateMillis = endDate,
                                records = records,
                                language = language,
                                outputStream = stream
                            )
                            stream.flush()
                        }

                        var displayFileName: String? = null
                        try {
                            contentResolver.query(uri, arrayOf(android.provider.OpenableColumns.DISPLAY_NAME), null, null, null)?.use { cursor ->
                                if (cursor.moveToFirst()) {
                                    val nameIdx = cursor.getColumnIndex(android.provider.OpenableColumns.DISPLAY_NAME)
                                    if (nameIdx != -1) {
                                        displayFileName = cursor.getString(nameIdx)
                                    }
                                }
                            }
                        } catch (_: Exception) {}

                        val fileName = displayFileName ?: uri.lastPathSegment ?: "statement.pdf"
                        runOnUiThread {
                            res.success(mapOf(
                                "success" to true,
                                "path" to fileName,
                                "count" to records.size,
                                "uri" to uri.toString()
                            ))
                        }
                    } catch (e: Exception) {
                        runOnUiThread {
                            res.error("EXPORT_FAILED", e.localizedMessage, null)
                        }
                    }
                }.start()
            }
            else -> {
                res.notImplemented()
            }
        }
    }
}
