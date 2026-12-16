package com.example.unified_hub.data

import android.content.ContentValues
import android.content.Context
import android.database.sqlite.SQLiteDatabase
import android.database.sqlite.SQLiteOpenHelper
import com.example.unified_hub.parser.ParsedTransaction
import java.util.Calendar

data class WidgetSummaryData(
    val totalBalance: Double,
    val todayExpense: Double,
    val todayIncome: Double,
    val todayCount: Int,
    val monthExpense: Double,
    val monthIncome: Double,
    val recentTransactions: List<StatementRecord>
)

data class NativeCategory(
    val id: Long,
    val name: String,
    val icon: String,
    val color: String,
    val type: String,
    val sortOrder: Int
)

data class StatementRecord(
    val id: Long,
    val amount: Double,
    val type: String, // "debit" or "credit"
    val categoryName: String,
    val accountName: String,
    val merchant: String?,
    val note: String?,
    val datetime: Long,
    val status: String,
    val rawSms: String = ""
)

class AppDatabaseHelper(private val context: Context) : SQLiteOpenHelper(context, DATABASE_NAME, null, DATABASE_VERSION) {

    companion object {
        const val DATABASE_NAME = "hisaab_tracker.db"
        const val DATABASE_VERSION = 2

        // Table Accounts
        const val TABLE_ACCOUNTS = "accounts"
        const val COL_ACCOUNT_ID = "id"
        const val COL_ACCOUNT_NAME = "name"
        const val COL_ACCOUNT_SENDER_IDS = "sender_ids"
        const val COL_ACCOUNT_ICON = "icon"
        const val COL_ACCOUNT_OPENING_BALANCE = "opening_balance"

        // Table Categories
        const val TABLE_CATEGORIES = "categories"
        const val COL_CATEGORY_ID = "id"
        const val COL_CATEGORY_NAME = "name"
        const val COL_CATEGORY_ICON = "icon"
        const val COL_CATEGORY_COLOR = "color"
        const val COL_CATEGORY_TYPE = "type" // "expense" or "income"
        const val COL_CATEGORY_SORT_ORDER = "sort_order"
        const val COL_CATEGORY_IS_HIDDEN = "is_hidden"

        // Table Records
        const val TABLE_RECORDS = "records"
        const val COL_RECORD_ID = "id"
        const val COL_RECORD_AMOUNT = "amount"
        const val COL_RECORD_TYPE = "type" // "debit" or "credit"
        const val COL_RECORD_CATEGORY_ID = "category_id"
        const val COL_RECORD_ACCOUNT_ID = "account_id"
        const val COL_RECORD_MERCHANT = "merchant"
        const val COL_RECORD_NOTE = "note"
        const val COL_RECORD_DATETIME = "datetime"
        const val COL_RECORD_RAW_SMS = "raw_sms"
        const val COL_RECORD_STATUS = "status" // "pending", "done", "unparsed"
        const val COL_RECORD_PARSE_CONFIDENCE = "parse_confidence"

        // Table Merchant Category Map
        const val TABLE_MERCHANT_MAP = "merchant_category_map"
        const val COL_MAP_MERCHANT_KEY = "merchant_key"
        const val COL_MAP_CATEGORY_ID = "category_id"
        const val COL_MAP_USE_COUNT = "use_count"

        @Volatile
        private var instance: AppDatabaseHelper? = null

        fun getInstance(context: Context): AppDatabaseHelper {
            return instance ?: synchronized(this) {
                instance ?: AppDatabaseHelper(context.applicationContext).also { instance = it }
            }
        }
    }

    override fun onConfigure(db: SQLiteDatabase) {
        super.onConfigure(db)
        db.enableWriteAheadLogging()
    }

    override fun onCreate(db: SQLiteDatabase) {
        val createAccounts = """
            CREATE TABLE $TABLE_ACCOUNTS (
                $COL_ACCOUNT_ID INTEGER PRIMARY KEY AUTOINCREMENT,
                $COL_ACCOUNT_NAME TEXT NOT NULL,
                $COL_ACCOUNT_SENDER_IDS TEXT,
                $COL_ACCOUNT_ICON TEXT,
                $COL_ACCOUNT_OPENING_BALANCE REAL DEFAULT 0.0
            );
        """.trimIndent()

        val createCategories = """
            CREATE TABLE $TABLE_CATEGORIES (
                $COL_CATEGORY_ID INTEGER PRIMARY KEY AUTOINCREMENT,
                $COL_CATEGORY_NAME TEXT NOT NULL,
                $COL_CATEGORY_ICON TEXT NOT NULL,
                $COL_CATEGORY_COLOR TEXT NOT NULL,
                $COL_CATEGORY_TYPE TEXT NOT NULL,
                $COL_CATEGORY_SORT_ORDER INTEGER NOT NULL,
                $COL_CATEGORY_IS_HIDDEN INTEGER DEFAULT 0
            );
        """.trimIndent()

        val createRecords = """
            CREATE TABLE $TABLE_RECORDS (
                $COL_RECORD_ID INTEGER PRIMARY KEY AUTOINCREMENT,
                $COL_RECORD_AMOUNT REAL NOT NULL,
                $COL_RECORD_TYPE TEXT NOT NULL,
                $COL_RECORD_CATEGORY_ID INTEGER,
                $COL_RECORD_ACCOUNT_ID INTEGER,
                $COL_RECORD_MERCHANT TEXT,
                $COL_RECORD_NOTE TEXT,
                $COL_RECORD_DATETIME INTEGER NOT NULL,
                $COL_RECORD_RAW_SMS TEXT NOT NULL,
                $COL_RECORD_STATUS TEXT NOT NULL,
                $COL_RECORD_PARSE_CONFIDENCE REAL DEFAULT 0.0,
                FOREIGN KEY ($COL_RECORD_CATEGORY_ID) REFERENCES $TABLE_CATEGORIES($COL_CATEGORY_ID),
                FOREIGN KEY ($COL_RECORD_ACCOUNT_ID) REFERENCES $TABLE_ACCOUNTS($COL_ACCOUNT_ID)
            );
        """.trimIndent()

        val createMerchantMap = """
            CREATE TABLE $TABLE_MERCHANT_MAP (
                $COL_MAP_MERCHANT_KEY TEXT PRIMARY KEY,
                $COL_MAP_CATEGORY_ID INTEGER NOT NULL,
                $COL_MAP_USE_COUNT INTEGER DEFAULT 1,
                FOREIGN KEY ($COL_MAP_CATEGORY_ID) REFERENCES $TABLE_CATEGORIES($COL_CATEGORY_ID)
            );
        """.trimIndent()

        db.execSQL(createAccounts)
        db.execSQL(createCategories)
        db.execSQL(createRecords)
        db.execSQL(createMerchantMap)

        // Seed default categories
        seedDefaultCategories(db)

        // Seed default account
        val initialAccount = ContentValues().apply {
            put(COL_ACCOUNT_NAME, "Primary Account")
            put(COL_ACCOUNT_SENDER_IDS, "")
            put(COL_ACCOUNT_ICON, "account_balance")
            put(COL_ACCOUNT_OPENING_BALANCE, 0.0)
        }
        db.insert(TABLE_ACCOUNTS, null, initialAccount)
    }

    override fun onUpgrade(db: SQLiteDatabase, oldVersion: Int, newVersion: Int) {
        if (oldVersion < 2) {
            // Convert legacy SMS-parsed records stored in rupees into integer paise.
            db.execSQL(
                """
                UPDATE $TABLE_RECORDS
                SET $COL_RECORD_AMOUNT = CAST(ROUND($COL_RECORD_AMOUNT * 100.0) AS INTEGER)
                WHERE $COL_RECORD_RAW_SMS NOT IN ('Manual entry', 'Manual transfer')
                  AND $COL_RECORD_RAW_SMS NOT LIKE 'Imported from %'
                """.trimIndent()
            )
        }
    }

    private fun seedDefaultCategories(db: SQLiteDatabase) {
        db.beginTransaction()
        try {
            for (cat in SeedData.expenseCategories) {
                val cv = ContentValues().apply {
                    put(COL_CATEGORY_NAME, cat.name)
                    put(COL_CATEGORY_ICON, cat.icon)
                    put(COL_CATEGORY_COLOR, cat.color)
                    put(COL_CATEGORY_TYPE, cat.type)
                    put(COL_CATEGORY_SORT_ORDER, cat.sortOrder)
                    put(COL_CATEGORY_IS_HIDDEN, 0)
                }
                db.insert(TABLE_CATEGORIES, null, cv)
            }

            for (cat in SeedData.incomeCategories) {
                val cv = ContentValues().apply {
                    put(COL_CATEGORY_NAME, cat.name)
                    put(COL_CATEGORY_ICON, cat.icon)
                    put(COL_CATEGORY_COLOR, cat.color)
                    put(COL_CATEGORY_TYPE, cat.type)
                    put(COL_CATEGORY_SORT_ORDER, cat.sortOrder)
                    put(COL_CATEGORY_IS_HIDDEN, 0)
                }
                db.insert(TABLE_CATEGORIES, null, cv)
            }
            db.setTransactionSuccessful()
        } finally {
            db.endTransaction()
        }
    }

    /**
     * Resolves or maps an account given the sender ID and/or account last 4 digits.
     */
    fun findOrCreateAccount(senderId: String, bankName: String, accountLast4: String?): Long {
        val db = writableDatabase
        val identifier = if (!accountLast4.isNullOrBlank()) "$bankName ($accountLast4)" else bankName

        // Search for existing account with matching name or sender_ids
        val cursor = db.rawQuery(
            "SELECT $COL_ACCOUNT_ID FROM $TABLE_ACCOUNTS WHERE $COL_ACCOUNT_NAME LIKE ? OR $COL_ACCOUNT_SENDER_IDS LIKE ? LIMIT 1",
            arrayOf("%$bankName%", "%$senderId%")
        )
        cursor.use {
            if (it.moveToFirst()) {
                return it.getLong(0)
            }
        }

        // If not found, create a new account for this bank
        val cv = ContentValues().apply {
            put(COL_ACCOUNT_NAME, identifier)
            put(COL_ACCOUNT_SENDER_IDS, senderId)
            put(COL_ACCOUNT_ICON, "account_balance")
            put(COL_ACCOUNT_OPENING_BALANCE, 0.0)
        }
        return db.insert(TABLE_ACCOUNTS, null, cv)
    }

    /**
     * Suggests a category ID if the merchant/VPA has a prior entry in merchant_category_map.
     */
    fun findSuggestedCategory(merchant: String?): Long? {
        if (merchant.isNullOrBlank()) return null
        val normalized = merchant.trim().lowercase()
        val db = readableDatabase
        val cursor = db.rawQuery(
            "SELECT $COL_MAP_CATEGORY_ID FROM $TABLE_MERCHANT_MAP WHERE LOWER($COL_MAP_MERCHANT_KEY) = ? ORDER BY $COL_MAP_USE_COUNT DESC LIMIT 1",
            arrayOf(normalized)
        )
        cursor.use {
            if (it.moveToFirst()) {
                return it.getLong(0)
            }
        }
        return null
    }

    /**
     * Saves a newly arrived SMS transaction immediately with status = "pending" (or "unparsed").
     * Returns the inserted record ID.
     */
    fun saveSmsTransaction(parsed: ParsedTransaction, senderId: String): Long {
        val db = writableDatabase
        val bankName = parsed.bankName ?: "Bank"
        val accountId = findOrCreateAccount(senderId, bankName, parsed.accountLast4)
        val suggestedCategoryId = findSuggestedCategory(parsed.merchant)

        val status = if (parsed.isParsedSuccessfully) "pending" else "unparsed"

        val amountPaise = kotlin.math.round(parsed.amount * 100.0).toLong()
        val values = ContentValues().apply {
            put(COL_RECORD_AMOUNT, amountPaise)
            put(COL_RECORD_TYPE, parsed.type)
            if (suggestedCategoryId != null) {
                put(COL_RECORD_CATEGORY_ID, suggestedCategoryId)
            } else {
                putNull(COL_RECORD_CATEGORY_ID)
            }
            put(COL_RECORD_ACCOUNT_ID, accountId)
            put(COL_RECORD_MERCHANT, parsed.merchant)
            putNull(COL_RECORD_NOTE)
            put(COL_RECORD_DATETIME, parsed.timestamp)
            put(COL_RECORD_RAW_SMS, parsed.rawSms)
            put(COL_RECORD_STATUS, status)
            put(COL_RECORD_PARSE_CONFIDENCE, parsed.parseConfidence)
        }

        val id = db.insert(TABLE_RECORDS, null, values)
        try {
            com.example.unified_hub.widget.HisaabWidgetProvider.updateAllWidgets(context)
        } catch (_: Exception) {}
        return id
    }

    /**
     * Checks if a transaction record has already been finalized by the user.
     */
    fun isRecordDone(recordId: Long): Boolean {
        val db = readableDatabase
        val cursor = db.rawQuery(
            "SELECT $COL_RECORD_STATUS FROM $TABLE_RECORDS WHERE $COL_RECORD_ID = ? LIMIT 1",
            arrayOf(recordId.toString())
        )
        cursor.use {
            if (it.moveToFirst()) {
                val status = it.getString(0)
                return status.equals("done", ignoreCase = true)
            }
        }
        return false
    }

    /**
     * Checks if a transaction record already exists matching the raw SMS, RRN/ref number,
     * or identical amount + type within 2 minutes (when no distinct RRN is present).
     */
    fun recordExists(
        rawSms: String,
        amount: Double,
        timestamp: Long,
        type: String? = null,
        refNumber: String? = null
    ): Boolean {
        val db = readableDatabase

        // 1. Exact raw SMS check
        val cursor1 = db.rawQuery(
            "SELECT $COL_RECORD_ID FROM $TABLE_RECORDS WHERE $COL_RECORD_RAW_SMS = ? LIMIT 1",
            arrayOf(rawSms)
        )
        cursor1.use {
            if (it.moveToFirst()) return true
        }

        // 2. Distinct RRN / UPI ref check
        if (!refNumber.isNullOrBlank() && refNumber.length >= 6) {
            val cursorRef = db.rawQuery(
                "SELECT $COL_RECORD_ID FROM $TABLE_RECORDS WHERE $COL_RECORD_RAW_SMS LIKE ? LIMIT 1",
                arrayOf("%$refNumber%")
            )
            cursorRef.use {
                if (it.moveToFirst()) return true
            }
            // Different RRN means it is a distinct transaction even if amount & timestamp match
            return false
        }

        // 3. Amount + same type + timestamp proximity check (within 2 minutes)
        if (amount > 0.0) {
            val amountPaise = kotlin.math.round(amount * 100.0).toLong()
            val twoMin = 2 * 60 * 1000L
            val cursor2 = if (!type.isNullOrBlank()) {
                db.rawQuery(
                    "SELECT $COL_RECORD_ID FROM $TABLE_RECORDS WHERE ABS($COL_RECORD_AMOUNT - ?) <= 1 AND LOWER($COL_RECORD_TYPE) = LOWER(?) AND ABS($COL_RECORD_DATETIME - ?) < ? LIMIT 1",
                    arrayOf(amountPaise.toString(), type, timestamp.toString(), twoMin.toString())
                )
            } else {
                db.rawQuery(
                    "SELECT $COL_RECORD_ID FROM $TABLE_RECORDS WHERE ABS($COL_RECORD_AMOUNT - ?) <= 1 AND ABS($COL_RECORD_DATETIME - ?) < ? LIMIT 1",
                    arrayOf(amountPaise.toString(), timestamp.toString(), twoMin.toString())
                )
            }
            cursor2.use {
                if (it.moveToFirst()) return true
            }
        }

        return false
    }

    /**
     * Scans today's SMS inbox for potential transactions and inserts any that are missing.
     */
    fun scanTodaySms(context: Context): Map<String, Any> {
        com.example.unified_hub.parser.RuleRepository.initFromContext(context)

        val calendar = java.util.Calendar.getInstance().apply {
            set(java.util.Calendar.HOUR_OF_DAY, 0)
            set(java.util.Calendar.MINUTE, 0)
            set(java.util.Calendar.SECOND, 0)
            set(java.util.Calendar.MILLISECOND, 0)
        }
        val startOfToday = calendar.timeInMillis

        var scannedCount = 0
        var addedCount = 0
        var skippedCount = 0

        val contentResolver = context.contentResolver
        val uri = android.net.Uri.parse("content://sms/inbox")
        val projection = arrayOf("_id", "address", "body", "date")
        val selection = "date >= ?"
        val selectionArgs = arrayOf(startOfToday.toString())
        val sortOrder = "date DESC"

        try {
            val cursor = contentResolver.query(uri, projection, selection, selectionArgs, sortOrder)
            cursor?.use {
                val addressIdx = it.getColumnIndex("address")
                val bodyIdx = it.getColumnIndex("body")
                val dateIdx = it.getColumnIndex("date")

                while (it.moveToNext()) {
                    val address = if (addressIdx != -1) it.getString(addressIdx) ?: "" else ""
                    val body = if (bodyIdx != -1) it.getString(bodyIdx) ?: "" else ""
                    val date = if (dateIdx != -1) it.getLong(dateIdx) else System.currentTimeMillis()

                    if (body.isBlank()) continue

                    // Check if potential transaction
                    if (com.example.unified_hub.parser.SmsParser.isPotentialTransaction(address, body)) {
                        scannedCount++
                        val parsed = com.example.unified_hub.parser.SmsParser.parse(address, body, date)

                        if (parsed.amount > 0.0) {
                            if (recordExists(body, parsed.amount, date)) {
                                skippedCount++
                            } else {
                                saveSmsTransaction(parsed, address)
                                addedCount++
                            }
                        }
                    }
                }
            }
        } catch (e: Exception) {
            android.util.Log.e("AppDatabaseHelper", "Error scanning today's SMS", e)
        }

        return mapOf(
            "scanned" to scannedCount,
            "added" to addedCount,
            "skipped" to skippedCount
        )
    }

    /**
     * Finalizes a record when category is chosen (status = "done") and updates merchant_category_map.
     */
    fun finalizeRecord(recordId: Long, categoryId: Long, note: String?, merchant: String?) {
        val db = writableDatabase
        db.beginTransaction()
        try {
            val values = ContentValues().apply {
                put(COL_RECORD_CATEGORY_ID, categoryId)
                if (!note.isNullOrBlank()) {
                    put(COL_RECORD_NOTE, note)
                }
                put(COL_RECORD_STATUS, "done")
            }
            db.update(TABLE_RECORDS, values, "$COL_RECORD_ID = ?", arrayOf(recordId.toString()))

            // Update merchant category map
            if (!merchant.isNullOrBlank()) {
                val normalized = merchant.trim().lowercase()
                db.execSQL(
                    """
                    INSERT INTO $TABLE_MERCHANT_MAP ($COL_MAP_MERCHANT_KEY, $COL_MAP_CATEGORY_ID, $COL_MAP_USE_COUNT)
                    VALUES (?, ?, 1)
                    ON CONFLICT($COL_MAP_MERCHANT_KEY) DO UPDATE SET
                        $COL_MAP_CATEGORY_ID = excluded.$COL_MAP_CATEGORY_ID,
                        $COL_MAP_USE_COUNT = $COL_MAP_USE_COUNT + 1;
                    """.trimIndent(),
                    arrayOf<Any>(normalized, categoryId)
                )
            }
            db.setTransactionSuccessful()
        } finally {
            db.endTransaction()
        }
        try {
            com.example.unified_hub.widget.HisaabWidgetProvider.updateAllWidgets(context)
        } catch (_: Exception) {}
    }

    /**
     * Retrieves all unhidden categories matching the given type ("expense" or "income").
     */
    fun getCategoriesForType(type: String): List<NativeCategory> {
        val db = readableDatabase
        val list = mutableListOf<NativeCategory>()
        val cursor = db.rawQuery(
            "SELECT $COL_CATEGORY_ID, $COL_CATEGORY_NAME, $COL_CATEGORY_ICON, $COL_CATEGORY_COLOR, $COL_CATEGORY_TYPE, $COL_CATEGORY_SORT_ORDER FROM $TABLE_CATEGORIES WHERE $COL_CATEGORY_TYPE = ? AND $COL_CATEGORY_IS_HIDDEN = 0 ORDER BY $COL_CATEGORY_SORT_ORDER ASC, $COL_CATEGORY_NAME ASC",
            arrayOf(type)
        )
        cursor.use {
            while (it.moveToNext()) {
                list.add(
                    NativeCategory(
                        id = it.getLong(0),
                        name = it.getString(1),
                        icon = it.getString(2),
                        color = it.getString(3),
                        type = it.getString(4),
                        sortOrder = it.getInt(5)
                    )
                )
            }
        }
        return list
    }

    /**
     * Retrieves top 8 categories (most frequently used, then recent) for the overlay chips.
     */
    fun getTop8CategoriesForType(type: String): List<NativeCategory> {
        val db = readableDatabase
        val topIds = LinkedHashSet<Long>()

        // 1. Most frequently used categories for this type
        val freqCursor = db.rawQuery(
            """
            SELECT c.$COL_CATEGORY_ID, COUNT(r.$COL_RECORD_ID) as cnt
            FROM $TABLE_CATEGORIES c
            LEFT JOIN $TABLE_RECORDS r ON c.$COL_CATEGORY_ID = r.$COL_RECORD_CATEGORY_ID
            WHERE c.$COL_CATEGORY_TYPE = ? AND c.$COL_CATEGORY_IS_HIDDEN = 0
            GROUP BY c.$COL_CATEGORY_ID
            ORDER BY cnt DESC, MAX(r.$COL_RECORD_DATETIME) DESC
            LIMIT 8
            """.trimIndent(),
            arrayOf(type)
        )
        freqCursor.use {
            while (it.moveToNext()) {
                topIds.add(it.getLong(0))
            }
        }

        val allCategories = getCategoriesForType(type)
        val categoryMap = allCategories.associateBy { it.id }

        val result = mutableListOf<NativeCategory>()
        for (id in topIds) {
            categoryMap[id]?.let { result.add(it) }
        }

        // Fill remaining slots up to 8 if needed
        for (cat in allCategories) {
            if (result.size >= 8) break
            if (!topIds.contains(cat.id)) {
                result.add(cat)
            }
        }

        return result
    }

    /**
     * Retrieves all records within a given timestamp range (e.g. today) joined with category and account.
     */
    fun getRecordsForRange(startTimestamp: Long, endTimestamp: Long): List<StatementRecord> {
        val db = readableDatabase
        val list = mutableListOf<StatementRecord>()
        val query = """
            SELECT r.$COL_RECORD_ID, r.$COL_RECORD_AMOUNT, r.$COL_RECORD_TYPE,
                   COALESCE(c.$COL_CATEGORY_NAME, 'Uncategorized') as cat_name,
                   COALESCE(a.$COL_ACCOUNT_NAME, 'Bank Account') as acc_name,
                   r.$COL_RECORD_MERCHANT, r.$COL_RECORD_NOTE, r.$COL_RECORD_DATETIME, r.$COL_RECORD_STATUS,
                   COALESCE(r.$COL_RECORD_RAW_SMS, '')
            FROM $TABLE_RECORDS r
            LEFT JOIN $TABLE_CATEGORIES c ON r.$COL_RECORD_CATEGORY_ID = c.$COL_CATEGORY_ID
            LEFT JOIN $TABLE_ACCOUNTS a ON r.$COL_RECORD_ACCOUNT_ID = a.$COL_ACCOUNT_ID
            WHERE r.$COL_RECORD_DATETIME >= ? AND r.$COL_RECORD_DATETIME <= ?
            ORDER BY r.$COL_RECORD_DATETIME ASC
        """.trimIndent()

        val cursor = db.rawQuery(query, arrayOf(startTimestamp.toString(), endTimestamp.toString()))
        cursor.use {
            while (it.moveToNext()) {
                list.add(
                    StatementRecord(
                        id = it.getLong(0),
                        amount = it.getLong(1) / 100.0,
                        type = it.getString(2),
                        categoryName = it.getString(3),
                        accountName = it.getString(4),
                        merchant = it.getString(5),
                        note = it.getString(6),
                        datetime = it.getLong(7),
                        status = it.getString(8),
                        rawSms = it.getString(9) ?: ""
                    )
                )
            }
        }
        return list
    }

    /**
     * Retrieves aggregated stats and top recent transactions for home screen widgets.
     */
    fun getWidgetSummaryData(): WidgetSummaryData {
        val db = readableDatabase

        // 1. Total Balance = sum(opening_balance) + total credits - total debits
        var openingTotal = 0.0
        val accCursor = db.rawQuery("SELECT SUM($COL_ACCOUNT_OPENING_BALANCE) FROM $TABLE_ACCOUNTS", null)
        accCursor.use {
            if (it.moveToFirst() && !it.isNull(0)) {
                openingTotal = it.getLong(0) / 100.0
            }
        }

        var totalCredit = 0.0
        var totalDebit = 0.0
        val recCursor = db.rawQuery("SELECT $COL_RECORD_TYPE, SUM($COL_RECORD_AMOUNT) FROM $TABLE_RECORDS GROUP BY $COL_RECORD_TYPE", null)
        recCursor.use {
            while (it.moveToNext()) {
                val type = it.getString(0) ?: ""
                val sum = it.getLong(1) / 100.0
                if (type.equals("credit", ignoreCase = true)) {
                    totalCredit = sum
                } else if (type.equals("debit", ignoreCase = true)) {
                    totalDebit = sum
                }
            }
        }
        val totalBalance = openingTotal + totalCredit - totalDebit

        // 2. Today's stats
        val calToday = Calendar.getInstance().apply {
            set(Calendar.HOUR_OF_DAY, 0)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }
        val startOfDay = calToday.timeInMillis
        val endOfDay = System.currentTimeMillis()

        var todayExpense = 0.0
        var todayIncome = 0.0
        var todayCount = 0
        val todayCursor = db.rawQuery(
            "SELECT $COL_RECORD_TYPE, $COL_RECORD_AMOUNT FROM $TABLE_RECORDS WHERE $COL_RECORD_DATETIME >= ? AND $COL_RECORD_DATETIME <= ?",
            arrayOf(startOfDay.toString(), endOfDay.toString())
        )
        todayCursor.use {
            while (it.moveToNext()) {
                todayCount++
                val type = it.getString(0) ?: ""
                val amt = it.getLong(1) / 100.0
                if (type.equals("debit", ignoreCase = true)) {
                    todayExpense += amt
                } else if (type.equals("credit", ignoreCase = true)) {
                    todayIncome += amt
                }
            }
        }

        // 3. Month's stats
        val calMonth = Calendar.getInstance().apply {
            set(Calendar.DAY_OF_MONTH, 1)
            set(Calendar.HOUR_OF_DAY, 0)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }
        val startOfMonth = calMonth.timeInMillis
        var monthExpense = 0.0
        var monthIncome = 0.0
        val monthCursor = db.rawQuery(
            "SELECT $COL_RECORD_TYPE, SUM($COL_RECORD_AMOUNT) FROM $TABLE_RECORDS WHERE $COL_RECORD_DATETIME >= ? GROUP BY $COL_RECORD_TYPE",
            arrayOf(startOfMonth.toString())
        )
        monthCursor.use {
            while (it.moveToNext()) {
                val type = it.getString(0) ?: ""
                val sum = it.getLong(1) / 100.0
                if (type.equals("debit", ignoreCase = true)) {
                    monthExpense = sum
                } else if (type.equals("credit", ignoreCase = true)) {
                    monthIncome = sum
                }
            }
        }

        // 4. Recent transactions (top 4)
        val recentList = mutableListOf<StatementRecord>()
        val recentQuery = """
            SELECT r.$COL_RECORD_ID, r.$COL_RECORD_AMOUNT, r.$COL_RECORD_TYPE,
                   COALESCE(c.$COL_CATEGORY_NAME, 'General') as cat_name,
                   COALESCE(a.$COL_ACCOUNT_NAME, 'Bank') as acc_name,
                   r.$COL_RECORD_MERCHANT, r.$COL_RECORD_NOTE, r.$COL_RECORD_DATETIME, r.$COL_RECORD_STATUS
            FROM $TABLE_RECORDS r
            LEFT JOIN $TABLE_CATEGORIES c ON r.$COL_RECORD_CATEGORY_ID = c.$COL_CATEGORY_ID
            LEFT JOIN $TABLE_ACCOUNTS a ON r.$COL_RECORD_ACCOUNT_ID = a.$COL_ACCOUNT_ID
            ORDER BY r.$COL_RECORD_DATETIME DESC
            LIMIT 4
        """.trimIndent()
        val recentCursor = db.rawQuery(recentQuery, null)
        recentCursor.use {
            while (it.moveToNext()) {
                recentList.add(
                    StatementRecord(
                        id = it.getLong(0),
                        amount = it.getLong(1) / 100.0,
                        type = it.getString(2),
                        categoryName = it.getString(3),
                        accountName = it.getString(4),
                        merchant = it.getString(5),
                        note = it.getString(6),
                        datetime = it.getLong(7),
                        status = it.getString(8)
                    )
                )
            }
        }

        return WidgetSummaryData(
            totalBalance = totalBalance,
            todayExpense = todayExpense,
            todayIncome = todayIncome,
            todayCount = todayCount,
            monthExpense = monthExpense,
            monthIncome = monthIncome,
            recentTransactions = recentList
        )
    }
}
