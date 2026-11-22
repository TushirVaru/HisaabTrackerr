package com.example.unified_hub.util

import android.app.AppOpsManager
import android.app.KeyguardManager
import android.app.usage.UsageEvents
import android.app.usage.UsageStatsManager
import android.content.Context
import android.os.Build
import android.os.PowerManager
import android.os.Process
import android.util.Log

data class PreflightResult(
    val canProceed: Boolean,
    val isInteractive: Boolean,
    val isUnlocked: Boolean,
    val foregroundPackage: String?,
    val isPaymentAppForeground: Boolean,
    val failureReason: String? = null
)

object PreflightChecker {

    private const val TAG = "PreflightChecker"

    val KNOWN_PAYMENT_PACKAGES = setOf(
        "com.google.android.apps.nbu.paisa.user", // Google Pay
        "com.phonepe.app",                       // PhonePe
        "net.one97.paytm",                       // Paytm
        "in.org.npci.upiapp",                    // BHIM UPI
        "com.cred.club",                         // CRED
        "com.csam.icici.bank.imobile",           // iMobile Pay (ICICI)
        "com.icicibank.pockets",                 // Pockets ICICI
        "com.sbi.lotusintouch",                  // YONO SBI
        "com.sbi.upi",                           // YONO Lite SBI
        "com.axis.mobile",                       // Axis Mobile
        "com.snapwork.hdfc",                     // HDFC MobileBanking
        "com.hdfcbank.androidquickpay",          // HDFC PayZapp
        "com.msf.kbank.mobile",                  // Kotak Mobile Banking
        "com.bankofbaroda.mconnect",             // bob World
        "com.canarabank.mobility",               // Canara ai1
        "com.fss.indus",                         // IndusMobile
        "com.freecharge.android",                // Freecharge
        "com.mobikwik_new",                      // MobiKwik
        "com.amazon.mShop.android.shopping"      // (Amazon Pay inside Amazon)
    )

    fun hasUsageStatsPermission(context: Context): Boolean {
        val appOps = context.getSystemService(Context.APP_OPS_SERVICE) as? AppOpsManager ?: return false
        val mode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            appOps.unsafeCheckOpNoThrow(
                AppOpsManager.OPSTR_GET_USAGE_STATS,
                Process.myUid(),
                context.packageName
            )
        } else {
            @Suppress("DEPRECATION")
            appOps.checkOpNoThrow(
                AppOpsManager.OPSTR_GET_USAGE_STATS,
                Process.myUid(),
                context.packageName
            )
        }
        return mode == AppOpsManager.MODE_ALLOWED
    }

    fun isPaymentPackage(packageName: String): Boolean {
        if (KNOWN_PAYMENT_PACKAGES.contains(packageName)) return true
        val lower = packageName.lowercase()
        return lower.contains("paytm") ||
                lower.contains("phonepe") ||
                lower.contains(".paisa.") ||
                lower.contains("upiapp") ||
                lower.contains("bhim") ||
                lower.contains("mobilebanking")
    }

    fun getForegroundPackage(context: Context): String? {
        if (!hasUsageStatsPermission(context)) return null
        val usm = context.getSystemService(Context.USAGE_STATS_SERVICE) as? UsageStatsManager ?: return null
        val end = System.currentTimeMillis()
        val start = end - (1000 * 30) // last 30 seconds

        var lastForegroundApp: String? = null
        try {
            val events = usm.queryEvents(start, end)
            val event = UsageEvents.Event()
            while (events.hasNextEvent()) {
                events.getNextEvent(event)
                if (event.eventType == UsageEvents.Event.ACTIVITY_RESUMED) {
                    lastForegroundApp = event.packageName
                }
            }
        } catch (e: Exception) {
            Log.e(TAG, "Error querying usage events", e)
        }
        return lastForegroundApp
    }

    fun check(context: Context): PreflightResult {
        // 1. Screen is interactive (screen ON)
        val powerManager = context.getSystemService(Context.POWER_SERVICE) as? PowerManager
        val isInteractive = powerManager?.isInteractive == true

        if (!isInteractive) {
            return PreflightResult(
                canProceed = false,
                isInteractive = false,
                isUnlocked = false,
                foregroundPackage = null,
                isPaymentAppForeground = false,
                failureReason = "Screen is turned off or non-interactive"
            )
        }

        // 2. Device is unlocked
        val keyguardManager = context.getSystemService(Context.KEYGUARD_SERVICE) as? KeyguardManager
        val isLocked = keyguardManager?.isKeyguardLocked == true

        if (isLocked) {
            return PreflightResult(
                canProceed = false,
                isInteractive = true,
                isUnlocked = false,
                foregroundPackage = null,
                isPaymentAppForeground = false,
                failureReason = "Device is locked with keyguard/lockscreen"
            )
        }

        // 3. No payment app in foreground
        val fgApp = getForegroundPackage(context)
        val isPaymentFg = fgApp != null && isPaymentPackage(fgApp)

        if (isPaymentFg) {
            return PreflightResult(
                canProceed = false,
                isInteractive = true,
                isUnlocked = true,
                foregroundPackage = fgApp,
                isPaymentAppForeground = true,
                failureReason = "Payment or banking application is currently in foreground ($fgApp)"
            )
        }

        return PreflightResult(
            canProceed = true,
            isInteractive = true,
            isUnlocked = true,
            foregroundPackage = fgApp,
            isPaymentAppForeground = false,
            failureReason = null
        )
    }
}
