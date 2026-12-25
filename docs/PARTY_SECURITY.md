# Party Tracker Security & Biometric Lock

Party Tracker protects its module with a per-visit lock screen (`PartyLockGate`) backed by native Android `BiometricPrompt` and salted SHA-256 password hashing in `MainActivity.kt`.

## Unlock Flow

1. **First-Time Setup**: User sets and confirms a physical password (minimum 4 characters) and acknowledges the data-loss warning.
2. **Biometric Opt-In**: Immediately after setting the password, if the device has registered biometrics or a secure screen lock, the user is prompted to enable biometric unlock.
3. **Subsequent Visits**:
   - **If biometrics are enabled**: Opening the **Party** tab automatically launches Android's system biometric prompt (`BIOMETRIC_STRONG | BIOMETRIC_WEAK | DEVICE_CREDENTIAL`). A manual password option sits at the bottom.
   - **If biometrics are disabled**: Shows the physical password field directly.
4. **Re-Locking**: Party locks automatically whenever the user switches to another main tab (`ShellScreen`) or backgrounds the app (`AppLifecycleState.paused`).
5. **Tab-Switch Safety**: `partyTabActiveProvider` ensures `StatefulNavigationShell`'s background `IndexedStack` never triggers biometrics while the user is on Hisaab, Split, or Profile.

## Party Security Controls (`Party → Rules`)

- **Biometric Unlock toggle**: Enable or disable direct biometric unlock at any time.
- **Forgot password?**: Emails the user's current Party password directly to their account email (bypassing FCM-first routing via `forceEmail: true`).
- **Reset password**: Prompts for and saves a new physical password.
