package com.example.unified_hub.receiver

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.provider.Telephony
import android.util.Log
import androidx.core.content.ContextCompat
import com.example.unified_hub.data.AppDatabaseHelper
import com.example.unified_hub.parser.RuleRepository
import com.example.unified_hub.parser.SmsParser
import com.example.unified_hub.ui.OverlayService
import com.example.unified_hub.notification.NotificationHelper

import com.example.unified_hub.ui.OverlayDialogActivity

class SmsReceiver : BroadcastReceiver() {

    companion object {
        private const val TAG = "HisaabSmsReceiver"
    }

    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != Telephony.Sms.Intents.SMS_RECEIVED_ACTION) {
            return
        }

        try {
            // Ensure parser rules are initialized from assets
            RuleRepository.initFromContext(context)

            val messages = Telephony.Sms.Intents.getMessagesFromIntent(intent)
            if (messages.isNullOrEmpty()) return

            val senderId = messages[0].displayOriginatingAddress ?: return

            // Combine multipart SMS segments
            val bodyBuilder = StringBuilder()
            var timestamp = messages[0].timestampMillis

            for (msg in messages) {
                bodyBuilder.append(msg.displayMessageBody)
                if (timestamp == 0L) {
                    timestamp = msg.timestampMillis
                }
            }
            if (timestamp == 0L) {
                timestamp = System.currentTimeMillis()
            }

            val fullBody = bodyBuilder.toString()
            Log.d(TAG, "Incoming SMS from $senderId: $fullBody")

            // Filter out non-transactional SMS (OTP, promo, or messages without debit/credit keywords)
            if (!SmsParser.isPotentialTransaction(senderId, fullBody)) {
                Log.d(TAG, "Ignored non-transactional/OTP message from $senderId")
                return
            }

            // Parse transaction details
            val parsed = SmsParser.parse(senderId, fullBody, timestamp)
            Log.d(TAG, "Parsed Transaction: Amount=${parsed.amount}, Type=${parsed.type}, Account=${parsed.accountLast4}, Merchant=${parsed.merchant}, Success=${parsed.isParsedSuccessfully}")

            // Save record immediately in SQLite (status = 'pending' or 'unparsed')
            val dbHelper = AppDatabaseHelper.getInstance(context)
            val recordId = dbHelper.saveSmsTransaction(parsed, senderId)
            Log.d(TAG, "Transaction saved with recordId=$recordId, status=${if (parsed.isParsedSuccessfully) "pending" else "unparsed"}")

            // Step 2: Trigger Native Overlay or Notification Fallback
            if (parsed.isParsedSuccessfully || parsed.amount > 0.0) {
                tryTriggerOverlayOrNotification(context, recordId, parsed)
            }

        } catch (e: Exception) {
            Log.e(TAG, "Error handling incoming SMS", e)
        }
    }

    private fun tryTriggerOverlayOrNotification(
        context: Context,
        recordId: Long,
        parsed: com.example.unified_hub.parser.ParsedTransaction
    ) {
        val accountName = parsed.bankName ?: "Account"

        val canDrawOverlay = if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.M) {
            android.provider.Settings.canDrawOverlays(context)
        } else {
            true
        }

        if (canDrawOverlay) {
            try {
                val activityIntent = Intent(context, OverlayDialogActivity::class.java).apply {
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
                    putExtra("record_id", recordId)
                    putExtra("amount", parsed.amount)
                    putExtra("type", parsed.type)
                    putExtra("merchant", parsed.merchant)
                    putExtra("account_name", accountName)
                }
                context.startActivity(activityIntent)
                Log.d(TAG, "OverlayDialogActivity started directly on top of current screen.")
                return
            } catch (e: Exception) {
                Log.w(TAG, "Direct startActivity failed, falling back to notification: ${e.message}")
            }
        }

        // Fallback: If overlay permission is not granted or start failed, show notification
        NotificationHelper.showTransactionNotification(
            context, recordId, parsed.amount, parsed.type, parsed.merchant, accountName
        )
    }
}
