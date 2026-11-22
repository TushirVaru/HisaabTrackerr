package com.example.unified_hub.parser

import android.content.Context
import org.json.JSONObject
import java.io.InputStream

object RuleRepository {
    private var filterRules: FilterRules? = null
    private var senderRulesMap: MutableMap<String, List<PatternRule>> = mutableMapOf()
    private var defaultPatterns: List<PatternRule> = emptyList()
    private var isInitialized = false

    fun initFromContext(context: Context) {
        if (isInitialized) return
        try {
            val inputStream = context.assets.open("parser_rules.json")
            loadFromInputStream(inputStream)
        } catch (e: Exception) {
            e.printStackTrace()
        }
    }

    fun loadFromJsonString(jsonString: String) {
        val root = JSONObject(jsonString)

        // Parse filters
        val filtersObj = root.optJSONObject("filters")
        val ignoreList = mutableListOf<String>()
        val debitList = mutableListOf<String>()
        val creditList = mutableListOf<String>()

        if (filtersObj != null) {
            val ignoreArr = filtersObj.optJSONArray("ignore_keywords")
            if (ignoreArr != null) {
                for (i in 0 until ignoreArr.length()) ignoreList.add(ignoreArr.getString(i).lowercase())
            }

            val debitArr = filtersObj.optJSONArray("debit_keywords")
            if (debitArr != null) {
                for (i in 0 until debitArr.length()) debitList.add(debitArr.getString(i).lowercase())
            }

            val creditArr = filtersObj.optJSONArray("credit_keywords")
            if (creditArr != null) {
                for (i in 0 until creditArr.length()) creditList.add(creditArr.getString(i).lowercase())
            }
        }
        filterRules = FilterRules(ignoreList, debitList, creditList)

        // Parse senders
        val sendersArr = root.optJSONArray("senders")
        senderRulesMap.clear()
        if (sendersArr != null) {
            for (i in 0 until sendersArr.length()) {
                val senderObj = sendersArr.getJSONObject(i)
                val senderId = senderObj.getString("sender_id").uppercase()
                val patternsArr = senderObj.getJSONArray("patterns")
                val patternsList = mutableListOf<PatternRule>()

                for (j in 0 until patternsArr.length()) {
                    val pObj = patternsArr.getJSONObject(j)
                    val name = pObj.getString("name")
                    val type = pObj.getString("type")
                    val regexPattern = pObj.getString("regex")
                    val amountGroup = pObj.getInt("amount_group")
                    val accountGroup = if (pObj.has("account_group") && !pObj.isNull("account_group")) pObj.getInt("account_group") else null

                    val merchantGroups = mutableListOf<Int>()
                    val mArr = pObj.optJSONArray("merchant_groups")
                    if (mArr != null) {
                        for (k in 0 until mArr.length()) {
                            merchantGroups.add(mArr.getInt(k))
                        }
                    }

                    val refGroup = if (pObj.has("ref_group") && !pObj.isNull("ref_group")) pObj.getInt("ref_group") else null

                    patternsList.add(
                        PatternRule(
                            name = name,
                            type = type,
                            regex = Regex(regexPattern, RegexOption.IGNORE_CASE),
                            amountGroup = amountGroup,
                            accountGroup = accountGroup,
                            merchantGroups = merchantGroups,
                            refGroup = refGroup
                        )
                    )
                }

                if (senderId == "DEFAULT") {
                    defaultPatterns = patternsList
                } else {
                    senderRulesMap[senderId] = patternsList
                }
            }
        }
        isInitialized = true
    }

    fun loadFromInputStream(inputStream: InputStream) {
        val jsonString = inputStream.bufferedReader().use { it.readText() }
        loadFromJsonString(jsonString)
    }

    fun getFilterRules(): FilterRules {
        return filterRules ?: FilterRules(
            ignoreKeywords = listOf("otp", "verification code", "secret code"),
            debitKeywords = listOf("debited", "spent", "paid", "withdrawn"),
            creditKeywords = listOf("credited", "refund", "received")
        )
    }

    fun getPatternsForSender(senderId: String?): List<PatternRule> {
        if (senderId.isNullOrBlank()) return defaultPatterns
        val normalizedSender = senderId.uppercase()

        // Match exact or substring (e.g. "VK-HDFCBK" -> "HDFCBK")
        for ((key, rules) in senderRulesMap) {
            if (normalizedSender.contains(key)) {
                return rules + defaultPatterns
            }
        }

        return defaultPatterns
    }
}
