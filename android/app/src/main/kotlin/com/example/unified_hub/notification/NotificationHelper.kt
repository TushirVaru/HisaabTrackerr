package com.example.unified_hub.notification

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import androidx.core.app.NotificationCompat
import com.example.unified_hub.ui.OverlayDialogActivity

object NotificationHelper {
    private const val CHANNEL_ID = "hisaab_transaction_channel"
    private const val CHANNEL_NAME = "Transaction Alerts"
    private const val NOTIFICATION_ID_BASE = 2000

    fun createNotificationChannel(context: Context) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                CHANNEL_NAME,
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = "Heads-up notification to categorize SMS transactions"
                enableVibration(true)
                setShowBadge(true)
            }
            val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            manager.createNotificationChannel(channel)
        }
    }

    fun showTransactionNotification(
        context: Context,
        recordId: Long,
        amount: Double,
        type: String,
        merchant: String?,
        accountName: String?
    ) {
        createNotificationChannel(context)

        val intent = Intent(context, OverlayDialogActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra("record_id", recordId)
            putExtra("amount", amount)
            putExtra("type", type)
            putExtra("merchant", merchant)
            putExtra("account_name", accountName)
        }

        val pendingIntent = PendingIntent.getActivity(
            context,
            recordId.toInt(),
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val isDebit = type.equals("debit", ignoreCase = true)
        val title = if (isDebit) "Expense: ₹${"%.2f".format(amount)}" else "Income: ₹${"%.2f".format(amount)}"
        val content = if (!merchant.isNullOrBlank()) {
            "At $merchant • Tap to select category"
        } else {
            "Tap to select category and add notes"
        }

        val notification = NotificationCompat.Builder(context, CHANNEL_ID)
            .setSmallIcon(android.R.drawable.ic_dialog_info)
            .setContentTitle(title)
            .setContentText(content)
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setDefaults(NotificationCompat.DEFAULT_ALL)
            .setAutoCancel(true)
            .setContentIntent(pendingIntent)
            .build()

        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        manager.notify((NOTIFICATION_ID_BASE + recordId).toInt(), notification)
    }

    fun cancelNotification(context: Context, recordId: Long) {
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        manager.cancel((NOTIFICATION_ID_BASE + recordId).toInt())
    }
}
