package com.example.unified_hub.receiver

import android.app.KeyguardManager
import android.app.NotificationManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.PowerManager
import android.util.Log
import com.example.unified_hub.scheduler.DailyStatementScheduler

class DailyStatementReceiver : BroadcastReceiver() {

    companion object {
        private const val TAG = "DailyStatementReceiver"
    }

    override fun onReceive(context: Context, intent: Intent?) {
        val action = intent?.action
        Log.d(TAG, "DailyStatementReceiver received action: $action")

        val isEnabled = DailyStatementScheduler.isEnabled(context)
        val phone = DailyStatementScheduler.getPhone(context)
        val hour = DailyStatementScheduler.getHour(context)
        val minute = DailyStatementScheduler.getMinute(context)

        if (!isEnabled || phone.isBlank()) {
            Log.d(TAG, "Daily statement is disabled or phone is empty. Skipping.")
            return
        }

        if (action == Intent.ACTION_BOOT_COMPLETED || action == "android.intent.action.QUICKBOOT_POWERON") {
            Log.d(TAG, "Device rebooted. Rescheduling daily statement alarm.")
            DailyStatementScheduler.scheduleNextAlarm(context, hour, minute)
            return
        }

        if (action == Intent.ACTION_USER_PRESENT) {
            // User just unlocked the device! Check if there is an armed statement pending
            if (DailyStatementScheduler.hasPendingDispatch(context)) {
                Log.d(TAG, "Device unlocked and pending daily statement detected! Dispatched now...")
                DailyStatementScheduler.setPendingDispatch(context, false)

                val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
                manager?.cancel(DailyStatementScheduler.STATEMENT_NOTIFICATION_ID)

                Thread {
                    DailyStatementScheduler.generateAndSendStatement(context, phone, isBackground = true)
                }.start()
            }
            return
        }

        // Action is ACTION_SEND_DAILY_STATEMENT (Alarm triggered at scheduled time or test alarm)
        val powerManager = context.getSystemService(Context.POWER_SERVICE) as? PowerManager

        // 1. Partial wake lock to keep CPU active during processing
        val wakeLock = powerManager?.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "Hisaab:DailyStatementWakeLock")
        wakeLock?.acquire(60 * 1000L) // 60 seconds max

        // 2. Physically wake up the screen display!
        @Suppress("DEPRECATION")
        val screenWakeLock = powerManager?.newWakeLock(
            PowerManager.SCREEN_BRIGHT_WAKE_LOCK or
            PowerManager.ACQUIRE_CAUSES_WAKEUP or
            PowerManager.ON_AFTER_RELEASE,
            "Hisaab:DailyStatementScreenWake"
        )
        try {
            screenWakeLock?.acquire(20 * 1000L)
        } catch (e: Exception) {
            Log.w(TAG, "Failed to acquire screen wake lock", e)
        }

        try {
            // Re-schedule alarm for tomorrow
            DailyStatementScheduler.scheduleNextAlarm(context, hour, minute)

            val keyguardManager = context.getSystemService(Context.KEYGUARD_SERVICE) as? KeyguardManager
            val isLocked = keyguardManager?.isKeyguardLocked == true

            if (isLocked) {
                Log.d(TAG, "Screen is on but device is locked. Arming for auto-send on user unlock...")
                DailyStatementScheduler.setPendingDispatch(context, true)
                DailyStatementScheduler.notifyUnlockNeeded(context, phone)
            } else {
                Log.d(TAG, "Device is awake and unlocked. Dispatching daily statement directly to $phone...")
                Thread {
                    DailyStatementScheduler.generateAndSendStatement(context, phone, isBackground = true)
                }.start()
            }
        } finally {
            try {
                if (wakeLock?.isHeld == true) {
                    wakeLock.release()
                }
            } catch (e: Exception) {
                Log.w(TAG, "WakeLock release exception: ${e.message}")
            }
        }
    }
}

