package com.example.unified_hub.receiver

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import android.util.Log
import com.example.unified_hub.service.WhatsAppAutoSendService
import com.example.unified_hub.util.A11yToggler

class FailsafeReceiver : BroadcastReceiver() {

    companion object {
        private const val TAG = "FailsafeReceiver"
        const val ACTION_FAILSAFE = "com.example.unified_hub.ACTION_FAILSAFE_A11Y_DISABLE"
        private const val REQUEST_CODE_FAILSAFE = 8099

        fun scheduleFailsafe(context: Context, delaySeconds: Int = 60) {
            val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
            val intent = Intent(context, FailsafeReceiver::class.java).apply {
                action = ACTION_FAILSAFE
            }
            val pendingIntent = PendingIntent.getBroadcast(
                context,
                REQUEST_CODE_FAILSAFE,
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
                Log.d(TAG, "Failsafe alarm scheduled for T+$delaySeconds seconds.")
            } catch (e: Exception) {
                Log.e(TAG, "Error scheduling failsafe alarm", e)
            }
        }

        fun cancelFailsafe(context: Context) {
            val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
            val intent = Intent(context, FailsafeReceiver::class.java).apply {
                action = ACTION_FAILSAFE
            }
            val pendingIntent = PendingIntent.getBroadcast(
                context,
                REQUEST_CODE_FAILSAFE,
                intent,
                PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE
            )
            if (pendingIntent != null) {
                alarmManager.cancel(pendingIntent)
                Log.d(TAG, "Failsafe alarm cancelled.")
            }
        }
    }

    override fun onReceive(context: Context, intent: Intent?) {
        Log.w(TAG, "Failsafe alarm fired! Unconditionally disabling accessibility service...")

        // 1. Disarm memory state
        WhatsAppAutoSendService.disarmAutoSend()

        // 2. Unconditionally disable the accessibility service via Secure Settings
        A11yToggler.disable(context)

        // 3. Reset persistent dispatch state
        val prefs = context.getSharedPreferences("daily_statement_prefs", Context.MODE_PRIVATE)
        prefs.edit().putString("dispatch_state", "idle").apply()
    }
}
