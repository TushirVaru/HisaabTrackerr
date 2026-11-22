package com.example.unified_hub.service

import android.accessibilityservice.AccessibilityService
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.util.Log
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityNodeInfo
import com.example.unified_hub.receiver.FailsafeReceiver
import com.example.unified_hub.util.A11yToggler
import com.example.unified_hub.util.PreflightChecker
import java.util.concurrent.CountDownLatch

/**
 * High-reliability Accessibility Service for fully hands-free automated
 * dispatch of PDF statements to a designated WhatsApp / WhatsApp Business contact.
 *
 * Implements ephemeral lifecycle:
 * - Dynamically enabled right before dispatch.
 * - Emits a connected signal on connection.
 * - Aborts and disables instantly if a payment/banking app opens.
 * - Dispatches the PDF in WhatsApp.
 * - Automatically disables itself via A11yToggler immediately after sending and returning home.
 */
class WhatsAppAutoSendService : AccessibilityService() {

    companion object {
        private const val TAG = "WhatsAppAutoSend"

        @Volatile
        var isServiceRunning = false

        @Volatile
        var shouldAutoSend = false

        @Volatile
        var targetPhoneNumber = ""

        @Volatile
        var autoSendExpiryTimestamp = 0L

        @Volatile
        var connectedLatch: CountDownLatch? = null

        private var lastActionTimestamp = 0L

        fun armAutoSend(phone: String, timeoutMillis: Long = 35_000L) {
            val clean = phone.replace(Regex("[^0-9]"), "")
            targetPhoneNumber = clean
            shouldAutoSend = true
            autoSendExpiryTimestamp = System.currentTimeMillis() + timeoutMillis
            lastActionTimestamp = 0L
            Log.d(TAG, "WhatsApp Auto-Send armed for target: $targetPhoneNumber (timeout: ${timeoutMillis / 1000}s)")
        }

        fun disarmAutoSend() {
            shouldAutoSend = false
            targetPhoneNumber = ""
            autoSendExpiryTimestamp = 0L
            Log.d(TAG, "WhatsApp Auto-Send disarmed.")
        }
    }

    override fun onServiceConnected() {
        super.onServiceConnected()
        isServiceRunning = true
        Log.d(TAG, "WhatsAppAutoSendService connected and active. Releasing connectedLatch...")
        connectedLatch?.countDown()
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        if (event == null) return

        val pkgName = event.packageName?.toString() ?: ""

        // Safety Precaution: If a payment/banking app surfaces at ANY point, abort immediately!
        if (PreflightChecker.isPaymentPackage(pkgName)) {
            Log.w(TAG, "Payment app ($pkgName) detected in foreground! Aborting and disabling service immediately for security.")
            disarmAutoSend()
            FailsafeReceiver.cancelFailsafe(applicationContext)
            A11yToggler.disable(applicationContext)
            return
        }

        if (!shouldAutoSend) return

        // Check if armed window has timed out
        val now = System.currentTimeMillis()
        if (now > autoSendExpiryTimestamp) {
            disarmAutoSend()
            // Auto cleanup
            A11yToggler.disable(applicationContext)
            FailsafeReceiver.cancelFailsafe(applicationContext)
            return
        }

        if (pkgName != "com.whatsapp" && pkgName != "com.whatsapp.w4b") {
            return
        }

        // Rate limit action attempts (allow 350ms for UI transitions)
        if (now - lastActionTimestamp < 350L) {
            return
        }

        val rootNode = rootInActiveWindow ?: return

        try {
            // STEP A: If Send button is directly visible (PDF media preview or chat), CLICK IT!
            val sendBtn = findSendButton(rootNode)
            if (sendBtn != null) {
                Log.d(TAG, "Found WhatsApp Send button! Clicking to send PDF...")
                lastActionTimestamp = now
                val clicked = performClick(sendBtn)
                if (clicked) {
                    disarmAutoSend()
                    Log.d(TAG, "PDF Send button clicked successfully! Returning home and self-disabling in 1.2s...")
                    Handler(Looper.getMainLooper()).postDelayed({
                        try {
                            performGlobalAction(GLOBAL_ACTION_HOME)
                        } catch (e: Exception) {
                            Log.w(TAG, "Failed to perform global action home", e)
                        }
                        // Cancel failsafe alarm since dispatch succeeded
                        FailsafeReceiver.cancelFailsafe(applicationContext)
                        // Self-disable the accessibility service immediately
                        A11yToggler.disable(applicationContext)
                    }, 1200)
                    return
                }
            }

            // STEP B: If on ContactPicker, handle Contact Selection Flow
            handleContactPickerFlow(rootNode, now)

        } catch (e: Exception) {
            Log.e(TAG, "Error in WhatsApp accessibility event processing", e)
        }
    }

    private fun handleContactPickerFlow(rootNode: AccessibilityNodeInfo, now: Long) {
        // 1. Check if Search Input box is already open and active
        val searchViews = rootNode.findAccessibilityNodeInfosByViewId("com.whatsapp:id/search_src_text")
            .ifEmpty { rootNode.findAccessibilityNodeInfosByViewId("com.whatsapp.w4b:id/search_src_text") }

        if (searchViews.isNotEmpty()) {
            val searchInput = searchViews[0]
            val currentText = searchInput.text?.toString() ?: ""
            val query = if (targetPhoneNumber.length > 10) targetPhoneNumber.takeLast(10) else targetPhoneNumber

            if (currentText.trim() != query && query.isNotBlank()) {
                Log.d(TAG, "Entering recipient query '$query' into search box...")
                val args = Bundle().apply {
                    putCharSequence(AccessibilityNodeInfo.ACTION_ARGUMENT_SET_TEXT_CHARSEQUENCE, query)
                }
                val set = searchInput.performAction(AccessibilityNodeInfo.ACTION_SET_TEXT, args)
                if (set) {
                    lastActionTimestamp = now
                    return
                }
            }

            // Query is entered, look for the first matching contact row in search results
            val contactRows = rootNode.findAccessibilityNodeInfosByViewId("com.whatsapp:id/contact_row_container")
                .ifEmpty { rootNode.findAccessibilityNodeInfosByViewId("com.whatsapp.w4b:id/contact_row_container") }
                .ifEmpty { rootNode.findAccessibilityNodeInfosByViewId("com.whatsapp:id/contactpicker_row") }
                .ifEmpty { rootNode.findAccessibilityNodeInfosByViewId("com.whatsapp:id/conversations_row_contact_name") }
                .ifEmpty { rootNode.findAccessibilityNodeInfosByViewId("com.whatsapp:id/name") }

            if (contactRows.isNotEmpty()) {
                Log.d(TAG, "Found contact result row! Selecting contact...")
                lastActionTimestamp = now
                performClick(contactRows[0])
                return
            }
        } else {
            // Search box not yet open. Find and click search button in ContactPicker
            val searchButtons = rootNode.findAccessibilityNodeInfosByViewId("com.whatsapp:id/menuitem_search")
                .ifEmpty { rootNode.findAccessibilityNodeInfosByViewId("com.whatsapp.w4b:id/menuitem_search") }
                .ifEmpty { rootNode.findAccessibilityNodeInfosByViewId("com.whatsapp:id/search_button") }

            if (searchButtons.isNotEmpty()) {
                Log.d(TAG, "Clicking search icon in ContactPicker...")
                lastActionTimestamp = now
                performClick(searchButtons[0])
                return
            }

            val searchByDesc = mutableListOf<AccessibilityNodeInfo>()
            searchByContentDescription(
                rootNode,
                listOf("Search", "Search contacts", "Search…", "खोजें", "શોધો"),
                searchByDesc
            )
            if (searchByDesc.isNotEmpty()) {
                Log.d(TAG, "Clicking search icon by description...")
                lastActionTimestamp = now
                performClick(searchByDesc[0])
                return
            }
        }

        // 2. Check for Next / Forward FAB button after contact is selected
        val nextButtons = rootNode.findAccessibilityNodeInfosByViewId("com.whatsapp:id/next_btn")
            .ifEmpty { rootNode.findAccessibilityNodeInfosByViewId("com.whatsapp.w4b:id/next_btn") }
            .ifEmpty { rootNode.findAccessibilityNodeInfosByViewId("com.whatsapp:id/fab") }
            .ifEmpty { rootNode.findAccessibilityNodeInfosByViewId("com.whatsapp.w4b:id/fab") }
            .ifEmpty { rootNode.findAccessibilityNodeInfosByViewId("com.whatsapp:id/ok_btn") }

        if (nextButtons.isNotEmpty()) {
            for (btn in nextButtons) {
                if (btn.isClickable || btn.parent?.isClickable == true) {
                    Log.d(TAG, "Found ContactPicker Next/Forward FAB! Clicking to advance...")
                    lastActionTimestamp = now
                    performClick(btn)
                    return
                }
            }
        }

        val nextByDesc = mutableListOf<AccessibilityNodeInfo>()
        searchByContentDescription(
            rootNode,
            listOf("Next", "Forward", "Send", "आगे", "આગળ", "Done"),
            nextByDesc
        )
        if (nextByDesc.isNotEmpty()) {
            Log.d(TAG, "Clicking Next FAB by description...")
            lastActionTimestamp = now
            performClick(nextByDesc[0])
            return
        }
    }

    private fun findSendButton(node: AccessibilityNodeInfo): AccessibilityNodeInfo? {
        // Priority 1: Resource ID 'send' (used in WhatsApp and WhatsApp Business media preview)
        val sendById = node.findAccessibilityNodeInfosByViewId("com.whatsapp:id/send")
            .ifEmpty { node.findAccessibilityNodeInfosByViewId("com.whatsapp.w4b:id/send") }
        for (item in sendById) {
            if (item.isClickable || item.parent?.isClickable == true) {
                return item
            }
        }

        // Priority 2: By contentDescription "Send" or localization equivalents
        val sendByDesc = mutableListOf<AccessibilityNodeInfo>()
        searchByContentDescription(
            node,
            listOf("Send", "Send to", "भेजें", "મોકલો"),
            sendByDesc
        )
        if (sendByDesc.isNotEmpty()) {
            return sendByDesc[0]
        }

        // Priority 3: By text "Send"
        val sendByText = node.findAccessibilityNodeInfosByText("Send")
        for (item in sendByText) {
            if (item.isClickable) return item
            if (item.parent != null && item.parent.isClickable) return item.parent
        }

        return null
    }

    private fun searchByContentDescription(
        node: AccessibilityNodeInfo?,
        targets: List<String>,
        outResults: MutableList<AccessibilityNodeInfo>
    ) {
        if (node == null) return
        val desc = node.contentDescription?.toString()
        if (desc != null) {
            for (t in targets) {
                if (desc.contains(t, ignoreCase = true)) {
                    outResults.add(node)
                    return
                }
            }
        }

        for (i in 0 until node.childCount) {
            searchByContentDescription(node.getChild(i), targets, outResults)
        }
    }

    private fun performClick(node: AccessibilityNodeInfo?): Boolean {
        var current = node
        var depth = 0
        while (current != null && depth < 6) {
            if (current.isClickable) {
                val success = current.performAction(AccessibilityNodeInfo.ACTION_CLICK)
                if (success) return true
            }
            current = current.parent
            depth++
        }
        return false
    }

    override fun onInterrupt() {
        isServiceRunning = false
        disarmAutoSend()
        A11yToggler.disable(applicationContext)
    }

    override fun onDestroy() {
        isServiceRunning = false
        disarmAutoSend()
        A11yToggler.disable(applicationContext)
        super.onDestroy()
    }
}
