package com.example.unified_hub.parser

data class ParsedTransaction(
    val amount: Double,
    val type: String, // "debit" or "credit"
    val accountLast4: String?,
    val merchant: String?,
    val refNumber: String?,
    val bankName: String?,
    val parseConfidence: Double, // 0.0 to 1.0
    val rawSms: String,
    val timestamp: Long,
    val isParsedSuccessfully: Boolean
)
