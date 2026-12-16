package com.example.unified_hub.ui

import android.app.Activity
import android.graphics.Color
import android.graphics.drawable.ColorDrawable
import android.graphics.drawable.GradientDrawable
import android.os.Bundle
import android.util.Log
import android.view.LayoutInflater
import android.view.View
import android.view.Window
import android.widget.*
import com.example.unified_hub.R
import com.example.unified_hub.data.AppDatabaseHelper
import com.example.unified_hub.data.NativeCategory
import com.example.unified_hub.notification.NotificationHelper

class OverlayDialogActivity : Activity() {

    companion object {
        private const val TAG = "OverlayDialogActivity"
    }

    private var selectedCategoryId: Long? = null
    private var isExpanded = false

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        requestWindowFeature(Window.FEATURE_NO_TITLE)
        window.setBackgroundDrawable(ColorDrawable(Color.TRANSPARENT))

        if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(true)
            setTurnScreenOn(true)
        } else {
            @Suppress("DEPRECATION")
            window.addFlags(
                android.view.WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                android.view.WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON
            )
        }

        val recordId = intent.getLongExtra("record_id", -1L)
        val amount = intent.getDoubleExtra("amount", 0.0)
        val type = intent.getStringExtra("type") ?: "debit"
        val merchant = intent.getStringExtra("merchant")
        val accountName = intent.getStringExtra("account_name") ?: "Account"
        val senderId = intent.getStringExtra("sender_id") ?: ""
        val rawSms = intent.getStringExtra("raw_sms") ?: ""

        if (recordId == -1L) {
            finish()
            return
        }

        val dbHelper = AppDatabaseHelper.getInstance(this)
        if (dbHelper.isRecordDone(recordId)) {
            Log.d(TAG, "Record $recordId is already finalized. Dismissing duplicate.")
            NotificationHelper.cancelNotification(this, recordId)
            finish()
            return
        }

        // Cancel notification if active
        NotificationHelper.cancelNotification(this, recordId)

        setContentView(R.layout.layout_overlay_transaction)

        val isDebit = type.equals("debit", ignoreCase = true)
        val targetCategoryType = if (isDebit) "expense" else "income"

        val allCategories = dbHelper.getCategoriesForType(targetCategoryType)
        val top8Categories = dbHelper.getTop8CategoriesForType(targetCategoryType)

        selectedCategoryId = dbHelper.findSuggestedCategory(merchant)

        val tvAmount = findViewById<TextView>(R.id.tv_amount)
        val tvTypeBadge = findViewById<TextView>(R.id.tv_type_badge)
        val tvMerchant = findViewById<TextView>(R.id.tv_merchant)
        val tvAccount = findViewById<TextView>(R.id.tv_account)
        val chipsContainer = findViewById<GridLayout>(R.id.chips_container)
        val etNote = findViewById<EditText>(R.id.et_note)
        val btnCloseHeader = findViewById<ImageView>(R.id.btn_close_header)
        val btnDismiss = findViewById<Button>(R.id.btn_dismiss)
        val btnSave = findViewById<Button>(R.id.btn_save)
        val overlayRoot = findViewById<FrameLayout>(R.id.overlay_root)
        val overlayCard = findViewById<LinearLayout>(R.id.overlay_card)

        tvAmount.text = "${if (isDebit) "-" else "+"}₹${"%.2f".format(amount)}"
        tvAmount.setTextColor(if (isDebit) Color.parseColor("#EF4444") else Color.parseColor("#10B981"))

        tvTypeBadge.text = if (isDebit) "EXPENSE" else "INCOME"
        tvTypeBadge.setBackgroundColor(if (isDebit) Color.parseColor("#371B22") else Color.parseColor("#13332A"))
        tvTypeBadge.setTextColor(if (isDebit) Color.parseColor("#F87171") else Color.parseColor("#34D399"))

        tvMerchant.text = if (!merchant.isNullOrBlank()) merchant else (if (isDebit) "Expense" else "Income")
        tvAccount.text = accountName

        val inflater = LayoutInflater.from(this)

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

                val circleBg = GradientDrawable().apply {
                    shape = GradientDrawable.OVAL
                    setColor(catColor)
                }
                circle.background = circleBg

                iconView.setImageResource(
                    if (cat.icon.lowercase() in listOf("restaurant", "food")) {
                        R.drawable.ic_cat_restaurant
                    } else {
                        R.drawable.ic_cat_generic
                    }
                )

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
            NotificationHelper.cancelNotification(this, recordId)
            finish()
        }
        btnCloseHeader.setOnClickListener(dismissAction)
        btnDismiss.setOnClickListener {
            com.example.unified_hub.parser.SmsSemanticLearner.recordFalsePositive(this, senderId, rawSms)
            dismissAction.onClick(it)
        }
        overlayRoot.setOnClickListener { dismissAction.onClick(it) }
        overlayCard.setOnClickListener { /* Consume click */ }

        btnSave.setOnClickListener {
            val chosenCatId = selectedCategoryId ?: (allCategories.firstOrNull()?.id ?: 1L)
            val note = etNote.text?.toString()?.trim()

            dbHelper.finalizeRecord(recordId, chosenCatId, note, merchant)
            com.example.unified_hub.parser.SmsSemanticLearner.recordConfirmed(this, senderId, rawSms)
            NotificationHelper.cancelNotification(this, recordId)
            Log.d(TAG, "Record $recordId finalized via Activity with categoryId $chosenCatId")
            finish()
        }

        // Auto-focus description input and show soft keyboard
        etNote.postDelayed({
            try {
                etNote.requestFocus()
                val imm = getSystemService(android.content.Context.INPUT_METHOD_SERVICE) as? android.view.inputmethod.InputMethodManager
                imm?.showSoftInput(etNote, android.view.inputmethod.InputMethodManager.SHOW_IMPLICIT)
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
}
