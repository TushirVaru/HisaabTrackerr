package com.example.unified_hub.ui

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.provider.Settings
import android.util.Log
import android.view.*
import android.view.inputmethod.InputMethodManager
import android.widget.*
import androidx.core.app.NotificationCompat
import com.example.unified_hub.R
import com.example.unified_hub.data.AppDatabaseHelper
import com.example.unified_hub.data.NativeCategory
import com.example.unified_hub.notification.NotificationHelper

class OverlayService : Service() {

    companion object {
        private const val TAG = "HisaabOverlayService"
        const val EXTRA_RECORD_ID = "record_id"
        const val EXTRA_AMOUNT = "amount"
        const val EXTRA_TYPE = "type"
        const val EXTRA_MERCHANT = "merchant"
        const val EXTRA_ACCOUNT_NAME = "account_name"
        private const val NOTIFICATION_ID = 9001
        private const val CHANNEL_ID = "hisaab_overlay_channel"
    }

    private var windowManager: WindowManager? = null
    private var overlayView: View? = null
    private var isExpanded = false
    private var selectedCategoryId: Long? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        startSilentForeground()
    }

    private fun startSilentForeground() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Transaction Overlay",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Shows floating payment description popup"
                setShowBadge(false)
                enableVibration(false)
                setSound(null, null)
            }
            val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            manager.createNotificationChannel(channel)
        }

        val notification = NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(android.R.drawable.ic_dialog_info)
            .setContentTitle("Hisaab Tracker")
            .setContentText("Transaction recorded")
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setSilent(true)
            .build()

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            startForeground(NOTIFICATION_ID, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE)
        } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(NOTIFICATION_ID, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC)
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent == null) {
            stopSelf()
            return START_NOT_STICKY
        }

        val recordId = intent.getLongExtra(EXTRA_RECORD_ID, -1L)
        val amount = intent.getDoubleExtra(EXTRA_AMOUNT, 0.0)
        val type = intent.getStringExtra(EXTRA_TYPE) ?: "debit"
        val merchant = intent.getStringExtra(EXTRA_MERCHANT)
        val accountName = intent.getStringExtra(EXTRA_ACCOUNT_NAME) ?: "Account"

        if (recordId == -1L) {
            stopSelf()
            return START_NOT_STICKY
        }

        // Check if Overlay Permission is granted
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && !Settings.canDrawOverlays(this)) {
            Log.w(TAG, "Overlay permission not granted. Showing heads-up notification.")
            NotificationHelper.showTransactionNotification(this, recordId, amount, type, merchant, accountName)
            stopSelf()
            return START_NOT_STICKY
        }

        try {
            showOverlayWindow(recordId, amount, type, merchant, accountName)
        } catch (e: Exception) {
            Log.e(TAG, "Failed to display overlay window. Falling back to notification.", e)
            NotificationHelper.showTransactionNotification(this, recordId, amount, type, merchant, accountName)
            stopSelf()
        }

        return START_NOT_STICKY
    }

    private fun showOverlayWindow(
        recordId: Long,
        amount: Double,
        type: String,
        merchant: String?,
        accountName: String
    ) {
        removeOverlayIfExists()

        windowManager = getSystemService(Context.WINDOW_SERVICE) as WindowManager
        val themedContext = android.view.ContextThemeWrapper(this, android.R.style.Theme_DeviceDefault)
        val inflater = LayoutInflater.from(themedContext)
        overlayView = inflater.inflate(R.layout.layout_overlay_transaction, null)

        val layoutFlag = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
        } else {
            @Suppress("DEPRECATION")
            WindowManager.LayoutParams.TYPE_PHONE
        }

        val params = WindowManager.LayoutParams(
            WindowManager.LayoutParams.MATCH_PARENT,
            WindowManager.LayoutParams.MATCH_PARENT,
            layoutFlag,
            WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL or WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN,
            PixelFormat.TRANSLUCENT
        ).apply {
            gravity = Gravity.CENTER
            softInputMode = WindowManager.LayoutParams.SOFT_INPUT_STATE_VISIBLE or WindowManager.LayoutParams.SOFT_INPUT_ADJUST_RESIZE
        }

        val isDebit = type.equals("debit", ignoreCase = true)
        val targetCategoryType = if (isDebit) "expense" else "income"

        val dbHelper = AppDatabaseHelper.getInstance(this)
        val allCategories = dbHelper.getCategoriesForType(targetCategoryType)
        val top8Categories = dbHelper.getTop8CategoriesForType(targetCategoryType)

        // Pre-select category: auto-suggest from previous merchant, or default to first category
        selectedCategoryId = dbHelper.findSuggestedCategory(merchant) ?: allCategories.firstOrNull()?.id

        // Bind Views
        val tvAmount = overlayView!!.findViewById<TextView>(R.id.tv_amount)
        val tvTypeBadge = overlayView!!.findViewById<TextView>(R.id.tv_type_badge)
        val tvMerchant = overlayView!!.findViewById<TextView>(R.id.tv_merchant)
        val tvAccount = overlayView!!.findViewById<TextView>(R.id.tv_account)
        val chipsContainer = overlayView!!.findViewById<GridLayout>(R.id.chips_container)
        val etNote = overlayView!!.findViewById<EditText>(R.id.et_note)
        val btnCloseHeader = overlayView!!.findViewById<ImageView>(R.id.btn_close_header)
        val btnDismiss = overlayView!!.findViewById<Button>(R.id.btn_dismiss)
        val btnSave = overlayView!!.findViewById<Button>(R.id.btn_save)
        val overlayRoot = overlayView!!.findViewById<FrameLayout>(R.id.overlay_root)
        val overlayCard = overlayView!!.findViewById<LinearLayout>(R.id.overlay_card)

        tvAmount.text = "${if (isDebit) "-" else "+"}₹${"%.2f".format(amount)}"
        tvAmount.setTextColor(if (isDebit) Color.parseColor("#EF4444") else Color.parseColor("#10B981"))

        tvTypeBadge.text = if (isDebit) "DEBIT" else "CREDIT"
        tvTypeBadge.setBackgroundColor(if (isDebit) Color.parseColor("#371B22") else Color.parseColor("#13332A"))
        tvTypeBadge.setTextColor(if (isDebit) Color.parseColor("#F87171") else Color.parseColor("#34D399"))

        tvMerchant.text = if (!merchant.isNullOrBlank()) merchant else (if (isDebit) "Expense" else "Income")
        tvAccount.text = accountName

        fun renderChips(categoriesToShow: List<NativeCategory>, canExpand: Boolean) {
            chipsContainer.removeAllViews()
            val chipViews = mutableListOf<View>()

            for (cat in categoriesToShow) {
                val chipView = inflater.inflate(R.layout.item_category_chip, chipsContainer, false)
                val tvName = chipView.findViewById<TextView>(R.id.category_name)
                val circle = chipView.findViewById<FrameLayout>(R.id.category_circle)
                val iconView = chipView.findViewById<ImageView>(R.id.category_icon)

                tvName.text = cat.name

                val catColor = try {
                    Color.parseColor(cat.color)
                } catch (e: Exception) {
                    Color.parseColor("#6366F1")
                }

                circle.background = GradientDrawable().apply {
                    shape = GradientDrawable.OVAL
                    setColor(catColor)
                }
                iconView.setImageResource(resolveIconRes(cat.icon))

                val isSelected = selectedCategoryId == cat.id
                updateChipStyle(chipView, isSelected)

                chipView.setOnClickListener {
                    selectedCategoryId = cat.id
                    for (cv in chipViews) {
                        updateChipStyle(cv, false)
                    }
                    updateChipStyle(chipView, true)
                }

                chipViews.add(chipView)
                chipsContainer.addView(chipView)
            }

            if (canExpand && allCategories.size > 8) {
                val moreChip = inflater.inflate(R.layout.item_category_chip, chipsContainer, false)
                val tvMore = moreChip.findViewById<TextView>(R.id.category_name)
                val circleMore = moreChip.findViewById<FrameLayout>(R.id.category_circle)
                val iconMore = moreChip.findViewById<ImageView>(R.id.category_icon)

                tvMore.text = if (isExpanded) "Less" else "+ More (${allCategories.size - 8})"
                tvMore.setTextColor(Color.parseColor("#818CF8"))

                circleMore.background = GradientDrawable().apply {
                    shape = GradientDrawable.OVAL
                    setColor(Color.parseColor("#334155"))
                }
                iconMore.setImageResource(R.drawable.ic_cat_generic)

                moreChip.setOnClickListener {
                    isExpanded = !isExpanded
                    if (isExpanded) {
                        renderChips(allCategories, true)
                    } else {
                        renderChips(top8Categories, true)
                    }
                }
                chipsContainer.addView(moreChip)
            }
        }

        renderChips(top8Categories, true)

        val dismissAction = View.OnClickListener {
            removeOverlayIfExists()
            stopForeground(STOP_FOREGROUND_REMOVE)
            stopSelf()
        }
        btnCloseHeader.setOnClickListener(dismissAction)
        btnDismiss.setOnClickListener(dismissAction)
        overlayRoot.setOnClickListener { dismissAction.onClick(it) }
        overlayCard.setOnClickListener { /* Consume click */ }

        btnSave.setOnClickListener {
            val chosenCatId = selectedCategoryId ?: (allCategories.firstOrNull()?.id ?: 1L)
            val note = etNote.text?.toString()?.trim()

            dbHelper.finalizeRecord(recordId, chosenCatId, note, merchant)
            Log.d(TAG, "Record $recordId finalized with categoryId $chosenCatId and description '$note'")

            removeOverlayIfExists()
            stopForeground(STOP_FOREGROUND_REMOVE)
            stopSelf()
        }

        windowManager?.addView(overlayView, params)

        // Automatically focus Description field and open soft keyboard
        Handler(Looper.getMainLooper()).postDelayed({
            try {
                etNote.requestFocus()
                val imm = getSystemService(Context.INPUT_METHOD_SERVICE) as? InputMethodManager
                imm?.showSoftInput(etNote, InputMethodManager.SHOW_IMPLICIT)
            } catch (e: Exception) {
                Log.w(TAG, "Failed to auto-open keyboard", e)
            }
        }, 300)
    }

    private fun updateChipStyle(chipView: View, isSelected: Boolean) {
        val root = chipView.findViewById<LinearLayout>(R.id.chip_root)
        val tvName = chipView.findViewById<TextView>(R.id.category_name)

        if (isSelected) {
            root.setBackgroundResource(R.drawable.bg_chip_selected)
            tvName.setTextColor(Color.parseColor("#FFFFFF"))
            tvName.paint.isFakeBoldText = true
        } else {
            root.setBackgroundResource(R.drawable.bg_chip_unselected)
            tvName.setTextColor(Color.parseColor("#94A3B8"))
            tvName.paint.isFakeBoldText = false
        }
    }

    private fun resolveIconRes(iconName: String): Int {
        return when (iconName.lowercase()) {
            "restaurant", "food" -> R.drawable.ic_cat_restaurant
            else -> R.drawable.ic_cat_generic
        }
    }

    private fun removeOverlayIfExists() {
        if (overlayView != null && windowManager != null) {
            try {
                windowManager?.removeView(overlayView)
            } catch (e: Exception) {
                Log.e(TAG, "Error removing overlay view", e)
            } finally {
                overlayView = null
            }
        }
    }

    override fun onDestroy() {
        removeOverlayIfExists()
        super.onDestroy()
    }
}
