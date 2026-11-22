package com.example.unified_hub.pdf

import android.content.Context
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.RectF
import android.graphics.Typeface
import android.graphics.pdf.PdfDocument
import com.example.unified_hub.data.StatementRecord
import com.example.unified_hub.util.GujaratiTranslator
import java.io.File
import java.io.FileOutputStream
import java.io.OutputStream
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import kotlin.math.ceil
import kotlin.math.max

object PdfStatementGenerator {

    private const val PAGE_WIDTH = 595
    private const val PAGE_HEIGHT = 842
    private const val MARGIN = 36f

    /**
     * Generates today's single-day PDF statement for WhatsApp automated sharing.
     */
    fun generateDailyStatement(
        context: Context,
        dateMillis: Long,
        records: List<StatementRecord>
    ): File {
        val fileDateFormat = SimpleDateFormat("yyyyMMdd", Locale.getDefault())
        val statementsDir = File(context.filesDir, "statements").apply { mkdirs() }
        val pdfFile = File(statementsDir, "daily_statement_${fileDateFormat.format(Date(dateMillis))}.pdf")

        FileOutputStream(pdfFile).use { outputStream ->
            // Use same day start and end timestamps
            val cal = java.util.Calendar.getInstance().apply {
                timeInMillis = dateMillis
                set(java.util.Calendar.HOUR_OF_DAY, 0)
                set(java.util.Calendar.MINUTE, 0)
                set(java.util.Calendar.SECOND, 0)
                set(java.util.Calendar.MILLISECOND, 0)
            }
            val startMillis = cal.timeInMillis
            cal.set(java.util.Calendar.HOUR_OF_DAY, 23)
            cal.set(java.util.Calendar.MINUTE, 59)
            cal.set(java.util.Calendar.SECOND, 59)
            val endMillis = cal.timeInMillis

            generateCustomRangeStatement(
                context = context,
                startDateMillis = startMillis,
                endDateMillis = endMillis,
                records = records,
                language = "gu", // Default daily share includes Gujarati manual descriptions
                outputStream = outputStream
            )
        }

        return pdfFile
    }

    /**
     * Generates a multi-page PDF statement for any given date range (30, 60, 90 days, or custom)
     * and streams it directly to the user's chosen file destination via Storage Access Framework.
     * Supports both English ("en") and Gujarati ("gu").
     */
    fun generateCustomRangeStatement(
        context: Context,
        startDateMillis: Long,
        endDateMillis: Long,
        records: List<StatementRecord>,
        language: String,
        outputStream: OutputStream
    ) {
        val isGu = language.equals("gu", ignoreCase = true)
        val dateFormat = SimpleDateFormat("dd MMM yyyy", Locale.getDefault())
        val timeFormat = SimpleDateFormat("dd/MM hh:mm a", Locale.getDefault())

        val startDateStr = dateFormat.format(Date(startDateMillis))
        val endDateStr = dateFormat.format(Date(endDateMillis))
        val rangeStr = if (startDateStr == endDateStr) startDateStr else "$startDateStr — $endDateStr"

        // Calculate Totals
        val totalExpense = records.filter { it.type.equals("debit", ignoreCase = true) }.sumOf { it.amount }
        val totalIncome = records.filter { it.type.equals("credit", ignoreCase = true) }.sumOf { it.amount }
        val netFlow = totalIncome - totalExpense

        // Calculate pagination (Page 1 fits 22 rows; subsequent pages fit 28 rows)
        val page1Capacity = 22
        val subsequentCapacity = 28
        val totalPages = if (records.size <= page1Capacity) {
            1
        } else {
            1 + ceil((records.size - page1Capacity).toDouble() / subsequentCapacity.toDouble()).toInt()
        }

        val document = PdfDocument()
        val paint = Paint(Paint.ANTI_ALIAS_FLAG)

        var recordIndex = 0
        var currentPageNum = 1

        while (currentPageNum <= totalPages) {
            // Guard against generating an empty trailing page if all records were consumed
            if (currentPageNum > 1 && recordIndex >= records.size) {
                break
            }

            val pageInfo = PdfDocument.PageInfo.Builder(PAGE_WIDTH, PAGE_HEIGHT, currentPageNum).create()
            val page = document.startPage(pageInfo)
            val canvas = page.canvas

            var currentY = 0f

            if (currentPageNum == 1) {
                // PAGE 1 FULL HEADER
                paint.color = Color.parseColor("#1E293B")
                canvas.drawRect(0f, 0f, PAGE_WIDTH.toFloat(), 105f, paint)

                paint.color = Color.parseColor("#6366F1")
                canvas.drawRect(0f, 105f, PAGE_WIDTH.toFloat(), 109f, paint)

                // Title
                paint.color = Color.WHITE
                paint.textSize = 20f
                paint.typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
                val brandTitle = if (isGu) "હિસાબ ટ્રેકર" else "HISAAB TRACKER"
                canvas.drawText(brandTitle, MARGIN, 45f, paint)

                // Subtitle
                paint.textSize = 12f
                paint.typeface = Typeface.create(Typeface.DEFAULT, Typeface.NORMAL)
                paint.color = Color.parseColor("#CBD5E1")
                val brandSub = if (isGu) "નાણાકીય વ્યવહાર સ્ટેટમેન્ટ" else "Account Transaction Statement"
                canvas.drawText(brandSub, MARGIN, 68f, paint)

                // Date Range on Header Right
                paint.textAlign = Paint.Align.RIGHT
                paint.textSize = 11f
                paint.typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
                paint.color = Color.WHITE
                canvas.drawText(rangeStr, PAGE_WIDTH - MARGIN, 52f, paint)

                paint.typeface = Typeface.create(Typeface.DEFAULT, Typeface.NORMAL)
                paint.textSize = 10f
                paint.color = Color.parseColor("#94A3B8")
                val countText = if (isGu) "${records.size} વ્યવહારો નોંધાયેલા" else "${records.size} Total Transactions"
                canvas.drawText(countText, PAGE_WIDTH - MARGIN, 70f, paint)
                paint.textAlign = Paint.Align.LEFT

                // Summary Cards (Expense, Income, Net)
                val boxTop = 122f
                val boxHeight = 54f
                val gap = 10f
                val availableWidth = PAGE_WIDTH - (MARGIN * 2) - (gap * 2)
                val boxWidth = availableWidth / 3f

                val expLabel = if (isGu) "કુલ ખર્ચ" else "TOTAL EXPENSES"
                val incLabel = if (isGu) "કુલ આવક" else "TOTAL INCOME"
                val netLabel = if (isGu) "ચોખ્ખી રકમ" else "NET FLOW"

                drawSummaryCard(
                    canvas, paint,
                    left = MARGIN, top = boxTop, width = boxWidth, height = boxHeight,
                    label = expLabel,
                    value = "₹${"%.2f".format(totalExpense)}",
                    accentColor = Color.parseColor("#EF4444")
                )

                drawSummaryCard(
                    canvas, paint,
                    left = MARGIN + boxWidth + gap, top = boxTop, width = boxWidth, height = boxHeight,
                    label = incLabel,
                    value = "₹${"%.2f".format(totalIncome)}",
                    accentColor = Color.parseColor("#10B981")
                )

                val netColor = if (netFlow >= 0) Color.parseColor("#10B981") else Color.parseColor("#EF4444")
                val netPrefix = if (netFlow >= 0) "+₹" else "-₹"
                drawSummaryCard(
                    canvas, paint,
                    left = MARGIN + (boxWidth + gap) * 2, top = boxTop, width = boxWidth, height = boxHeight,
                    label = netLabel,
                    value = "$netPrefix${"%.2f".format(Math.abs(netFlow))}",
                    accentColor = netColor
                )

                currentY = 196f
            } else {
                // SUBSEQUENT PAGES: Compact Header Bar
                paint.color = Color.parseColor("#1E293B")
                canvas.drawRect(0f, 0f, PAGE_WIDTH.toFloat(), 38f, paint)

                paint.color = Color.parseColor("#6366F1")
                canvas.drawRect(0f, 38f, PAGE_WIDTH.toFloat(), 40f, paint)

                paint.color = Color.WHITE
                paint.textSize = 11f
                paint.typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
                val topBrand = if (isGu) "હિસાબ ટ્રેકર સ્ટેટમેન્ટ" else "Hisaab Tracker Statement"
                canvas.drawText("$topBrand • $rangeStr", MARGIN, 24f, paint)

                paint.textAlign = Paint.Align.RIGHT
                paint.color = Color.parseColor("#CBD5E1")
                paint.textSize = 10f
                paint.typeface = Typeface.create(Typeface.DEFAULT, Typeface.NORMAL)
                val pageIndicator = if (isGu) "પાનુ $currentPageNum / $totalPages" else "Page $currentPageNum of $totalPages"
                canvas.drawText(pageIndicator, PAGE_WIDTH - MARGIN, 24f, paint)
                paint.textAlign = Paint.Align.LEFT

                currentY = 52f
            }

            // Table Column Header Background
            paint.color = Color.parseColor("#F1F5F9")
            canvas.drawRoundRect(RectF(MARGIN, currentY, PAGE_WIDTH - MARGIN, currentY + 22f), 5f, 5f, paint)

            // Column Header Text
            paint.color = Color.parseColor("#475569")
            paint.textSize = 9.5f
            paint.typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)

            val colDate = MARGIN + 6f
            val colType = MARGIN + 84f
            val colCategory = MARGIN + 138f
            val colDesc = MARGIN + 230f
            val colAmount = PAGE_WIDTH - MARGIN - 6f

            val headerDate = if (isGu) "તારીખ / સમય" else "DATE / TIME"
            val headerType = if (isGu) "પ્રકાર" else "TYPE"
            val headerCat = if (isGu) "કેટેગરી" else "CATEGORY"
            val headerDesc = if (isGu) "વિગત / નોંધ" else "MERCHANT / NOTE"
            val headerAmt = if (isGu) "રકમ" else "AMOUNT"

            canvas.drawText(headerDate, colDate, currentY + 15f, paint)
            canvas.drawText(headerType, colType, currentY + 15f, paint)
            canvas.drawText(headerCat, colCategory, currentY + 15f, paint)
            canvas.drawText(headerDesc, colDesc, currentY + 15f, paint)

            paint.textAlign = Paint.Align.RIGHT
            canvas.drawText(headerAmt, colAmount, currentY + 15f, paint)
            paint.textAlign = Paint.Align.LEFT

            currentY += 25f

            // Rows Rendering
            if (records.isEmpty()) {
                paint.color = Color.parseColor("#94A3B8")
                paint.textSize = 12f
                paint.typeface = Typeface.create(Typeface.DEFAULT, Typeface.ITALIC)
                val emptyMsg = if (isGu) "આ સમયગાળા માટે કોઈ વ્યવહારો નોંધાયેલા નથી." else "No transactions recorded for this selected period."
                canvas.drawText(emptyMsg, MARGIN + 8f, currentY + 26f, paint)
            } else {
                val rowHeight = 25f
                val bottomLimit = PAGE_HEIGHT - 50f

                while (recordIndex < records.size && currentY + rowHeight <= bottomLimit) {
                    val rec = records[recordIndex]
                    val isDebit = rec.type.equals("debit", ignoreCase = true)

                    // Alternating background
                    if (recordIndex % 2 == 1) {
                        paint.color = Color.parseColor("#F8FAFC")
                        canvas.drawRect(MARGIN, currentY, PAGE_WIDTH - MARGIN, currentY + rowHeight, paint)
                    }

                    // Bottom divider line
                    paint.color = Color.parseColor("#E2E8F0")
                    paint.strokeWidth = 0.5f
                    canvas.drawLine(MARGIN, currentY + rowHeight, PAGE_WIDTH - MARGIN, currentY + rowHeight, paint)

                    val textY = currentY + 16f

                    // 1. Date & Time
                    paint.color = Color.parseColor("#334155")
                    paint.textSize = 9f
                    paint.typeface = Typeface.create(Typeface.DEFAULT, Typeface.NORMAL)
                    canvas.drawText(timeFormat.format(Date(rec.datetime)), colDate, textY, paint)

                    // 2. Type Badge
                    paint.color = if (isDebit) Color.parseColor("#DC2626") else Color.parseColor("#16A34A")
                    paint.typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
                    val typeText = if (isGu) {
                        if (isDebit) "ઉધાર" else "જમા"
                    } else {
                        if (isDebit) "Debit" else "Credit"
                    }
                    canvas.drawText(typeText, colType, textY, paint)

                    // 3. Category
                    paint.color = Color.parseColor("#1E293B")
                    paint.typeface = Typeface.create(Typeface.DEFAULT, Typeface.NORMAL)
                    val catName = translateCategoryName(rec.categoryName, isGu)
                    val catTruncated = if (catName.length > 14) catName.take(13) + "…" else catName
                    canvas.drawText(catTruncated, colCategory, textY, paint)

                    // 4. Merchant / Note Description
                    val detail = formatRecordDescription(rec, isGu)
                    val detailTruncated = if (detail.length > 30) detail.take(29) + "…" else detail
                    paint.color = Color.parseColor("#475569")
                    canvas.drawText(detailTruncated, colDesc, textY, paint)

                    // 5. Amount
                    paint.textAlign = Paint.Align.RIGHT
                    paint.color = if (isDebit) Color.parseColor("#DC2626") else Color.parseColor("#16A34A")
                    paint.typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
                    val amountStr = "${if (isDebit) "-₹" else "+₹"}${"%.2f".format(rec.amount)}"
                    canvas.drawText(amountStr, colAmount, textY, paint)
                    paint.textAlign = Paint.Align.LEFT

                    currentY += rowHeight
                    recordIndex++
                }
            }

            // Footer
            paint.color = Color.parseColor("#E2E8F0")
            paint.strokeWidth = 1f
            canvas.drawLine(MARGIN, PAGE_HEIGHT - 38f, PAGE_WIDTH - MARGIN, PAGE_HEIGHT - 38f, paint)

            paint.color = Color.parseColor("#94A3B8")
            paint.textSize = 8.5f
            paint.typeface = Typeface.create(Typeface.DEFAULT, Typeface.NORMAL)
            val footerNote = if (isGu) {
                "હિસાબ ટ્રેકર • ૧૦૦% ઓફલાઇન • પાનુ $currentPageNum / $totalPages"
            } else {
                "Hisaab Tracker • 100% Offline & Private • Page $currentPageNum of $totalPages"
            }
            canvas.drawText(footerNote, MARGIN, PAGE_HEIGHT - 22f, paint)

            val exportTime = SimpleDateFormat("dd/MM/yyyy hh:mm a", Locale.getDefault()).format(Date())
            paint.textAlign = Paint.Align.RIGHT
            val stampText = if (isGu) "તારીખ: $exportTime" else "Exported: $exportTime"
            canvas.drawText(stampText, PAGE_WIDTH - MARGIN, PAGE_HEIGHT - 22f, paint)
            paint.textAlign = Paint.Align.LEFT

            document.finishPage(page)
            currentPageNum++
        }

        document.writeTo(outputStream)
        document.close()
    }

    private fun drawSummaryCard(
        canvas: Canvas,
        paint: Paint,
        left: Float,
        top: Float,
        width: Float,
        height: Float,
        label: String,
        value: String,
        accentColor: Int
    ) {
        val rect = RectF(left, top, left + width, top + height)
        paint.color = Color.parseColor("#F8FAFC")
        canvas.drawRoundRect(rect, 8f, 8f, paint)

        paint.color = Color.parseColor("#E2E8F0")
        paint.style = Paint.Style.STROKE
        paint.strokeWidth = 1f
        canvas.drawRoundRect(rect, 8f, 8f, paint)
        paint.style = Paint.Style.FILL

        // Label
        paint.color = Color.parseColor("#64748B")
        paint.textSize = 8.5f
        paint.typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        canvas.drawText(label, left + 8f, top + 17f, paint)

        // Value
        paint.color = accentColor
        paint.textSize = 14f
        paint.typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        canvas.drawText(value, left + 8f, top + 40f, paint)
    }

    private fun translateCategoryName(catName: String, isGu: Boolean): String {
        if (!isGu) return catName
        val key = catName.trim().lowercase()
        return when {
            key.contains("food") || key.contains("dining") || key.contains("restaurant") -> "ખોરાક / ભોજન"
            key.contains("grocer") || key.contains("ration") -> "કરિયાણું / રાશન"
            key.contains("shop") || key.contains("cloth") -> "ખરીદી"
            key.contains("fuel") || key.contains("petrol") || key.contains("diesel") || key.contains("cng") -> "ઇંધણ / પેટ્રોલ"
            key.contains("travel") || key.contains("transport") || key.contains("cab") || key.contains("auto") -> "મુસાફરી / ભાડું"
            key.contains("bill") || key.contains("utilit") || key.contains("electric") || key.contains("water") -> "લાઇટ / બિલ / સેવાઓ"
            key.contains("entertain") || key.contains("movie") -> "મનોરંજન"
            key.contains("health") || key.contains("medic") || key.contains("doctor") -> "દવાઓ / તબીબી"
            key.contains("salary") -> "પગાર"
            key.contains("invest") || key.contains("mutual") || key.contains("stock") -> "રોકાણ"
            key.contains("rent") -> "મકાન / દુકાન ભાડું"
            key.contains("recharge") || key.contains("mobile") -> "મોબાઇલ રિચાર્જ"
            key.contains("transfer") -> "ટ્રાન્સફર"
            key.contains("fee") || key.contains("educat") || key.contains("school") -> "શિક્ષણ ફી"
            key.contains("general") || key.contains("other") || key.contains("uncategor") -> "અન્ય / સામાન્ય"
            else -> GujaratiTranslator.translateToGujarati(catName)
        }
    }

    private fun formatRecordDescription(rec: StatementRecord, isGu: Boolean): String {
        val isManual = rec.rawSms.isBlank() || rec.rawSms.equals("Manual entry", ignoreCase = true)
        val raw = when {
            !rec.merchant.isNullOrBlank() && !rec.note.isNullOrBlank() -> {
                val notePart = if (isGu) GujaratiTranslator.translateToGujarati(rec.note) else rec.note
                "${rec.merchant} ($notePart)"
            }
            !rec.note.isNullOrBlank() -> {
                if (isGu) GujaratiTranslator.translateToGujarati(rec.note) else rec.note
            }
            !rec.merchant.isNullOrBlank() -> {
                if (isGu && isManual) GujaratiTranslator.translateToGujarati(rec.merchant) else rec.merchant
            }
            else -> "—"
        }
        return raw.replace("\n", " ").replace("\r", " ").replace(Regex("\\s+"), " ").trim()
    }
}
