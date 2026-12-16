package com.example.unified_hub.parser

import android.content.Context
import android.util.Log

data class SemanticSmsAnalysis(
    val isRealTransaction: Boolean,
    val confidenceScore: Double,
    val summary: String,
    val rejectReason: String? = null
)

/**
 * 2-Stage Semantic SMS Understanding & Self-Learning Engine:
 * 1) Reads full SMS text, rejects promotional/loan/offer/failed/reminder messages,
 *    verifies real transaction proof signals, and extracts a clean summary.
 * 2) Learns from user Confirm (Save) vs Dismiss (False popup) actions in SharedPreferences
 *    so repeated false-positive templates are automatically suppressed over time.
 */
object SmsSemanticLearner {
    private const val TAG = "SmsSemanticLearner"
    private const val PREFS_NAME = "hisaab_sms_semantic_learner"

    private val promoLoanKeywords = listOf(
        "loan", "pre-approved", "preapproved", "eligible", "eligibility",
        "avail now", "apply now", "instant cash", "credit limit", "get up to",
        "upto rs", "up to rs", "sanctioned", "disbursal", "kyc", "click here",
        "emi due", "bill due", "minimum due", "statement generated", "due date",
        "offer", "voucher", "spin", "win ", "congratulations", "reward points",
        "otp", "verification code", "do not share", "valid for", "expire",
        "failed", "declined", "unsuccessful", "could not be processed",
        "not completed", "cancelled", "canceled", "rejected", "pending approval",
        "http://", "https://", "bit.ly", "t.ly", "tinyurl"
    )

    private val accountProofRegex = Regex(
        """(?:a\/c|acct|account|card|xx\d{3,4}|x{2,}\d{3,4}|ending\s+\d{4})""",
        RegexOption.IGNORE_CASE
    )

    private val railProofRegex = Regex(
        """(?:upi|utr|rrn|imps|neft|rtgs|vpa|ref\s*no|txn)""",
        RegexOption.IGNORE_CASE
    )

    private val pastTenseVerbRegex = Regex(
        """\b(?:debited|credited|paid|sent|spent|withdrawn|deposited|deducted|transferred|received|purchase)\b""",
        RegexOption.IGNORE_CASE
    )

    private val currencyOrBankProofRegex = Regex(
        """(?:rs\.?|inr|₹|a\/c|acct|account|card|xx\d{3,4}|x{2,}\d{3,4}|upi|utr|rrn|imps|neft|rtgs)""",
        RegexOption.IGNORE_CASE
    )

    /**
     * Real bank/UPI SMS arrive from alphanumeric DLT headers (e.g. AX-SBIUPI, JD-HDFCBK, VM-PAYTM),
     * never from personal 10-digit / +91 mobile numbers.
     */
    fun isPersonalPhoneSender(senderId: String): Boolean {
        val trimmed = senderId.trim()
        if (trimmed.isEmpty()) return true
        if (trimmed.startsWith("+")) return true
        val digitsOnly = trimmed.replace(Regex("""[\s\-\(\)]"""), "")
        if (digitsOnly.length >= 10 && digitsOnly.all { it.isDigit() }) return true
        return false
    }

    fun analyze(context: Context?, senderId: String, body: String): SemanticSmsAnalysis {
        // 0. Reject personal/manual SMS sent from a phone number (e.g. +919876543210)
        if (isPersonalPhoneSender(senderId)) {
            return SemanticSmsAnalysis(
                isRealTransaction = false,
                confidenceScore = 0.0,
                summary = "Ignored personal phone SMS",
                rejectReason = "Sender '$senderId' is a personal phone number, not a bank/UPI header"
            )
        }

        val lower = body.lowercase()

        // 1. Check hard/semantic non-transaction signals (loan offers, promos, OTP, failed txns, due reminders)
        val matchedPromo = promoLoanKeywords.firstOrNull { lower.contains(it) }
        val hasAccountProof = accountProofRegex.containsMatchIn(body)
        val hasRailProof = railProofRegex.containsMatchIn(body)
        val hasPastTenseVerb = pastTenseVerbRegex.containsMatchIn(body)
        val hasCurrencyOrBankProof = currencyOrBankProofRegex.containsMatchIn(body)

        // If any loan/promo/failure keyword is present and it's not a confirmed bank/UPI account movement, reject
        if (matchedPromo != null) {
            val hardReject = matchedPromo in listOf(
                "loan", "pre-approved", "preapproved", "eligible", "eligibility",
                "avail now", "apply now", "instant cash", "credit limit", "get up to",
                "upto rs", "up to rs", "sanctioned", "disbursal", "emi due", "bill due",
                "otp", "verification code", "do not share", "failed", "declined",
                "unsuccessful", "could not be processed", "not completed", "cancelled",
                "canceled", "rejected"
            )
            // Note: bank transaction SMS often include a fraud-reporting URL (https://...) or "click here";
            // only reject URL/promo words when account/UPI proof is absent.
            if (hardReject || (!hasAccountProof && !hasRailProof)) {
                return SemanticSmsAnalysis(
                    isRealTransaction = false,
                    confidenceScore = 0.05,
                    summary = "Filtered non-transaction ($matchedPromo)",
                    rejectReason = "Matched non-transaction intent: $matchedPromo"
                )
            }
        }

        // 2. Balance-only check (e.g. "Available balance in your A/c is Rs 10,000")
        if ((lower.contains("available balance") || lower.contains("avl bal") || lower.contains("clear bal")) &&
            !hasPastTenseVerb
        ) {
            return SemanticSmsAnalysis(
                isRealTransaction = false,
                confidenceScore = 0.10,
                summary = "Balance inquiry SMS",
                rejectReason = "Balance-only message without debit/credit action"
            )
        }

        // 3. Score transaction proof
        var score = 0.35
        if (hasPastTenseVerb) score += 0.25
        if (hasAccountProof) score += 0.20
        if (hasRailProof) score += 0.15

        // 4. Apply self-learned delta from user's past Confirm / Dismiss feedback
        if (context != null) {
            val delta = getLearnedScoreDelta(context, senderId, body)
            score = (score + delta).coerceIn(0.0, 1.0)
            if (isPatternBlockedByLearning(context, senderId, body)) {
                return SemanticSmsAnalysis(
                    isRealTransaction = false,
                    confidenceScore = score,
                    summary = "Suppressed by learned user preference",
                    rejectReason = "User previously dismissed similar messages from $senderId"
                )
            }
        }

        val isReal = score >= 0.60 && hasPastTenseVerb && hasCurrencyOrBankProof
        return SemanticSmsAnalysis(
            isRealTransaction = isReal,
            confidenceScore = score,
            summary = if (isReal) "Verified financial transaction" else "Insufficient transaction proof",
            rejectReason = if (isReal) null else "Low semantic confidence ($score)"
        )
    }

    fun buildSummary(parsed: ParsedTransaction): String {
        val action = if (parsed.type.equals("credit", ignoreCase = true)) "Received" else "Paid"
        val party = parsed.merchant?.takeIf { it.isNotBlank() } ?: parsed.bankName ?: "Account"
        val bank = parsed.bankName ?: "Bank"
        return "$action ₹${"%.2f".format(parsed.amount)} · $party ($bank)"
    }

    fun recordConfirmed(context: Context, senderId: String, rawSms: String) {
        if (rawSms.isBlank()) return
        val sig = buildSignature(senderId, rawSms)
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val pos = prefs.getInt("pos_$sig", 0) + 1
        prefs.edit().putInt("pos_$sig", pos).apply()
        Log.d(TAG, "Learned POSITIVE feedback for [$sig] -> pos=$pos")
    }

    fun recordFalsePositive(context: Context, senderId: String, rawSms: String) {
        if (rawSms.isBlank()) return
        val sig = buildSignature(senderId, rawSms)
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val neg = prefs.getInt("neg_$sig", 0) + 1
        prefs.edit().putInt("neg_$sig", neg).apply()
        Log.d(TAG, "Learned NEGATIVE feedback for [$sig] -> neg=$neg")
    }

    private fun isPatternBlockedByLearning(context: Context, senderId: String, body: String): Boolean {
        val sig = buildSignature(senderId, body)
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val pos = prefs.getInt("pos_$sig", 0)
        val neg = prefs.getInt("neg_$sig", 0)
        return neg >= 2 && neg > pos
    }

    private fun getLearnedScoreDelta(context: Context, senderId: String, body: String): Double {
        val sig = buildSignature(senderId, body)
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val pos = prefs.getInt("pos_$sig", 0)
        val neg = prefs.getInt("neg_$sig", 0)
        return ((pos * 0.08) - (neg * 0.25)).coerceIn(-0.6, 0.2)
    }

    /**
     * Normalizes sender + structural template words (stripping numbers, dates, and IDs)
     * so similar spam/loan/promo templates share one learnable signature.
     */
    private fun buildSignature(senderId: String, body: String): String {
        val cleanSender = senderId.uppercase().replace(Regex("""^[A-Z]{2}-"""), "").take(10)
        val tokens = body.lowercase()
            .replace(Regex("""[0-9]+(?:\.[0-9]+)?"""), "#")
            .replace(Regex("""[^a-z\s]"""), " ")
            .split(Regex("""\s+"""))
            .filter { it.length >= 3 }
            .take(8)
            .joinToString("_")
        return "${cleanSender}__$tokens"
    }
}
