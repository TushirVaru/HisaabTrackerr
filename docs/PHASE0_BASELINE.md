# Phase 0 Baseline Report (Commit `ad70ee4`, Branch `hardening/phase-0`)

> No production code was modified in Phase 0. All failures below are recorded as the starting baseline.

## 1. `flutter analyze`
- **Command:** `flutter analyze`
- **Exit code:** `0`
- **Result:** `155 issues found` (**0 errors**, **19 warnings**, **136 infos**)
- **Notable warnings (19):**
  - Unused imports in `dummy_types.dart`, `neon_card.dart`, `secure_account_screen.dart` (note: do **not** delete `unwired.dart`), `import_bank_statement_screen.dart`, `party_admin_screen.dart`, `party_ipos_screen.dart` (3), `party_profile_screen.dart`, `add_expense_screen.dart`, `group_detail_screen.dart`.
  - Unused local variables / declarations: `_initDB` (`sqlite_category_repository.dart`), `_DotLabel` (`records_screen.dart`), `authState` (`party_admin_screen.dart`), `_handleForgotPassword` & `_startResetPassword` (`party_lock_gate.dart`), `themeMode` & `_ThemeModeButton` (`profile_screen.dart`).
  - Unnecessary cast: `split_controller.dart:130`.

## 2. `flutter test`
- **Command:** `flutter test`
- **Result before new test:** **39 passed, 4 failed**
  - **Passed:** `hisaab_ledger_test.dart`, `tool_check_wiring_test.dart` (`violations: 0   unwired controls: 0`), `unit/*` (`ist_date_time`, `money`, `party_logic`, `split_logic`, `statement_dedup`, `validators`), and `widget_test.dart` (noisy logs: `Bad state: databaseFactory not initialized`).
  - **Failed (4):** All 4 tests in `test/features/hisaab/hisaab_widgets_test.dart`:
    - `AccountsScreen renders correctly with wired accounts`
    - `BudgetsScreen renders correctly with wired budgets`
    - `CategoriesScreen renders correctly with wired categories`
    - `MyMoney RecordsScreen renders correctly with wired state`
    - **Cause:** `GoogleFonts.config.allowRuntimeFetching is false` and `Inter-*.ttf` fonts are not bundled in test assets.
- **New characterization test added:** `test/unit/hisaab_db_upgrade_test.dart`
  - **Command:** `flutter test test/unit/hisaab_db_upgrade_test.dart`
  - **Result:** **1 passed, 0 failed** (`SQLite v1 -> v2 upgrade converts legacy SMS rupee rows to paise only`).

## 3. Kotlin Unit Tests
- **Command:** `.\gradlew.bat testDebugUnitTest` (from `android/`)
- **Result:**
  - `:app:testDebugUnitTest` (`SmsParserTest.kt`) **PASSED**.
  - **Overall Gradle command FAILED** in third-party plugin `:shared_preferences_android:testDebugUnitTest` (`SharedPreferencesTest > classMethod FAILED: java.lang.UnsupportedOperationException` — Robolectric reports Android SDK 36/37 requires Java 21, host has Java 20).
- **Notable app Kotlin compiler warnings:**
  - `MainActivity.kt:209` — `setDeviceCredentialAllowed` deprecated
  - `OverlayService.kt:150` — `SOFT_INPUT_ADJUST_RESIZE` deprecated
  - `PreflightChecker.kt:51` — `unsafeCheckOpNoThrow` deprecated

## 4. Release Build Baseline
- Previously built cleanly from the same codebase (`ad70ee4`):
  - `flutter build apk --release --split-per-abi`
  - `app-armeabi-v7a-release.apk` (`25.7 MB`), `app-arm64-v8a-release.apk` (`27.9 MB`), `app-x86_64-release.apk` (`29.4 MB`).
- **Clean-clone build note:** Not re-run from a fresh clone in Phase 0; requires local `.env` and `android/app/google-services.json` (documented in `docs/PHASE0_SETUP.md`).
