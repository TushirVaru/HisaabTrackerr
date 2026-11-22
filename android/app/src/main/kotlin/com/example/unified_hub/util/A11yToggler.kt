package com.example.unified_hub.util

import android.content.ComponentName
import android.content.Context
import android.content.pm.PackageManager
import android.provider.Settings
import android.util.Log
import com.example.unified_hub.service.WhatsAppAutoSendService

/**
 * Helper to dynamically enable and disable the WhatsAppAutoSendService
 * by modifying Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES and ACCESSIBILITY_ENABLED.
 *
 * Requirements:
 * Requires WRITE_SECURE_SETTINGS permission granted once via ADB:
 *   adb shell pm grant <pkg> android.permission.WRITE_SECURE_SETTINGS
 *
 * Safety:
 * Only adds or removes our own component name, preserving any other accessibility services
 * that the user might have enabled on their device.
 */
object A11yToggler {

    private const val TAG = "A11yToggler"

    fun canWriteSecureSettings(context: Context): Boolean {
        return context.checkCallingOrSelfPermission(android.Manifest.permission.WRITE_SECURE_SETTINGS) == PackageManager.PERMISSION_GRANTED
    }

    fun isEnabled(context: Context): Boolean {
        return try {
            val cr = context.contentResolver
            val myComponent = ComponentName(context, WhatsAppAutoSendService::class.java).flattenToString()
            val currentServices = Settings.Secure.getString(cr, Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES) ?: ""
            currentServices.split(":")
                .map { it.trim() }
                .any { it.equals(myComponent, ignoreCase = true) }
        } catch (e: Exception) {
            Log.e(TAG, "Error checking if service is enabled", e)
            false
        }
    }

    fun enable(context: Context): Boolean {
        return try {
            val cr = context.contentResolver
            val myComponent = ComponentName(context, WhatsAppAutoSendService::class.java).flattenToString()
            val currentServices = Settings.Secure.getString(cr, Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES) ?: ""

            val servicesList = currentServices.split(":")
                .map { it.trim() }
                .filter { it.isNotEmpty() }
                .toMutableSet()

            if (!servicesList.contains(myComponent)) {
                servicesList.add(myComponent)
            }

            val newServices = servicesList.joinToString(":")
            Settings.Secure.putString(cr, Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES, newServices)
            Settings.Secure.putInt(cr, Settings.Secure.ACCESSIBILITY_ENABLED, 1)
            Log.d(TAG, "A11yToggler: Successfully enabled $myComponent")
            true
        } catch (e: SecurityException) {
            Log.e(TAG, "A11yToggler: SecurityException enabling service. Run adb shell pm grant <pkg> android.permission.WRITE_SECURE_SETTINGS", e)
            false
        } catch (e: Exception) {
            Log.e(TAG, "A11yToggler: Error enabling service", e)
            false
        }
    }

    fun disable(context: Context): Boolean {
        return try {
            val cr = context.contentResolver
            val myComponent = ComponentName(context, WhatsAppAutoSendService::class.java).flattenToString()
            val currentServices = Settings.Secure.getString(cr, Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES) ?: ""

            val servicesList = currentServices.split(":")
                .map { it.trim() }
                .filter { it.isNotEmpty() && !it.equals(myComponent, ignoreCase = true) }
                .toSet()

            val newServices = servicesList.joinToString(":")
            Settings.Secure.putString(cr, Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES, newServices)
            if (servicesList.isEmpty()) {
                Settings.Secure.putInt(cr, Settings.Secure.ACCESSIBILITY_ENABLED, 0)
            }
            Log.d(TAG, "A11yToggler: Successfully disabled $myComponent")
            true
        } catch (e: SecurityException) {
            Log.e(TAG, "A11yToggler: SecurityException disabling service", e)
            false
        } catch (e: Exception) {
            Log.e(TAG, "A11yToggler: Error disabling service", e)
            false
        }
    }
}
