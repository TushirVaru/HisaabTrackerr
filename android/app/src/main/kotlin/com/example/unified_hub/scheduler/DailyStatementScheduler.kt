package com.example.unified_hub.scheduler

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.util.Log
import androidx.core.app.NotificationCompat
import androidx.core.content.FileProvider
import com.example.unified_hub.MainActivity
import com.example.unified_hub.data.AppDatabaseHelper
import com.example.unified_hub.pdf.PdfStatementGenerator
import com.example.unified_hub.receiver.DailyStatementReceiver
import com.example.unified_hub.receiver.FailsafeReceiver
import com.example.unified_hub.service.WhatsAppAutoSendService
import com.example.unified_hub.util.A11yToggler
import com.example.unified_hub.util.PreflightChecker
import java.io.File
import java.util.Calendar
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit

object DailyStatementScheduler {

    private const val TAG = "DailyStatementSched"
    private const val PREFS_NAME = "daily_statement_prefs"
    const val KEY_ENABLED = "daily_statement_enabled"
    const val KEY_PHONE = "daily_statement_phone"
    const val KEY_HOUR = "daily_statement_hour"
    const val KEY_MINUTE = "daily_statement_minute"
    const val KEY_DISPATCH_STATE = "dispatch_state"
    const val KEY_LAST_ATTEMPT = "last_attempt_timestamp"
    const val KEY_RETRY_COUNT = "statement_retry_count"
    const val KEY_PENDING_DISPATCH = "daily_statement_pending_dispatch"
    const val KEY_PENDING_TIMESTAMP = "daily_statement_pending_timestamp"
    private const val MAX_RETRIES = 2
    private const val ALARM_REQUEST_CODE = 8001
    private const val RETRY_REQUEST_CODE = 8050
    const val STATEMENT_CHANNEL_ID = "hisaab_statement_channel"
    const val STATEMENT_NOTIFICATION_ID = 3001

    private fun getPrefs(context: Context): SharedPreferences {
        return context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
    }

    fun isEnabled(context: Context): Boolean = getPrefs(context).getBoolean(KEY_ENABLED, false)
    fun getPhone(context: Context): String = getPrefs(context).getString(KEY_PHONE, "") ?: ""
    fun getHour(context: Context): Int = getPrefs(context).getInt(KEY_HOUR, 21) // Default 9 PM
    fun getMinute(context: Context): Int = getPrefs(context).getInt(KEY_MINUTE, 0)
    fun getDispatchState(context: Context): String = getPrefs(context).getString(KEY_DISPATCH_STATE, "idle") ?: "idle"

    fun setPendingDispatch(context: Context, pending: Boolean, timestamp: Long = System.currentTimeMillis()) {
        getPrefs(context).edit().apply {
            putBoolean(KEY_PENDING_DISPATCH, pending)
            putLong(KEY_PENDING_TIMESTAMP, if (pending) timestamp else 0L)
            apply()
        }
        Log.d(TAG, "Pending dispatch set: $pending (timestamp: $timestamp)")
    }

    fun hasPendingDispatch(context: Context): Boolean {
        val prefs = getPrefs(context)
        if (!prefs.getBoolean(KEY_PENDING_DISPATCH, false)) return false
        val timestamp = prefs.getLong(KEY_PENDING_TIMESTAMP, 0L)
        val now = System.currentTimeMillis()
        // Valid for up to 6 hours after the scheduled time
        if (now - timestamp > 6 * 3600 * 1000L) {
            setPendingDispatch(context, false)
            return false
        }
        return true
    }

    fun canScheduleExactAlarms(context: Context): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            return alarmManager.canScheduleExactAlarms()
        }
        return true
    }

    fun saveConfig(context: Context, enabled: Boolean, phone: String, hour: Int, minute: Int) {
        getPrefs(context).edit().apply {
            putBoolean(KEY_ENABLED, enabled)
            putString(KEY_PHONE, phone.trim())
            putInt(KEY_HOUR, hour)
            putInt(KEY_MINUTE, minute)
            apply()
        }

        if (enabled && phone.isNotBlank()) {
            scheduleNextAlarm(context, hour, minute)
        } else {
            cancelAlarm(context)
        }
    }

    fun scheduleNextAlarm(context: Context, hour: Int, minute: Int) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager

        val intent = Intent(context, DailyStatementReceiver::class.java).apply {
            action = "com.example.unified_hub.ACTION_SEND_DAILY_STATEMENT"
        }

        val pendingIntent = PendingIntent.getBroadcast(
            context,
            ALARM_REQUEST_CODE,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val calendar = Calendar.getInstance().apply {
            set(Calendar.HOUR_OF_DAY, hour)
            set(Calendar.MINUTE, minute)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)

            // If time has already passed today, schedule for tomorrow
            if (timeInMillis <= System.currentTimeMillis()) {
                add(Calendar.DAY_OF_YEAR, 1)
            }
        }

        val triggerTime = calendar.timeInMillis
        Log.d(TAG, "Scheduling daily statement alarm for: ${calendar.time} (epoch: $triggerTime)")

        try {
            // Priority 1: AlarmClockInfo (bypasses Doze, App Standby, and Samsung power management)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
                val showIntent = PendingIntent.getActivity(
                    context,
                    ALARM_REQUEST_CODE + 1,
                    Intent(context, MainActivity::class.java),
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
                val alarmClockInfo = AlarmManager.AlarmClockInfo(triggerTime, showIntent)
                alarmManager.setAlarmClock(alarmClockInfo, pendingIntent)
                Log.d(TAG, "Successfully scheduled AlarmClock alarm.")
                return
            }
        } catch (e: Exception) {
            Log.w(TAG, "setAlarmClock failed, trying exact while idle fallback", e)
        }

        try {
            // Priority 2: setExactAndAllowWhileIdle
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                alarmManager.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerTime, pendingIntent)
                Log.d(TAG, "Scheduled setExactAndAllowWhileIdle.")
            } else {
                alarmManager.setExact(AlarmManager.RTC_WAKEUP, triggerTime, pendingIntent)
            }
        } catch (e: Exception) {
            Log.e(TAG, "Exact alarm failed, trying standard setAndAllowWhileIdle", e)
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    alarmManager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerTime, pendingIntent)
                }
            } catch (ex: Exception) {
                Log.e(TAG, "Fatal fallback alarm failure", ex)
            }
        }
    }

    /**
     * Schedules a quick test alarm (e.g. 5 seconds from now) so the user can verify
     * the background execution, notification, and WhatsApp dispatch hands-on.
     */
    fun scheduleTestAlarm(context: Context, delaySeconds: Int = 5) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val intent = Intent(context, DailyStatementReceiver::class.java).apply {
            action = "com.example.unified_hub.ACTION_SEND_DAILY_STATEMENT"
        }
        val pendingIntent = PendingIntent.getBroadcast(
            context,
            ALARM_REQUEST_CODE + 99,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val triggerTime = System.currentTimeMillis() + (delaySeconds * 1000L)
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
                val showIntent = PendingIntent.getActivity(
                    context,
                    ALARM_REQUEST_CODE + 100,
                    Intent(context, MainActivity::class.java),
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
                alarmManager.setAlarmClock(AlarmManager.AlarmClockInfo(triggerTime, showIntent), pendingIntent)
            } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                alarmManager.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerTime, pendingIntent)
            } else {
                alarmManager.set(AlarmManager.RTC_WAKEUP, triggerTime, pendingIntent)
            }
            Log.d(TAG, "Scheduled quick test alarm in $delaySeconds seconds.")
        } catch (e: Exception) {
            Log.e(TAG, "Error scheduling test alarm", e)
        }
    }

    fun cancelAlarm(context: Context) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val intent = Intent(context, DailyStatementReceiver::class.java).apply {
            action = "com.example.unified_hub.ACTION_SEND_DAILY_STATEMENT"
        }
        val pendingIntent = PendingIntent.getBroadcast(
            context,
            ALARM_REQUEST_CODE,
            intent,
            PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE
        )
        if (pendingIntent != null) {
            alarmManager.cancel(pendingIntent)
            Log.d(TAG, "Daily statement alarm cancelled.")
        }
    }

    private fun createStatementNotificationChannel(context: Context) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val soundUri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
            val channel = NotificationChannel(
                STATEMENT_CHANNEL_ID,
                "Daily Statement Reports",
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = "Daily summary PDF statement ready to share"
                enableVibration(true)
                vibrationPattern = longArrayOf(0, 350, 150, 350)
                setShowBadge(true)
                setBypassDnd(true)
                lockscreenVisibility = Notification.VISIBILITY_PUBLIC
                setSound(soundUri, null)
            }
            val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            manager.createNotificationChannel(channel)
        }
    }

    fun scheduleRetry(context: Context, delaySeconds: Int = 300) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val intent = Intent(context, DailyStatementReceiver::class.java).apply {
            action = "com.example.unified_hub.ACTION_SEND_DAILY_STATEMENT"
        }
        val pendingIntent = PendingIntent.getBroadcast(
            context,
            RETRY_REQUEST_CODE,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val triggerTime = System.currentTimeMillis() + (delaySeconds * 1000L)
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                alarmManager.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerTime, pendingIntent)
            } else {
                alarmManager.setExact(AlarmManager.RTC_WAKEUP, triggerTime, pendingIntent)
            }
            Log.d(TAG, "Scheduled statement retry in $delaySeconds seconds.")
        } catch (e: Exception) {
            Log.e(TAG, "Error scheduling statement retry", e)
        }
    }

    fun notifyUnlockNeeded(context: Context, phone: String) {
        createStatementNotificationChannel(context)
        val intent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val pendingIntent = PendingIntent.getActivity(
            context,
            ALARM_REQUEST_CODE + 55,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val soundUri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
        val notification = NotificationCompat.Builder(context, STATEMENT_CHANNEL_ID)
            .setSmallIcon(android.R.drawable.ic_dialog_info)
            .setContentTitle("Daily Statement Ready 📊")
            .setContentText("Unlock device to auto-send today's PDF to WhatsApp.")
            .setPriority(NotificationCompat.PRIORITY_MAX)
            .setCategory(NotificationCompat.CATEGORY_ALARM)
            .setDefaults(NotificationCompat.DEFAULT_ALL)
            .setSound(soundUri)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setFullScreenIntent(pendingIntent, true) // Heads-up pop on lockscreen
            .setAutoCancel(true)
            .setContentIntent(pendingIntent)
            .build()

        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        manager.notify(STATEMENT_NOTIFICATION_ID, notification)
    }

    private fun notifyDispatchFailed(context: Context, reason: String) {
        createStatementNotificationChannel(context)
        val intent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val pendingIntent = PendingIntent.getActivity(
            context,
            ALARM_REQUEST_CODE + 88,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val notification = NotificationCompat.Builder(context, STATEMENT_CHANNEL_ID)
            .setSmallIcon(android.R.drawable.ic_dialog_alert)
            .setContentTitle("Daily Statement Missed ⚠️")
            .setContentText("Could not auto-send PDF ($reason). Tap to send manually.")
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setAutoCancel(true)
            .setContentIntent(pendingIntent)
            .build()
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        manager.notify(STATEMENT_NOTIFICATION_ID + 10, notification)
    }

    /**
     * Generates today's PDF statement and dispatches it directly to WhatsApp
     * with preflight checks, failsafe timer, ephemeral A11y lifecycle, and retry policy.
     */
    fun generateAndSendStatement(
        context: Context,
        targetPhone: String,
        isBackground: Boolean = false
    ): Map<String, Any?> {
        val cleanPhone = targetPhone.replace(Regex("[^0-9]"), "")
        if (cleanPhone.isBlank()) {
            Log.w(TAG, "Cannot send statement: Target phone is empty.")
            return mapOf("success" to false, "error" to "Please enter a valid recipient phone number.")
        }

        var finalPhone = cleanPhone
        // Handle Indian phone numbers
        if (finalPhone.startsWith("0") && finalPhone.length == 11) {
            finalPhone = "91" + finalPhone.substring(1)
        } else if (finalPhone.length == 10) {
            finalPhone = "91$finalPhone"
        }

        val prefs = getPrefs(context)
        val now = System.currentTimeMillis()

        // 1. Single-Flight Lock & Stale Lock Cleanup
        val currentState = prefs.getString(KEY_DISPATCH_STATE, "idle") ?: "idle"
        val lastAttempt = prefs.getLong(KEY_LAST_ATTEMPT, 0L)
        if (currentState == "running" && (now - lastAttempt) < 90_000L) {
            Log.w(TAG, "Dispatch already in progress (started ${(now - lastAttempt) / 1000}s ago). Aborting duplicate launch.")
            return mapOf("success" to false, "error" to "Dispatch already in progress.")
        } else if (currentState == "running") {
            Log.w(TAG, "Detected stale dispatch (>90s). Resetting lock and disabling service...")
            A11yToggler.disable(context)
            FailsafeReceiver.cancelFailsafe(context)
        }

        // 2. Preflight Check (screen interactive, not locked, no payment app in foreground)
        if (isBackground) {
            val preflight = PreflightChecker.check(context)
            if (!preflight.canProceed) {
                val reason = preflight.failureReason ?: "Screen was locked or busy"
                Log.w(TAG, "Preflight check failed: $reason")

                // If screen is off or device is locked with keyguard, arm for auto-send on user unlock!
                if (!preflight.isUnlocked || !preflight.isInteractive) {
                    setPendingDispatch(context, true)
                    notifyUnlockNeeded(context, cleanPhone)
                    return mapOf("success" to false, "error" to "Device is locked. Armed for auto-send upon unlock.")
                }

                val retryCount = prefs.getInt(KEY_RETRY_COUNT, 0)
                if (retryCount < MAX_RETRIES) {
                    prefs.edit().putInt(KEY_RETRY_COUNT, retryCount + 1).apply()
                    scheduleRetry(context, 5 * 60) // 5 minutes
                    Log.d(TAG, "Preflight failed. Scheduled retry #${retryCount + 1} in 5 minutes.")
                    return mapOf("success" to false, "error" to "Preflight failed: $reason. Retrying in 5 min.")
                } else {
                    // Max retries exceeded
                    prefs.edit().putInt(KEY_RETRY_COUNT, 0).apply()
                    notifyDispatchFailed(context, reason)
                    return mapOf("success" to false, "error" to "Preflight failed: $reason. Max retries exceeded.")
                }
            }
        }

        // 3. Mark dispatch running
        prefs.edit().apply {
            putString(KEY_DISPATCH_STATE, "running")
            putLong(KEY_LAST_ATTEMPT, now)
            apply()
        }

        // 4. Schedule Failsafe Alarm at T+60s (unconditionally disables service if crash/kill occurs)
        FailsafeReceiver.scheduleFailsafe(context, 60)

        // 5. Ephemeral A11y Toggler Enable & Connected Handshake
        val canWriteSecure = A11yToggler.canWriteSecureSettings(context)
        if (canWriteSecure) {
            val latch = CountDownLatch(1)
            WhatsAppAutoSendService.connectedLatch = latch
            val enabled = A11yToggler.enable(context)
            if (enabled) {
                try {
                    val connected = latch.await(5, TimeUnit.SECONDS)
                    if (!connected && !WhatsAppAutoSendService.isServiceRunning) {
                        Log.e(TAG, "WhatsAppAutoSendService did not connect within 5s timeout. Aborting.")
                        A11yToggler.disable(context)
                        FailsafeReceiver.cancelFailsafe(context)
                        prefs.edit().putString(KEY_DISPATCH_STATE, "idle").apply()
                        if (isBackground) {
                            val retryCount = prefs.getInt(KEY_RETRY_COUNT, 0)
                            if (retryCount < MAX_RETRIES) {
                                prefs.edit().putInt(KEY_RETRY_COUNT, retryCount + 1).apply()
                                scheduleRetry(context, 5 * 60)
                            }
                        }
                        return mapOf("success" to false, "error" to "Accessibility service connection timed out.")
                    }
                } catch (e: InterruptedException) {
                    Log.e(TAG, "Interrupted while waiting for service connection", e)
                }
            }
        }

        // 6. Query today's transactions and generate PDF
        val calendar = Calendar.getInstance().apply {
            set(Calendar.HOUR_OF_DAY, 0)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }
        val startOfDay = calendar.timeInMillis
        val endOfDay = System.currentTimeMillis()

        val dbHelper = AppDatabaseHelper.getInstance(context)
        val records = dbHelper.getRecordsForRange(startOfDay, endOfDay)
        Log.d(TAG, "Found ${records.size} transactions for daily statement.")

        val pdfFile: File
        try {
            pdfFile = PdfStatementGenerator.generateDailyStatement(context, System.currentTimeMillis(), records)
            Log.d(TAG, "PDF generated at: ${pdfFile.absolutePath}")
        } catch (e: Exception) {
            Log.e(TAG, "Failed to generate PDF", e)
            A11yToggler.disable(context)
            FailsafeReceiver.cancelFailsafe(context)
            prefs.edit().putString(KEY_DISPATCH_STATE, "idle").apply()
            return mapOf("success" to false, "error" to "PDF generation failed: ${e.localizedMessage}")
        }

        // 7. Arm Service and Dispatch
        WhatsAppAutoSendService.armAutoSend(finalPhone, 35_000L)
        val result = dispatchToWhatsApp(context, pdfFile, finalPhone, isBackground)

        // Reset retry count on successful intent launch
        if (result["success"] == true) {
            prefs.edit().putInt(KEY_RETRY_COUNT, 0).apply()
        }

        return result
    }

    private fun dispatchToWhatsApp(
        context: Context,
        pdfFile: File,
        cleanPhone: String,
        isBackground: Boolean = false
    ): Map<String, Any?> {
        try {
            val uri: Uri = FileProvider.getUriForFile(
                context,
                "${context.packageName}.fileprovider",
                pdfFile
            )

            val pm = context.packageManager
            val installedPackages = mutableListOf<String>()

            // 1. Check known WhatsApp variants
            val candidatePackages = listOf("com.whatsapp", "com.whatsapp.w4b")
            for (pkg in candidatePackages) {
                try {
                    if (pm.getLaunchIntentForPackage(pkg) != null || pm.getPackageInfo(pkg, 0) != null) {
                        installedPackages.add(pkg)
                    }
                } catch (_: Exception) {}
            }

            // 2. Query any app on device handling application/pdf send that has whatsapp in package name
            val probeIntent = Intent(Intent.ACTION_SEND).apply { type = "application/pdf" }
            val resolved = pm.queryIntentActivities(probeIntent, 0)
            for (info in resolved) {
                val pkg = info.activityInfo.packageName
                if (pkg.contains("whatsapp", ignoreCase = true) && !installedPackages.contains(pkg)) {
                    installedPackages.add(pkg)
                }
            }

            // Grant read URI permission to all discovered WhatsApp packages
            for (pkg in installedPackages) {
                try {
                    context.grantUriPermission(pkg, uri, Intent.FLAG_GRANT_READ_URI_PERMISSION)
                } catch (_: Exception) {}
            }

            val primaryPackage = installedPackages.firstOrNull()

            // Arm the Accessibility Service for 100% hands-free contact search, selection, and PDF sending
            com.example.unified_hub.service.WhatsAppAutoSendService.armAutoSend(cleanPhone, 35_000L)

            val sendIntent = Intent(Intent.ACTION_SEND).apply {
                type = "application/pdf"
                clipData = android.content.ClipData.newRawUri("daily_statement.pdf", uri)
                putExtra(Intent.EXTRA_STREAM, uri)
                putExtra("jid", "$cleanPhone@s.whatsapp.net")
                putExtra(Intent.EXTRA_TEXT, "Hisaab Tracker Daily Statement")
                if (primaryPackage != null) {
                    setPackage(primaryPackage)
                }
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP)
            }

            if (isBackground) {
                // Post high-priority notification with 1-tap WhatsApp launch & Full Screen Intent
                createStatementNotificationChannel(context)

                val pendingIntent = PendingIntent.getActivity(
                    context,
                    8002,
                    sendIntent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )

                val soundUri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
                val notification = NotificationCompat.Builder(context, STATEMENT_CHANNEL_ID)
                    .setSmallIcon(android.R.drawable.ic_menu_send)
                    .setContentTitle("Daily Statement Ready 📊")
                    .setContentText("Tap to send today's transaction PDF to WhatsApp")
                    .setPriority(NotificationCompat.PRIORITY_MAX)
                    .setCategory(NotificationCompat.CATEGORY_ALARM)
                    .setDefaults(NotificationCompat.DEFAULT_ALL)
                    .setSound(soundUri)
                    .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
                    .setFullScreenIntent(pendingIntent, true) // Heads-up pop on screen
                    .setAutoCancel(true)
                    .setContentIntent(pendingIntent)
                    .addAction(android.R.drawable.ic_menu_send, "Send to WhatsApp Now", pendingIntent)
                    .build()

                val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                manager.notify(STATEMENT_NOTIFICATION_ID, notification)

                // If device screen is on, also attempt direct launch
                val powerManager = context.getSystemService(Context.POWER_SERVICE) as? PowerManager
                if (powerManager?.isInteractive == true) {
                    try {
                        context.startActivity(sendIntent)
                    } catch (e: Exception) {
                        Log.w(TAG, "Direct launch from background failed: ${e.message}")
                    }
                }
            } else {
                // Direct foreground launch (test send)
                try {
                    context.startActivity(sendIntent)
                } catch (e: Exception) {
                    Log.w(TAG, "Direct launch failed, opening system chooser with WhatsApp", e)
                    val fallbackIntent = Intent(Intent.ACTION_SEND).apply {
                        type = "application/pdf"
                        clipData = android.content.ClipData.newRawUri("daily_statement.pdf", uri)
                        putExtra(Intent.EXTRA_STREAM, uri)
                        putExtra("jid", "$cleanPhone@s.whatsapp.net")
                        putExtra(Intent.EXTRA_TEXT, "Hisaab Tracker Daily Statement")
                        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    }
                    val chooser = Intent.createChooser(fallbackIntent, "Send Statement via WhatsApp").apply {
                        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    }
                    context.startActivity(chooser)
                }
            }

            Log.d(TAG, "Dispatched PDF to $cleanPhone on ${primaryPackage ?: "system chooser"}.")
            return mapOf("success" to true, "package" to (primaryPackage ?: "chooser"))
        } catch (e: Exception) {
            Log.e(TAG, "Error dispatching PDF to WhatsApp", e)
            return mapOf("success" to false, "error" to "Dispatch error: ${e.localizedMessage}")
        }
    }
}
