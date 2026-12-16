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
import com.example.unified_hub.parser.SmsSemanticLearner
import com.example.unified_hub.ui.OverlayService
import com.example.unified_hub.notification.NotificationHelper

import com.example.unified_hub.ui.OverlayDialogActivity

class SmsReceiver : BroadcastReceiver() {

    companion object {
        private const val TAG = "HisaabSmsReceiver"
        private val recentSmsTimestamps = java.util.concurrent.ConcurrentHashMap<String, Long>()
        private const val BROADCAST_DEDUP_WINDOW_MS = 30_000L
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

            val fullBody = bodyBuilder.toString().trim()
            Log.d(TAG, "Incoming SMS from $senderId: $fullBody")

            // 0. In-memory broadcast deduplication (prevents dual-SIM / carrier double popups within 30s)
            val dedupKey = "${senderId.uppercase()}::${fullBody.hashCode()}"
            val nowMs = System.currentTimeMillis()
            val prevMs = recentSmsTimestamps.put(dedupKey, nowMs)
            if (prevMs != null && (nowMs - prevMs) < BROADCAST_DEDUP_WINDOW_MS) {
                Log.d(TAG, "Duplicate broadcast suppressed within 30s for $senderId")
                return
            }

            // 1. Stage 1: Read full SMS text -> Semantic intent + Self-Learned filter
            val semantic = SmsSemanticLearner.analyze(context, senderId, fullBody)
            if (!semantic.isRealTransaction) {
                Log.d(TAG, "Semantic filter ignored SMS from $senderId: ${semantic.rejectReason}")
                return
            }

            // 2. Filter out non-transactional SMS (OTP, promo, or messages without debit/credit keywords)
            if (!SmsParser.isPotentialTransaction(senderId, fullBody)) {
                Log.d(TAG, "Ignored non-transactional/OTP message from $senderId")
                return
            }

            // 3. Parse transaction details & extract meaning summary
            val parsed = SmsParser.parse(senderId, fullBody, timestamp)
            if (!parsed.isParsedSuccessfully || parsed.amount <= 0.0) {
                Log.d(TAG, "Ignored unparsed or zero-amount SMS from $senderId")
                return
            }
            val summary = SmsSemanticLearner.buildSummary(parsed)
            Log.d(TAG, "Parsed Summary: $summary (confidence=${semantic.confidenceScore})")

            // 4. DB Deduplication BEFORE saving or showing popup
            val dbHelper = AppDatabaseHelper.getInstance(context)
            if (dbHelper.recordExists(fullBody, parsed.amount, timestamp, parsed.type, parsed.refNumber)) {
                Log.d(TAG, "Duplicate transaction already exists in DB; skipping save & popup.")
                return
            }

            // 5. Save record immediately in SQLite (status = 'pending')
            val recordId = dbHelper.saveSmsTransaction(parsed, senderId)
            Log.d(TAG, "Transaction saved with recordId=$recordId, summary=$summary")

            // 6. Trigger Native Overlay or Notification Fallback
            tryTriggerOverlayOrNotification(context, recordId, parsed, senderId, fullBody)

        } catch (e: Exception) {
            Log.e(TAG, "Error handling incoming SMS", e)
        }
    }

    private fun tryTriggerOverlayOrNotification(
        context: Context,
        recordId: Long,
        parsed: com.example.unified_hub.parser.ParsedTransaction,
        senderId: String,
        rawSms: String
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
                    putExtra("sender_id", senderId)
                    putExtra("raw_sms", rawSms)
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
