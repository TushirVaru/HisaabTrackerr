package com.example.unified_hub.parser

data class PatternRule(
    val name: String,
    val type: String, // "debit" or "credit"
    val regex: Regex,
    val amountGroup: Int,
    val accountGroup: Int?,
    val merchantGroups: List<Int>,
    val refGroup: Int?
)

data class SenderRules(
    val senderId: String,
    val patterns: List<PatternRule>
)

data class FilterRules(
    val ignoreKeywords: List<String>,
    val debitKeywords: List<String>,
    val creditKeywords: List<String>
)
