package com.example.unified_hub.parser

import android.util.Log

object SmsParser {
    private const val TAG = "SmsParser"

    /**
     * Checks if the message looks like a transactional bank/UPI SMS.
     * Returns true if it should be processed, false if OTP/promo or non-transactional.
     */
    fun isPotentialTransaction(senderId: String, body: String): Boolean {
        val lowerBody = body.lowercase()
        val filters = RuleRepository.getFilterRules()

        // 1. Ignore if contains any ignore keyword (OTP, promo, etc.)
        for (ignoreWord in filters.ignoreKeywords) {
            if (lowerBody.contains(ignoreWord)) {
                return false
            }
        }

        // 2. Semantic intent gate: reject loan offers, promos, failed txns, and balance-only SMS
        val semantic = SmsSemanticLearner.analyze(null, senderId, body)
        if (!semantic.isRealTransaction) {
            return false
        }

        // 3. Must contain at least one debit or credit keyword
        val hasDebit = filters.debitKeywords.any { lowerBody.contains(it) } ||
                lowerBody.contains("sent") ||
                lowerBody.contains("debited") ||
                lowerBody.contains("paid") ||
                lowerBody.contains("spent") ||
                lowerBody.contains("withdrawn")

        val hasCredit = filters.creditKeywords.any { lowerBody.contains(it) } ||
                lowerBody.contains("credited") ||
                lowerBody.contains("refund") ||
                lowerBody.contains("received") ||
                lowerBody.contains("deposited") ||
                lowerBody.contains("cashback")

        if (!hasDebit && !hasCredit) {
            return false
        }

        // 3. Must contain currency indicator or numbers resembling an amount
        val hasCurrencyOrAmount = lowerBody.contains("rs") ||
                lowerBody.contains("inr") ||
                lowerBody.contains("₹") ||
                Regex("""[0-9]+(?:\.[0-9]{1,2})?""").containsMatchIn(body)

        return hasCurrencyOrAmount
    }

    /**
     * Parses an SMS message into a structured ParsedTransaction.
     */
    fun parse(senderId: String, body: String, timestamp: Long): ParsedTransaction {
        if (!isPotentialTransaction(senderId, body)) {
            return ParsedTransaction(
                amount = 0.0,
                type = "debit",
                accountLast4 = null,
                merchant = null,
                refNumber = null,
                bankName = extractBankName(senderId, body),
                parseConfidence = 0.0,
                rawSms = body,
                timestamp = timestamp,
                isParsedSuccessfully = false
            )
        }

        val rules = RuleRepository.getPatternsForSender(senderId)

        // Try explicit regex patterns first
        for (rule in rules) {
            val match = rule.regex.find(body)
            if (match != null) {
                try {
                    val rawAmount = match.groups[rule.amountGroup]?.value
                    val amount = parseAmount(rawAmount)

                    if (amount > 0.0) {
                        val accountLast4 = rule.accountGroup?.let { grp ->
                            match.groups[grp]?.value?.trim()?.takeLast(4)
                        } ?: extractAccountLast4(body)

                        var merchant: String? = null
                        for (grp in rule.merchantGroups) {
                            val candidate = match.groups[grp]?.value?.trim()
                            if (!candidate.isNullOrBlank()) {
                                merchant = cleanMerchant(candidate)
                                break
                            }
                        }
                        if (merchant.isNullOrBlank()) {
                            merchant = extractMerchant(body)
                        }

                        val refNumber = rule.refGroup?.let { grp ->
                            match.groups[grp]?.value?.trim()
                        } ?: extractRefNumber(body)

                        return ParsedTransaction(
                            amount = amount,
                            type = rule.type,
                            accountLast4 = accountLast4,
                            merchant = merchant,
                            refNumber = refNumber,
                            bankName = extractBankName(senderId, body),
                            parseConfidence = 0.95,
                            rawSms = body,
                            timestamp = timestamp,
                            isParsedSuccessfully = true
                        )
                    }
                } catch (e: Exception) {
                    Log.w(TAG, "Rule match error: ${rule.name}", e)
                }
            }
        }

        // Comprehensive universal fallback extraction
        val fallback = tryUniversalExtraction(senderId, body, timestamp)
        if (fallback != null) {
            return fallback
        }

        val inferredType = if (body.lowercase().contains("credited") || body.lowercase().contains("refund")) "credit" else "debit"
        return ParsedTransaction(
            amount = 0.0,
            type = inferredType,
            accountLast4 = null,
            merchant = null,
            refNumber = null,
            bankName = extractBankName(senderId, body),
            parseConfidence = 0.0,
            rawSms = body,
            timestamp = timestamp,
            isParsedSuccessfully = false
        )
    }

    private fun tryUniversalExtraction(senderId: String, body: String, timestamp: Long): ParsedTransaction? {
        val lower = body.lowercase()

        // 1. Determine Type
        val isCredit = lower.contains("credited") ||
                lower.contains("refund") ||
                lower.contains("cashback") ||
                lower.contains("deposited") ||
                lower.contains("received") ||
                lower.contains("added") ||
                lower.contains("cr to")

        val isDebit = lower.contains("debited") ||
                lower.contains("spent") ||
                lower.contains("paid") ||
                lower.contains("sent") ||
                lower.contains("withdrawn") ||
                lower.contains("transfer to") ||
                lower.contains("transferred to") ||
                lower.contains("deducted")

        if (!isCredit && !isDebit) return null
        val type = if (isCredit) "credit" else "debit"

        // 2. Extract Transaction Amount (Avoid picking balance amount)
        var amount = 0.0

        // Priority A: Amount tied directly to debit/credit verbs (e.g. Sent Rs.1.00, debited by Rs.500)
        val verbAmountRegex = Regex(
            """(?:sent|debited(?:\s+by|\s+for)?|paid|spent|withdrawn|credited(?:\s+by|\s+to)?|received)\s+(?:Rs\.?|INR|₹)?\s*([0-9,]+(?:\.[0-9]{1,2})?)""",
            RegexOption.IGNORE_CASE
        )
        val verbMatch = verbAmountRegex.find(body)
        if (verbMatch != null) {
            amount = parseAmount(verbMatch.groupValues[1])
        }

        // Priority B: Any currency indicator not preceded by "Avl Bal" / "Bal"
        if (amount <= 0.0) {
            val allAmounts = Regex("""(?:Rs\.?|INR|₹)\s*([0-9,]+(?:\.[0-9]{1,2})?)""", RegexOption.IGNORE_CASE).findAll(body)
            for (match in allAmounts) {
                val startIdx = match.range.first
                val prefix = body.substring((startIdx - 15).coerceAtLeast(0), startIdx).lowercase()
                if (!prefix.contains("bal") && !prefix.contains("avl") && !prefix.contains("limit")) {
                    val candidate = parseAmount(match.groupValues[1])
                    if (candidate > 0.0) {
                        amount = candidate
                        break
                    }
                }
            }
        }

        // Fallback: first amount found
        if (amount <= 0.0) {
            val anyAmount = Regex("""(?:Rs\.?|INR|₹)\s*([0-9,]+(?:\.[0-9]{1,2})?)""", RegexOption.IGNORE_CASE).find(body)
            amount = parseAmount(anyAmount?.groupValues?.get(1))
        }

        if (amount <= 0.0) return null

        // 3. Extract Account Last 4
        val accountLast4 = extractAccountLast4(body)

        // 4. Extract Merchant / Recipient
        val merchant = extractMerchant(body)

        // 5. Extract Ref / RRN
        val refNumber = extractRefNumber(body)

        // 6. Extract Bank Name
        val bankName = extractBankName(senderId, body)

        return ParsedTransaction(
            amount = amount,
            type = type,
            accountLast4 = accountLast4,
            merchant = merchant,
            refNumber = refNumber,
            bankName = bankName,
            parseConfidence = 0.85,
            rawSms = body,
            timestamp = timestamp,
            isParsedSuccessfully = true
        )
    }

    fun extractAccountLast4(body: String): String? {
        val match = Regex("""(?:a\/c|acct|account|card)\s*(?:no\.?)?\s*[:\s]*[xX\*\.]*([0-9]{3,4})""", RegexOption.IGNORE_CASE).find(body)
        return match?.groupValues?.get(1)
    }

    fun extractMerchant(body: String): String? {
        // Check VPA first (e.g. swiggy@icici, 9876543210@paytm)
        val vpaMatch = Regex("""\b([a-zA-Z0-9\.\-_]+@[a-zA-Z0-9]+)\b""").find(body)
        if (vpaMatch != null) {
            return vpaMatch.groupValues[1].trim()
        }

        // Check "to <Recipient Name>" before RRN / Ref / Avl / Bal / Dot
        val toMatch = Regex(
            """(?:to|transfer\s+to|paid\s+to|towards|at)\s+([a-zA-Z][a-zA-Z0-9\s\-_&]+?)(?:\s*\.\s*RRN|\s+RRN|\s+Ref|\s+UPI|\s+Avl|\s+Bal|\s+on\s+[0-9]|\.$|$)""",
            RegexOption.IGNORE_CASE
        ).find(body)

        if (toMatch != null) {
            val candidate = toMatch.groupValues[1].trim()
            if (candidate.isNotEmpty() && !candidate.equals("a/c", ignoreCase = true)) {
                return cleanMerchant(candidate)
            }
        }

        // Check "by / from <Sender Name>" for credit transactions
        val fromMatch = Regex(
            """(?:by|from|transfer\s+from)\s+([a-zA-Z][a-zA-Z0-9\s\-_&]+?)(?:\s*\.\s*RRN|\s+RRN|\s+Ref|\s+UPI|\s+Avl|\s+Bal|\s+on\s+[0-9]|\.$|$)""",
            RegexOption.IGNORE_CASE
        ).find(body)

        if (fromMatch != null) {
            val candidate = fromMatch.groupValues[1].trim()
            if (candidate.isNotEmpty() && !candidate.equals("a/c", ignoreCase = true)) {
                return cleanMerchant(candidate)
            }
        }

        return null
    }

    fun extractRefNumber(body: String): String? {
        val rrnMatch = Regex("""(?:RRN|Ref(?:\s*no\.?)?|UPI\s*Ref(?:\s*no\.?)?|txn\s*id)\s*[:\s]?\s*([0-9a-zA-Z]+)""", RegexOption.IGNORE_CASE).find(body)
        return rrnMatch?.groupValues?.get(1)
    }

    fun extractBankName(senderId: String, body: String = ""): String {
        val combined = (senderId + " " + body).uppercase()
        return when {
            combined.contains("INDIAN BANK") || combined.contains("INDBNK") -> "Indian Bank"
            combined.contains("HDFC") -> "HDFC Bank"
            combined.contains("SBI") -> "State Bank of India"
            combined.contains("ICICI") -> "ICICI Bank"
            combined.contains("AXIS") -> "Axis Bank"
            combined.contains("KOTAK") -> "Kotak Mahindra Bank"
            combined.contains("PNB") -> "Punjab National Bank"
            combined.contains("PAYTM") -> "Paytm Payments Bank"
            combined.contains("BOB") || combined.contains("BARODA") -> "Bank of Baroda"
            combined.contains("CANARA") -> "Canara Bank"
            combined.contains("UNION") -> "Union Bank of India"
            combined.contains("YES") -> "Yes Bank"
            combined.contains("INDUS") -> "IndusInd Bank"
            combined.contains("IDFC") -> "IDFC FIRST Bank"
            else -> "Bank Account"
        }
    }

    private fun parseAmount(raw: String?): Double {
        if (raw.isNullOrBlank()) return 0.0
        val sanitized = raw.replace(",", "").trim()
        val parsed = sanitized.toDoubleOrNull() ?: 0.0
        if (!parsed.isFinite() || parsed <= 0.0 || parsed >= 50000000.0) {
            return 0.0
        }
        return parsed
    }

    private fun cleanMerchant(raw: String): String {
        return raw.replace(Regex("""^(to|at|for|by|from)\s+""", RegexOption.IGNORE_CASE), "")
            .replace(Regex("""\s+on\s+[0-9\-\/]+.*$""", RegexOption.IGNORE_CASE), "")
            .replace(Regex("""[\.\s]+$"""), "")
            .trim()
    }
}
