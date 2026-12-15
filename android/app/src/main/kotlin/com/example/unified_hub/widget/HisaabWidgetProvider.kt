package com.example.unified_hub.widget

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.util.SizeF
import android.view.View
import android.widget.RemoteViews
import com.example.unified_hub.MainActivity
import com.example.unified_hub.R
import com.example.unified_hub.data.AppDatabaseHelper
import com.example.unified_hub.data.StatementRecord
import com.example.unified_hub.data.WidgetSummaryData
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

open class HisaabWidgetProvider : AppWidgetProvider() {

    companion object {
        const val ACTION_MANUAL_REFRESH = "com.example.unified_hub.ACTION_WIDGET_REFRESH"

        fun updateAllWidgets(context: Context) {
            val appWidgetManager = AppWidgetManager.getInstance(context) ?: return
            val widgetClasses = listOf(
                HisaabWidgetProvider::class.java,
                HisaabDashboardWidgetProvider::class.java,
                HisaabWidget4x1::class.java,
                HisaabWidget2x2::class.java,
                HisaabWidget3x2::class.java,
                HisaabWidget4x2::class.java,
                HisaabWidget3x3::class.java,
                HisaabWidget4x3::class.java,
                HisaabWidget4x4::class.java,
                HisaabWidget1x2::class.java
            )

            for (cls in widgetClasses) {
                val component = ComponentName(context, cls)
                val ids = appWidgetManager.getAppWidgetIds(component)
                if (ids.isNotEmpty()) {
                    val intent = Intent(context, cls).apply {
                        action = AppWidgetManager.ACTION_APPWIDGET_UPDATE
                        putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids)
                    }
                    context.sendBroadcast(intent)
                }
            }
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action == ACTION_MANUAL_REFRESH) {
            updateAllWidgets(context)
        }
    }

    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        Thread {
            val dbHelper = AppDatabaseHelper.getInstance(context)
            val data = dbHelper.getWidgetSummaryData()

            for (appWidgetId in appWidgetIds) {
                val options = appWidgetManager.getAppWidgetOptions(appWidgetId)
                val views = buildRemoteViews(context, appWidgetId, options, data)
                appWidgetManager.updateAppWidget(appWidgetId, views)
            }
        }.start()
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle
    ) {
        super.onAppWidgetOptionsChanged(context, appWidgetManager, appWidgetId, newOptions)
        Thread {
            val dbHelper = AppDatabaseHelper.getInstance(context)
            val data = dbHelper.getWidgetSummaryData()
            val views = buildRemoteViews(context, appWidgetId, newOptions, data)
            appWidgetManager.updateAppWidget(appWidgetId, views)
        }.start()
    }

    private fun buildRemoteViews(
        context: Context,
        appWidgetId: Int,
        options: Bundle?,
        data: WidgetSummaryData
    ): RemoteViews {
        val minWidth = options?.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH) ?: 200
        val minHeight = options?.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT) ?: 100

        // On Android 12+ (API 31+), create responsive layouts map for fluid home screen resizing
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val v1x2 = create1x2Views(context, appWidgetId, data)
            val compactViews = createCompactViews(context, appWidgetId, data)
            val squareViews = createSquareViews(context, appWidgetId, data)
            val mediumViews = createMediumViews(context, appWidgetId, data)
            val largeViews = createLargeViews(context, appWidgetId, data)

            val viewMapping = mapOf(
                SizeF(60f, 110f) to v1x2,          // 1x2
                SizeF(180f, 40f) to compactViews,   // 4x1, 2x1
                SizeF(120f, 110f) to squareViews,   // 2x2, 3x2
                SizeF(180f, 110f) to mediumViews,   // 4x2, 3x3
                SizeF(180f, 180f) to largeViews     // 4x3, 4x4
            )
            return RemoteViews(viewMapping)
        }

        // For pre-Android 12 devices, pick optimal layout based on current options
        return when {
            minWidth < 90 && minHeight >= 90 -> create1x2Views(context, appWidgetId, data)
            minHeight < 90 -> createCompactViews(context, appWidgetId, data)
            minWidth < 180 && minHeight in 90..170 -> createSquareViews(context, appWidgetId, data)
            minWidth >= 180 && minHeight in 90..170 -> createMediumViews(context, appWidgetId, data)
            else -> createLargeViews(context, appWidgetId, data)
        }
    }

    // 0. Slim 1x2 Vertical View
    private fun create1x2Views(context: Context, appWidgetId: Int, data: WidgetSummaryData): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.widget_layout_vertical_1x2)
        views.setTextViewText(R.id.tv_1x2_today_expense, formatCurrency(data.todayExpense))

        attachClickIntents(
            context, appWidgetId, views,
            rootId = R.id.widget_1x2_root,
            addBtnId = R.id.btn_1x2_add,
            syncBtnId = R.id.btn_1x2_sync
        )
        return views
    }

    // 1. Compact Views (4x1, 2x1, 1x2)
    private fun createCompactViews(context: Context, appWidgetId: Int, data: WidgetSummaryData): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.widget_layout_compact)
        views.setTextViewText(R.id.tv_compact_balance, formatCurrency(data.totalBalance))
        views.setTextViewText(R.id.tv_compact_today_expense, formatCurrency(data.todayExpense))

        attachClickIntents(
            context, appWidgetId, views,
            rootId = R.id.widget_compact_root,
            addBtnId = R.id.btn_compact_add,
            syncBtnId = R.id.btn_compact_sync
        )
        return views
    }

    // 2. Square Views (2x2, 3x2)
    private fun createSquareViews(context: Context, appWidgetId: Int, data: WidgetSummaryData): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.widget_layout_square)
        views.setTextViewText(R.id.tv_square_today_expense, formatCurrency(data.todayExpense))
        views.setTextViewText(R.id.tv_square_today_count, "${data.todayCount} today")
        views.setTextViewText(R.id.tv_square_balance, formatCurrency(data.totalBalance))
        views.setTextViewText(R.id.tv_square_month_expense, formatCurrency(data.monthExpense))

        attachClickIntents(
            context, appWidgetId, views,
            rootId = R.id.widget_square_root,
            addBtnId = R.id.btn_square_add,
            syncBtnId = R.id.btn_square_sync
        )
        return views
    }

    // 3. Medium Views (4x2, 3x3)
    private fun createMediumViews(context: Context, appWidgetId: Int, data: WidgetSummaryData): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.widget_layout_medium)
        views.setTextViewText(R.id.tv_medium_balance, formatCurrency(data.totalBalance))
        views.setTextViewText(R.id.tv_medium_today_expense, formatCurrency(data.todayExpense))
        views.setTextViewText(R.id.tv_medium_month_expense, formatCurrency(data.monthExpense))

        val recents = data.recentTransactions
        if (recents.isNotEmpty()) {
            views.setViewVisibility(R.id.tv_medium_empty, View.GONE)

            // Row 1
            views.setViewVisibility(R.id.row_medium_item_1, View.VISIBLE)
            populateTransactionRow(
                views, recents[0],
                catId = R.id.tv_medium_row1_cat,
                descId = R.id.tv_medium_row1_desc,
                amountId = R.id.tv_medium_row1_amount
            )

            // Row 2
            if (recents.size > 1) {
                views.setViewVisibility(R.id.row_medium_item_2, View.VISIBLE)
                populateTransactionRow(
                    views, recents[1],
                    catId = R.id.tv_medium_row2_cat,
                    descId = R.id.tv_medium_row2_desc,
                    amountId = R.id.tv_medium_row2_amount
                )
            } else {
                views.setViewVisibility(R.id.row_medium_item_2, View.GONE)
            }
        } else {
            views.setViewVisibility(R.id.row_medium_item_1, View.GONE)
            views.setViewVisibility(R.id.row_medium_item_2, View.GONE)
            views.setViewVisibility(R.id.tv_medium_empty, View.VISIBLE)
        }

        attachClickIntents(
            context, appWidgetId, views,
            rootId = R.id.widget_medium_root,
            addBtnId = R.id.btn_medium_add,
            syncBtnId = R.id.btn_medium_sync,
            scanBtnId = R.id.btn_medium_scan
        )
        return views
    }

    // 4. Large Views (4x3, 4x4)
    private fun createLargeViews(context: Context, appWidgetId: Int, data: WidgetSummaryData): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.widget_layout_large)
        val dateFormat = SimpleDateFormat("EEEE, d MMMM", Locale.getDefault())
        views.setTextViewText(R.id.tv_large_date, dateFormat.format(Date()))
        views.setTextViewText(R.id.tv_large_balance, formatCurrency(data.totalBalance))
        views.setTextViewText(R.id.tv_large_today_expense, formatCurrency(data.todayExpense))
        views.setTextViewText(R.id.tv_large_today_income, formatCurrency(data.todayIncome))
        views.setTextViewText(R.id.tv_large_month_expense, formatCurrency(data.monthExpense))

        val recents = data.recentTransactions
        if (recents.isNotEmpty()) {
            views.setViewVisibility(R.id.tv_large_empty, View.GONE)

            val rowIds = listOf(
                Triple(R.id.row_large_item_1, R.id.tv_large_row1_cat, Pair(R.id.tv_large_row1_desc, R.id.tv_large_row1_amount)),
                Triple(R.id.row_large_item_2, R.id.tv_large_row2_cat, Pair(R.id.tv_large_row2_desc, R.id.tv_large_row2_amount)),
                Triple(R.id.row_large_item_3, R.id.tv_large_row3_cat, Pair(R.id.tv_large_row3_desc, R.id.tv_large_row3_amount)),
                Triple(R.id.row_large_item_4, R.id.tv_large_row4_cat, Pair(R.id.tv_large_row4_desc, R.id.tv_large_row4_amount))
            )

            for (i in 0 until 4) {
                val rowConfig = rowIds[i]
                if (i < recents.size) {
                    views.setViewVisibility(rowConfig.first, View.VISIBLE)
                    populateTransactionRow(
                        views, recents[i],
                        catId = rowConfig.second,
                        descId = rowConfig.third.first,
                        amountId = rowConfig.third.second
                    )
                } else {
                    views.setViewVisibility(rowConfig.first, View.GONE)
                }
            }
        } else {
            views.setViewVisibility(R.id.row_large_item_1, View.GONE)
            views.setViewVisibility(R.id.row_large_item_2, View.GONE)
            views.setViewVisibility(R.id.row_large_item_3, View.GONE)
            views.setViewVisibility(R.id.row_large_item_4, View.GONE)
            views.setViewVisibility(R.id.tv_large_empty, View.VISIBLE)
        }

        attachClickIntents(
            context, appWidgetId, views,
            rootId = R.id.widget_large_root,
            addBtnId = R.id.btn_large_add,
            syncBtnId = R.id.btn_large_sync,
            scanBtnId = R.id.btn_large_scan
        )
        return views
    }

    private fun populateTransactionRow(
        views: RemoteViews,
        record: StatementRecord,
        catId: Int,
        descId: Int,
        amountId: Int
    ) {
        val catName = if (record.categoryName.length > 10) record.categoryName.take(9) + "…" else record.categoryName
        views.setTextViewText(catId, catName)

        val desc = when {
            !record.merchant.isNullOrBlank() -> record.merchant
            !record.note.isNullOrBlank() -> record.note
            else -> "Transaction"
        }
        views.setTextViewText(descId, desc)

        val isDebit = record.type.equals("debit", ignoreCase = true)
        val prefix = if (isDebit) "-₹" else "+₹"
        views.setTextViewText(amountId, "$prefix${"%.2f".format(record.amount)}")
        views.setTextColor(amountId, if (isDebit) 0xFFEF4444.toInt() else 0xFF10B981.toInt())
    }

    private fun attachClickIntents(
        context: Context,
        appWidgetId: Int,
        views: RemoteViews,
        rootId: Int,
        addBtnId: Int? = null,
        syncBtnId: Int? = null,
        scanBtnId: Int? = null
    ) {
        // Root click -> Open App
        val rootIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val rootPending = PendingIntent.getActivity(
            context,
            appWidgetId * 10 + 1,
            rootIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        views.setOnClickPendingIntent(rootId, rootPending)

        // Add Button -> Open App to Add Transaction
        addBtnId?.let { btnId ->
            val addIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
                putExtra("action", "add_transaction")
            }
            val addPending = PendingIntent.getActivity(
                context,
                appWidgetId * 10 + 2,
                addIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(btnId, addPending)
        }

        // Sync Button -> Refresh Widget Data
        syncBtnId?.let { btnId ->
            val refreshIntent = Intent(context, HisaabWidgetProvider::class.java).apply {
                action = ACTION_MANUAL_REFRESH
            }
            val refreshPending = PendingIntent.getBroadcast(
                context,
                appWidgetId * 10 + 3,
                refreshIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(btnId, refreshPending)
        }

        // Scan Button -> Open App to Scan SMS
        scanBtnId?.let { btnId ->
            val scanIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
                putExtra("action", "scan_sms")
            }
            val scanPending = PendingIntent.getActivity(
                context,
                appWidgetId * 10 + 4,
                scanIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(btnId, scanPending)
        }
    }

    private fun formatCurrency(amount: Double): String {
        val symbols = java.text.DecimalFormatSymbols(java.util.Locale.ENGLISH)
        val df = java.text.DecimalFormat("#,##,##0.00", symbols)
        return "₹${df.format(amount)}"
    }
}

class HisaabWidget4x1 : HisaabWidgetProvider()
class HisaabWidget2x2 : HisaabWidgetProvider()
class HisaabWidget3x2 : HisaabWidgetProvider()
class HisaabWidget4x2 : HisaabWidgetProvider()
class HisaabWidget3x3 : HisaabWidgetProvider()
class HisaabWidget4x3 : HisaabWidgetProvider()
class HisaabWidget4x4 : HisaabWidgetProvider()
class HisaabWidget1x2 : HisaabWidgetProvider()
