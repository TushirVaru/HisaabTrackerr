package com.example.unified_hub.parser

import org.junit.Assert.*
import org.junit.Before
import org.junit.Test

class SmsParserTest {

    @Before
    fun setUp() {
        val jsonString = """
        {
          "filters": {
            "ignore_keywords": ["otp", "one time password", "verification code", "secret code", "do not share", "promo", "congratulations", "offer", "discount", "apply now", "pre-approved", "loan"],
            "debit_keywords": ["debited", "spent", "paid", "withdrawn", "sent", "transferred to", "purchase", "debit"],
            "credit_keywords": ["credited", "refund", "received", "reversed", "cashback", "deposited", "credit", "added", "recvd", "cr"]
          },
          "senders": [
            {
              "sender_id": "HDFCBK",
              "patterns": [
                {
                  "name": "HDFC_DEBIT_UPI",
                  "type": "debit",
                  "regex": "(?i)(?:Rs\\.?|INR|₹)\\s*([0-9,]+(?:\\.[0-9]{1,2})?)\\s+debited\\s+from\\s+a\\/c\\s*(?:\\.{2,}|xx+|\\*+)?([0-9]{3,4})?\\s+(?:to\\s+VPA\\s+([^\\s]+)|on\\s+[0-9\\-]+(?:\\s+to\\s+([^\\.]+))?).*Ref\\s*no\\.?\\s*([0-9a-zA-Z]+)",
                  "amount_group": 1,
                  "account_group": 2,
                  "merchant_groups": [3, 4],
                  "ref_group": 5
                },
                {
                  "name": "HDFC_CREDIT_UPI",
                  "type": "credit",
                  "regex": "(?i)(?:Rs\\.?|INR|₹)\\s*([0-9,]+(?:\\.[0-9]{1,2})?)\\s+credited\\s+to\\s+a\\/c\\s*(?:\\.{2,}|xx+|\\*+)?([0-9]{3,4})?\\s+(?:by\\s+VPA\\s+([^\\s]+)|(?:from|by)\\s+([^\\.]+?)(?:\\s+on|\\.|$)).*Ref\\s*([0-9a-zA-Z]+)",
                  "amount_group": 1,
                  "account_group": 2,
                  "merchant_groups": [3, 4],
                  "ref_group": 5
                }
              ]
            },
            {
              "sender_id": "SBIINB",
              "patterns": [
                {
                  "name": "SBI_DEBIT",
                  "type": "debit",
                  "regex": "(?i)(?:your\\s+)?a\\/c\\s*(?:\\.{2,}|xx+|\\*+)?([0-9]{3,4})?\\s+debited\\s+by\\s+(?:Rs\\.?|INR|₹)\\s*([0-9,]+(?:\\.[0-9]{1,2})?)\\s+(?:on\\s+[^\\s]+\\s+)?transfer\\s+to\\s+([^\\.]+?)(?:\\s+Ref(?:\\/|\\s*no\\.?)?\\s*([0-9a-zA-Z]+)|\\.|$)",
                  "account_group": 1,
                  "amount_group": 2,
                  "merchant_groups": [3],
                  "ref_group": 4
                }
              ]
            },
            {
              "sender_id": "DEFAULT",
              "patterns": [
                {
                  "name": "GENERIC_DEBIT_2",
                  "type": "debit",
                  "regex": "(?i)(?:Rs\\.?|INR|₹)\\s*([0-9,]+(?:\\.[0-9]{1,2})?)\\s*(?:has\\s+been|is)?\\s*(?:debited|spent|paid|deducted)\\s*(?:from\\s+(?:a\\/c|acct|card)?\\s*(?:\\.{2,}|xx+|\\*+)?([0-9]{3,4})?)?\\s*(?:(?:to|at|for|towards)\\s+([^\\.,\\n]+))?.*Ref\\s*(?:no\\.?)?\\s*:?\\s*([0-9a-zA-Z]+)",
                  "amount_group": 1,
                  "account_group": 2,
                  "merchant_groups": [3],
                  "ref_group": 4
                },
                {
                  "name": "GENERIC_CREDIT_1",
                  "type": "credit",
                  "regex": "(?i)(?:Rs\\.?|INR|₹)\\s*([0-9,]+(?:\\.[0-9]{1,2})?)\\s*(?:has\\s+been|is)?\\s*(?:credited|refunded|deposited|received)\\s*(?:to\\s+(?:a\\/c|acct)?\\s*(?:\\.{2,}|xx+|\\*+)?([0-9]{3,4})?)?\\s*(?:(?:by|from)\\s+([^\\.,\\n]+))?.*Ref\\s*(?:no\\.?)?\\s*:?\\s*([0-9a-zA-Z]+)",
                  "amount_group": 1,
                  "account_group": 2,
                  "merchant_groups": [3],
                  "ref_group": 4
                },
                {
                  "name": "GENERIC_CREDIT_2",
                  "type": "credit",
                  "regex": "(?i)(?:Rs\\.?|INR|₹)\\s*([0-9,]+(?:\\.[0-9]{1,2})?)\\s*(?:has\\s+been|is)?\\s*(?:added|cr|received|credited)\\s*(?:to\\s+(?:a\\/c|acct|wallet)?\\s*(?:\\.{2,}|xx+|\\*+)?([0-9]{3,4})?)?\\s*(?:(?:by|from|into)\\s+([^\\.,\\n]+))?.*Ref\\s*(?:no\\.?)?\\s*:?\\s*([0-9a-zA-Z]+)",
                  "amount_group": 1,
                  "account_group": 2,
                  "merchant_groups": [3],
                  "ref_group": 4
                }
              ]
            }
          ]
        }
        """.trimIndent()
        RuleRepository.loadFromJsonString(jsonString)
    }

    @Test
    fun testHdfcDebitUpiSms() {
        val sender = "VM-HDFCBK"
        val body = "Rs. 1,450.00 debited from a/c **4321 to VPA swiggy@icici on 19-10-24. Ref no 429381729102."
        val timestamp = 1729350000000L

        assertTrue(SmsParser.isPotentialTransaction(sender, body))

        val result = SmsParser.parse(sender, body, timestamp)
        assertTrue(result.isParsedSuccessfully)
        assertEquals(1450.00, result.amount, 0.001)
        assertEquals("debit", result.type)
        assertEquals("4321", result.accountLast4)
        assertEquals("swiggy@icici", result.merchant)
        assertEquals("429381729102", result.refNumber)
        assertEquals("HDFC Bank", result.bankName)
    }

    @Test
    fun testHdfcCreditUpiSms() {
        val sender = "AD-HDFCBK"
        val body = "Rs. 5,000.00 credited to a/c **4321 by VPA rahul@oksbi on 19-10-24. Ref 429381720000."
        val timestamp = 1729350000000L

        assertTrue(SmsParser.isPotentialTransaction(sender, body))

        val result = SmsParser.parse(sender, body, timestamp)
        assertTrue(result.isParsedSuccessfully)
        assertEquals(5000.00, result.amount, 0.001)
        assertEquals("credit", result.type)
        assertEquals("4321", result.accountLast4)
        assertEquals("rahul@oksbi", result.merchant)
        assertEquals("429381720000", result.refNumber)
    }

    @Test
    fun testSbiDebitSms() {
        val sender = "VK-SBIINB"
        val body = "Your a/c **9876 debited by Rs. 350.50 on 18Oct24 transfer to Zepto Grocery Ref 42918274."
        val timestamp = 1729350000000L

        assertTrue(SmsParser.isPotentialTransaction(sender, body))

        val result = SmsParser.parse(sender, body, timestamp)
        assertTrue(result.isParsedSuccessfully)
        assertEquals(350.50, result.amount, 0.001)
        assertEquals("debit", result.type)
        assertEquals("9876", result.accountLast4)
        assertEquals("Zepto Grocery", result.merchant)
        assertEquals("42918274", result.refNumber)
        assertEquals("State Bank of India", result.bankName)
    }

    @Test
    fun testGenericFallbackDebit() {
        val sender = "UNKNOWN"
        val body = "INR 899.00 has been debited from card XX1234 towards NETFLIX. Ref: 9812739182"
        val timestamp = 1729350000000L

        val result = SmsParser.parse(sender, body, timestamp)
        assertTrue(result.isParsedSuccessfully)
        assertEquals(899.00, result.amount, 0.001)
        assertEquals("debit", result.type)
        assertEquals("1234", result.accountLast4)
        assertEquals("NETFLIX", result.merchant)
        assertEquals("9812739182", result.refNumber)
    }

    @Test
    fun testOtpMessageIsIgnored() {
        val sender = "HDFCBK"
        val otpBody = "123456 is your secret OTP for transaction of Rs 500.00 at Swiggy. Do not share with anyone."
        assertFalse(SmsParser.isPotentialTransaction(sender, otpBody))

        val result = SmsParser.parse(sender, otpBody, System.currentTimeMillis())
        assertFalse(result.isParsedSuccessfully)
        assertEquals(0.0, result.parseConfidence, 0.0)
    }

    @Test
    fun testPromoMessageIsIgnored() {
        val sender = "HDFCBK"
        val promoBody = "Congratulations! Get pre-approved personal loan of Rs 5,00,000 at zero processing fee. Apply now!"
        assertFalse(SmsParser.isPotentialTransaction(sender, promoBody))
    }

    /**
     * User's Masked Samples Placeholder:
     * When you paste your real masked SMS in the variables below, this test verifies it.
     */
    @Test
    fun testUserMaskedDebitSample() {
        val userDebitSender = "AX-INDBNK"
        val userDebitSms = "Sent Rs.1.00 from A/c *1794 on 20-10-26 to Varu Chimanbhai Hirabhai.RRN 629351169312.Avl Bal Rs.2161.62.Not you?SMS BLOCK to 9289592895-Indian Bank"

        val result = SmsParser.parse(userDebitSender, userDebitSms, System.currentTimeMillis())
        assertTrue(result.isParsedSuccessfully)
        assertEquals("debit", result.type)
        assertEquals(1.00, result.amount, 0.001)
        assertEquals("1794", result.accountLast4)
        assertEquals("Indian Bank", result.bankName)
        assertEquals("Varu Chimanbhai Hirabhai", result.merchant)
        assertEquals("629351169312", result.refNumber)
    }

    @Test
    fun testUserMaskedCreditSample() {
        val userCreditSender = "HDFCBK"
        // Replace with your real masked sample
        val userCreditSms = "Rs. 1,000.00 credited to a/c **1234 by VPA sender@upi. Ref no 0987654321."

        val result = SmsParser.parse(userCreditSender, userCreditSms, System.currentTimeMillis())
        assertTrue(result.isParsedSuccessfully)
        assertEquals("credit", result.type)
        assertEquals(1000.00, result.amount, 0.01)
    }
}
