# REBUILD PROMPT: STRIP TO UI-ONLY, THEN BUILD EVERYTHING THAT ACTUALLY WORKS

> **Paste this file into the repo as `docs/REBUILD_PROMPT.md`.** Keep the earlier master spec in the repo as `docs/MASTER_SPEC.md` (the `UNIFIED_APP_MASTER_PROMPT.md` file). Then give the agent this first message:
>
> *"Read `docs/REBUILD_PROMPT.md` completely, then `docs/MASTER_SPEC.md`. Do **Phase 0 only**. Stop and report when its gate passes."*

---

## PART 1. SITUATION AND MANDATE

The app in this repo has a finished, good-looking UI (neon theme, two bottom bars, speed-dial FAB, all screens). **Almost nothing works.** Buttons do nothing, and the "backend" and "feature" code behind them is broken, half-written, or fake. The previous build was spec-first and UI-first, never verified, and reported things as done that were not.

Your job:
1. **Strip** the codebase down to the UI only (Phase 0).
2. **Rebuild** all backend and functionality as **vertical slices**: each slice goes from a tapped button, through a controller and repository, to a real database or native call, and back to the screen. Each slice is **proven by running it** before the next one starts.
3. End with a **fully working app** that passes the golden path in Part 12 on real devices or emulators.

You are not asked to redesign anything. The look and layout stay. Where a screen lacks a field or dialog that a real feature needs (for example a split-type picker), add it in the same visual style (spec: `docs/MASTER_SPEC.md` Part 2A).

### 1.1 Sources of truth, in order
1. **This file** wins on process, phase order, notifications, and navigation questions.
2. **Working legacy code** wins on *how a feature actually works*:
   - `D:\Work\HisaabTracker` (Flutter + Kotlin; this works today)
   - `D:\PartyTracker` (React + Express; this works today)
   Both are **read-only reference**. Never edit them. Read the real files; do not trust the prose specs when the code disagrees.
3. **`docs/MASTER_SPEC.md`** defines domain rules, data model, security rules and the decision table (its Part 13: D-1 … D-17) wherever the legacy code and its own prose disagree.
4. **Splitwise behavior** (Part 8 here) defines how Split must behave.

---

## PART 2. NON-NEGOTIABLE WORKING RULES

These exist because the last build failed. Violating them means the work is not done.

1. **No dead controls.** Every tappable element ends in one of: navigation, a real controller call, or an explicitly disabled state with a visible reason. No empty callbacks, no `TODO`, no `UnimplementedError`.
2. **No fake data.** No mock lists, no hard-coded sample records, no `Future.delayed` pretending to be work, no "demo mode". Empty database means empty screens.
3. **One slice at a time, end to end.** A slice = UI wiring + controller + repository + backend/native piece + tests + a manual proof. Do not start slice N+1 until slice N's gate passes.
4. **Run it.** After each slice you must build and run the app (emulator or device) and execute that slice's acceptance script. If you cannot run something in your environment (no emulator, no Docker, no Firebase credentials), say so, give the user the exact manual steps, and mark the slice **WIRED-UNVERIFIED**, never **DONE**.
5. **Honest status only.** `docs/PROGRESS.md` uses exactly these states: `NOT STARTED`, `IN PROGRESS`, `WIRED-UNVERIFIED`, `DONE`. `DONE` requires the gate evidence (Part 3.3). Never write "should work".
6. **Port working mechanisms; do not reinvent them.** For anything the legacy projects already do, read the legacy implementation first and port its behavior (Part 5 and 7 give file pointers).
7. **Layering:** widget → controller (Riverpod) → repository → data source. No Supabase or SQLite or MethodChannel calls from widgets. Pure rule logic lives in `domain/` with unit tests.
8. **Backend writes are RPCs; RLS on every table; no `USING (true)`.** Money is integer minor units online (Hisaab keeps legacy `REAL`).
9. **Small commits** on a feature branch, one commit per slice step, message states the slice id (e.g. `F3.2 hisaab: sms receiver wired`).
10. **No secrets in git.** `.env`, `google-services.json` (if you prefer), service-account JSON, Supabase service-role key stay out of the repo. Provide `.env.example`.
11. **Never delete or weaken the security fixes** in `D:\Work\HisaabTracker\SECURITY_AUDIT_REPORT.md` and `SECURITY_CHECKLIST.md`.

---

## PART 3. PROCESS MACHINERY (build this in Phase 0, use it forever)

### 3.1 The `unwired()` marker
Create `lib/core/dev/unwired.dart`:
```dart
import 'package:flutter/material.dart';

/// Temporary marker for a UI control whose feature is not built yet.
/// Phase 0 puts one on every control that used to do data work.
/// The goal of the whole project is: zero occurrences of `unwired(` in lib/.
void unwired(BuildContext context, String id) {
  debugPrint('UNWIRED: $id');
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      backgroundColor: Colors.red.shade900,
      content: Text('NOT WIRED YET: $id'),
    ));
}
```
Usage: `onPressed: () => unwired(context, 'hisaab.myMoney.addExpense')`. IDs are `module.screen.action`.

### 3.2 The checker `tool/check_wiring.dart` (run: `dart run tool/check_wiring.dart`)
```dart
import 'dart:io';

final _rules = <String, RegExp>{
  'empty callback': RegExp(r'on[A-Z]\w*\s*:\s*\(\s*[^)]*\)\s*(\{\s*\}|=>\s*null)'),
  'TODO/FIXME/unimplemented': RegExp(r'\b(TODO|FIXME|UnimplementedError)\b'),
  'fake delay': RegExp(r'Future\.delayed\('),
  'mock/dummy/sample data': RegExp(r'\b(mock|dummy|sampleData|fakeData|lorem)\w*', caseSensitive: false),
};

void main(List<String> args) {
  final allowUnwired = args.contains('--allow-unwired');
  var violations = 0;
  var unwiredCount = 0;
  final ids = <String>{};
  for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
    if (!f.path.endsWith('.dart') || f.path.contains('core${Platform.pathSeparator}dev')) continue;
    final lines = f.readAsLinesSync();
    for (var i = 0; i < lines.length; i++) {
      final l = lines[i];
      if (l.contains('// ok:')) continue; // deliberate exception, must state why
      for (final e in _rules.entries) {
        if (e.value.hasMatch(l)) { violations++; stderr.writeln('${f.path}:${i + 1}: ${e.key}: ${l.trim()}'); }
      }
      final m = RegExp(r"unwired\([^,]+,\s*'([^']+)'").firstMatch(l);
      if (m != null) { unwiredCount++; ids.add(m.group(1)!); }
    }
  }
  print('violations: $violations   unwired controls: $unwiredCount');
  if (ids.isNotEmpty) print(ids.toList()..sort());
  if (violations > 0 || (!allowUnwired && unwiredCount > 0)) exit(1);
}
```
During Phase 0 through the last slice it runs with `--allow-unwired` (violations still fail). At the end it runs without the flag and must exit 0.

### 3.3 `docs/PROGRESS.md` and `docs/WIRING.md`
- `PROGRESS.md`: one row per slice id (Part 4 to 11) with status, date, and the **evidence**: commands run and their key output, the acceptance-script steps you performed, and the test files added. A slice without evidence is not `DONE`.
- `WIRING.md`: generated from the `unwired` IDs at the end of Phase 0 (columns: id, screen, control, owning slice, status). When a slice is done its rows turn `WIRED` and the `unwired(` calls are deleted. Controls that are pure navigation are listed as `NAV`.

### 3.4 Test layers required for every slice
1. **Unit tests** for pure `domain/` logic.
2. **Widget tests** with fake repositories proving each primary action on the slice's screens calls the right controller/repository method and updates the visible state (this is what catches "button does nothing").
3. **Repository/integration tests**: Hisaab against a real sqflite (use `sqflite_common_ffi` in tests); online modules against a real Supabase (local CLI or the dev project) with SQL tests in `supabase/tests/`.
4. **Manual acceptance script** (given per slice), run on an emulator or device, with the result noted in `PROGRESS.md`.

### 3.5 Phase report format
At the end of each phase reply with: what changed (files), commands run and results, tests added and passing counts, acceptance steps performed and the outcome of each, anything `WIRED-UNVERIFIED` and exactly what the user must do to verify it, and the next phase. Then **stop**.

---

## PART 4. PHASE 0: STRIP TO UI-ONLY

**Goal:** an app that runs, looks identical, and contains no backend or feature logic. Every data-driven control is marked with `unwired()`.

Steps:
1. `git status` must be clean. Create tag `ui-baseline-before-strip` and branch `rebuild/main`. (The old code stays recoverable through git history; do not keep an archive folder inside the project.)
2. **KEEP:**
   - `lib/core/theme/**`, shared pure-UI widgets (`core/widgets/**`: `SpeedDialFab`, bars, cards, chips, empty/error/loading views), fonts and assets.
   - Router and shell structure: global bar, nested local bars, the route table, pushed-screen routes.
   - Every screen's **widget tree** and layout (`features/*/presentation/**`).
   - Android/iOS project scaffolding that Flutter generated (`android/app/build.gradle`, `settings.gradle`, `gradle.properties`, wrapper), the app icon and `pubspec.yaml` UI dependencies (`flutter_riverpod`, `go_router`, `google_fonts`, `intl`, chart package, etc.).
3. **DELETE:**
   - All `data/` and `domain/` folders, repositories, services, models that carry persistence logic, Riverpod controllers/notifiers with logic, mock/seed data, hard-coded lists in UI, `Future.delayed` fakes, any Dio/Hive/Supabase/sqflite/Firebase usage.
   - `supabase/` (migrations, functions, seeds, tests) written by the previous build. It is rewritten from scratch.
   - `android/app/src/main/kotlin/**`, `res/**`, `assets/**` (parser rules), and custom `AndroidManifest.xml` entries written by the previous build. They are replaced in Phase 2 by a verbatim copy of the legacy Kotlin.
   - Packages in `pubspec.yaml` that only the deleted code used. Re-add them when the slice that needs them is built.
4. **Make screens compile without logic:** each screen reads its state from a tiny presentation-only view state (plain Dart classes, no logic) that is `empty` by default, so every screen shows its **empty state**. Do not invent sample items to fill lists.
5. **Mark controls:** every control that used to read or write data gets `onPressed: () => unwired(context, 'module.screen.action')`. Pure navigation stays as real navigation. Form fields stay but their submit goes to `unwired`.
6. Add the `unwired` helper and `tool/check_wiring.dart` (Part 3), then generate `docs/WIRING.md` and `docs/PROGRESS.md` (all slices `NOT STARTED`).
7. Commit as `P0: strip to ui-only baseline`.

**Gate P0:**
- `flutter analyze` clean; `flutter build apk --debug` succeeds; the app launches.
- `dart run tool/check_wiring.dart --allow-unwired` exits 0 and prints the list of unwired IDs.
- Screens match the reference look (both bars, FAB expands to four actions, empty states). A screenshot of each tab is attached to the report.
- `git grep -nE "supabase|sqflite|firebase|dio|MethodChannel" -- lib` returns nothing.

---

## PART 5. SLICES: HISAAB (offline; no login needed)

Reference mechanism for all Hisaab slices: `D:\Work\HisaabTracker`. Native Kotlin is **copied verbatim**, not rewritten.

### Slice H1: ledger core (records, categories, accounts, budgets, analysis)
**Port from:** `lib/data/database_helper.dart` (`_initDB`, `_createDB`; categories: `getCategories`, `insertCategory`, `updateCategory`, `hideCategory`, `reassignCategoryAndRemove`, `updateCategoriesOrder`, `deleteCategory`; records: `getRecords` (filters, paging, search), `insertRecord`, `updateRecord`, `deleteRecord`, `finalizeRecord`, `getPendingRecords`; accounts: `insertAccount`, `updateAccount`, `deleteAccount`, `getAccountBalances`; budgets: `getBudgetsForMonth`, `setBudget`, `deleteBudget`, `copyBudgetsFromPreviousMonth`; `getSuggestedCategoryForMerchant`), plus `lib/models/*`, `lib/data/db_constants.dart`, `seed_categories.dart`, and the screen logic in `lib/screens/records|analysis|budgets|categories|accounts`.

**Hard constraints:**
- The Dart code must open **the same file the Kotlin code uses**: database name `hisaab_tracker.db` (via `getDatabasesPath()`, the same location as `getDatabasePath("hisaab_tracker.db")` in Kotlin), **same schema, same version** (`DbConstants.databaseVersion` and Kotlin `AppDatabaseHelper.DATABASE_VERSION` must stay equal), WAL on, foreign keys on. Any change to schema is made in Dart and Kotlin together.
- Wrap the logic in repository interfaces (`RecordRepository`, `CategoryRepository`, `AccountRepository`, `BudgetRepository`, `MerchantMapRepository`) with sqflite implementations. Keyset pagination for records (`datetime < ?`).

**Wire:** MyMoney (month scope via calendar icon, search + filter sheet, day grouping, summary header, tap to edit, swipe-to-delete with undo), the FAB actions **Add expense / Add income / Transfer / Scan SMS**, Analysis (net flow, category breakdown, daily trend), Budgets (set, edit, delete, progress colors, copy previous month), Categories (create, edit, reorder, hide, delete with reassignment), Accounts (create, edit, delete, live balances).
*Transfer:* only if the legacy code has a real transfer flow; otherwise replace that FAB action with **Import statement** (decision D-15).

**Acceptance script (fresh install):**
1. Launch: default account and seeded categories exist.
2. Add expense ₹450 "Swiggy" Food; add income ₹5,000 Salary. MyMoney shows both under today, header shows expense 450, income 5,000.
3. Edit the expense to ₹500; swipe to delete the income, undo it.
4. Search "swig" finds the expense; filter debit only; month picker to previous month shows empty state.
5. Analysis shows 100% Food. Budgets: set Food ₹1,000; progress shows 50%; copy to next month.
6. Create a category, reorder, hide, delete one that has records (reassign dialog appears and works).
7. Create a second account with opening balance 1,000; balances correct; kill and reopen the app: everything persisted.

### Slice H2: SMS auto-detection, overlay, widgets
**Port verbatim from** `android/app/src/main/**` of the legacy project: all Kotlin (`receiver/SmsReceiver.kt`, `parser/*`, `ui/OverlayDialogActivity.kt`, `ui/OverlayService.kt`, `ui/KeepAliveService.kt`, `notification/NotificationHelper.kt`, `data/AppDatabaseHelper.kt`, `data/SeedData.kt`, `widget/*`, `util/*`, `scheduler/*`, `service/*`, `pdf/*`, `MainActivity.kt`), `assets/parser_rules.json`, `res/layout`, `res/xml`, `res/drawable`, `AndroidManifest.xml` receivers/services/permissions/queries, and the dependencies in `android/app/build.gradle` (`pdfbox-android:2.0.27.0`, `org.json`, `androidx.core`, Kotlin stdlib). Then:
- **Rename the package** consistently: Kotlin `package` lines and folder, `applicationId`, manifest, MethodChannel name `<APP_ID>/native`, `FileProvider` authority, widget provider class references. Choose `<APP_ID>` once (open decision D-10) and use it everywhere. Run the Kotlin unit test `SmsParserTest` and keep it green.
- Port `lib/services/native_overlay_service.dart` as a typed `HisaabNativeBridge` (all 30 channel methods, same names and payloads).
- Wire a **first-run permission flow** and Hisaab settings diagnostics: SMS, overlay (`SYSTEM_ALERT_WINDOW`), notifications (Android 13+), battery optimization, exact alarm. The "Scan Today's SMS" action and the FAB action call `scanTodaySms`.
- Flutter must **refresh when native writes**: on app resume and when a widget/overlay finishes, reload MyMoney (and call `updateWidgets` after Flutter-side writes).

**Acceptance script (emulator; Android Studio emulator console):**
Grant SMS permission, then send test messages **with the app in the background and again with it closed**. These are the legacy test fixtures, so they must parse:
```
adb emu sms send HDFCBK "Rs. 1,450.00 debited from a/c **4321 to VPA swiggy@icici on 19-10-24. Ref no 429381729102."
adb emu sms send HDFCBK "Rs. 5,000.00 credited to a/c **4321 by VPA rahul@oksbi on 19-10-24. Ref 429381720000."
adb emu sms send SBIINB "Your a/c **9876 debited by Rs. 350.50 on 18Oct24 transfer to Zepto Grocery Ref 42918274."
adb emu sms send AXISBK "INR 899.00 has been debited from card XX1234 towards NETFLIX. Ref: 9812739182"
adb emu sms send VK-PROMO "Get 50% off! Use code SAVE50. Shop now"
adb emu sms send HDFCBK "123456 is your OTP for login. Do not share."
```
Expected: the first four create `pending` records (amount, type, merchant, account last-4) and show the overlay (if overlay permission is granted) or a heads-up notification; tapping a category chip sets `done`, updates `merchant_category_map`, refreshes the widget; the promo and OTP create nothing; the pending count badge on the Hisaab bar item updates; opening the app shows the new records in MyMoney; sending the same Swiggy SMS again later pre-suggests the learned category. On a physical phone without emulator console, use a second phone to text it, and verify "Scan Today's SMS" imports from the inbox.

### Slice H3: statement import, exports, backup, daily statement
**Port from:** `lib/services/bank_statement_parser.dart` (`parse`, `detectBankName`, date patterns, `extractCleanMerchant`, `extractReferenceNumber`, `suggestCategory`), `lib/screens/statement/statement_import_screen.dart`, `statement_export_dialog.dart`, `database_helper.dart` (`verifyStatementRecords`: the **3-pass dedup**, `insertStatementRecords`, `exportToCsv`, `getDatabaseFilePath`, `closeDatabase`), and the channel methods `pickAndExtractPdf`, `extractPdfWithPassword`, `exportCsvFile`, `exportPdfStatement`, `backupDatabase`, `restoreDatabase`, `getDailyStatementConfig`, `saveDailyStatementConfig`, `testSendDailyStatement`, `testTriggerAlarmIn5Seconds`, `checkPreflight`.

**Wire:** Import statement (pick PDF or CSV → password prompt when the PDF is encrypted → parsed preview checklist with duplicate badges → import selected), Export CSV, Export PDF (range + language en/gu), Backup DB, Restore DB (closes connections, reopens, refreshes widgets and the UI), and the daily statement settings (toggle, phone, time, test alarm, test send; the accessibility/secure-settings steps are device-only).

**Acceptance script:**
1. Put one real, personal bank statement PDF in a git-ignored `test_assets/` folder (ask the user for it; never commit it) and one password-protected one if available.
2. First add the matching SMS-sourced records from H2, then import the statement: those rows are pre-flagged as duplicates (pass 1 reference, pass 2 same day/amount/type, pass 3 ±72 h) and unchecked; new rows are checked; import adds only the selected ones; the balance changes correctly.
3. Export CSV and PDF; open both. Backup, wipe the app data, restore: all data returns.
4. Daily statement: "test alarm in 5 seconds" fires; "test send" produces a PDF (WhatsApp auto-send is verified manually on a device with the grants from `MASTER_SPEC` 5.7).

---

## PART 6. SLICES: FOUNDATION, AUTH, NOTIFICATIONS (online base)

### Slice O1: backend foundation
- **Environments:** one hosted Supabase **dev** project (needed for email and push) plus the Supabase CLI for local migration and SQL tests. `.env.example`: `SUPABASE_URL`, `SUPABASE_ANON_KEY`. Android emulators reach a local server at `http://10.0.2.2:54321`; physical devices need the hosted project or the PC's LAN IP.
- **Email:** Supabase's built-in SMTP is heavily rate-limited. Configure **custom SMTP** (Resend, Brevo, Gmail app password, etc.) in the project, or OTP/recovery emails will intermittently fail. Auth emails use 6-digit **OTP codes** (no deep links): signup confirmation, recovery, email change.
- **Migrations** (`supabase/migrations/0001…`): `profiles` (+ signup trigger, username unique citext, `must_change_credentials`), `notifications`, `device_tokens`, `notification_prefs`, helper functions. `supabase db reset` must rebuild everything from zero with seeds.
- **Client:** `supabase_flutter` init from `--dart-define`, session persisted, `core/supabase` error mapper, route guards that react to auth state.

### Slice O2: auth (login → profile)
**Mechanism reference:** `D:\PartyTracker\netlify\functions\api.ts` routes `/login` (189), `/secure-account` (345), `/resend-otp` (462), `/verify-email` (525), `/forgot-password` (592), `/reset-password` (674), profile routes (2061–2176), plus `src/pages/Login.tsx` and `SecureAccount.tsx`.
- **Signup/login/logout** with email or username (Edge Function `auth-login` resolves usernames server-side, tracks failed logins and lockout; read the legacy login route for the real limits). **Password recovery** by 6-digit OTP. **Profile edit:** display name, username (unique), password, email with re-verification, avatar.
- **Party provisioning:** `supabase/seed` script + Edge Function `party-admin-provision` create the 3 members + admin with temp passwords and `must_change_credentials = true`. First login forces **Secure Account** (new username, password, email, then email OTP) exactly as the legacy flow.
- **Inline login in tabs:** Split and Party tabs show the login UI inside the tab when logged out (both bars visible). Hisaab never requires login. Logout never touches Hisaab data.

**Acceptance:** sign up a new user with a real email, receive and enter the OTP, land in Split; log out/in with username and with email; wrong password 5 times locks (message shown); recovery by OTP; Party admin provisions a member, who completes Secure Account; kill/reopen app keeps the session; SQL tests prove a user cannot update another profile.

### Slice O3: notifications and push (build this before Split and Party)
Real device notifications are a hard requirement. Event delivery is **in-app list + realtime + push**.

**Data model**
- `public.notifications(id, user_id, module, type, title, body, entity_type, entity_id, route, payload jsonb, read_at, created_at)` (RLS: own rows; clients may only mark read).
- `public.device_tokens(user_id, token primary key, platform, device_id, updated_at)` with RPCs `register_device_token`, `unregister_device_token`.
- `public.notification_prefs(user_id, module, type, enabled)`.
- Every business RPC that should notify calls `public.notify(user_ids[], module, type, title, body, route, payload)` **inside the same transaction** (never the actor themselves; respect prefs).

**Delivery pipeline**
1. `AFTER INSERT` trigger on `notifications` calls Edge Function **`send-push`** through `pg_net` (shared-secret header, secret in Vault). Fallback: a Supabase Database Webhook configured to do the same.
2. `send-push` loads the recipient's tokens, gets an FCM **HTTP v1** access token from a service-account JSON (Edge Function secret `FCM_SERVICE_ACCOUNT_JSON`), sends `notification` + `data` (`route`, `entity_id`) with Android channel id `split`/`party`, and **deletes tokens FCM reports as unregistered**.
3. Flutter `PushService` (after login): request `POST_NOTIFICATIONS` (Android 13+), `firebase_messaging` token → `register_device_token`, refresh on `onTokenRefresh`, unregister + delete token on logout. **Foreground:** show a local notification (`flutter_local_notifications`, channels `split`, `party`) and refresh state. **Background/killed:** system shows the FCM notification; tapping it opens the app via `getInitialMessage` / `onMessageOpenedApp` and **deep-links** to `route` with go_router (login-gated routes redirect after login). Realtime subscription on the user's `notifications` rows keeps the bell badge and list live.
4. Notification center screen (Profile tab and bell icons): list, mark read, mark all read, tap to deep link; global-bar badges.

**User setup the agent must request and document in README (it cannot do these itself):**
Create a Firebase project; add an Android app with the final `<APP_ID>`; put `google-services.json` in `android/app/` (never commit if the team prefers); create a service-account key with FCM permission and set it as the Edge Function secret; use emulators with **Google Play** images (for FCM) or real phones.

**Event catalog (implement exactly; titles are examples)**
| Module | Event | Recipients | Route |
|---|---|---|---|
| Split | Friend request received | target | `/split/friends` |
| Split | Friend request accepted | requester | `/split/friends` |
| Split | Added to group | new member | `/split/groups/:id` |
| Split | Expense added / edited / deleted / restored | other participants | `/split/expenses/:id` |
| Split | Payment recorded | payee (and group) | `/split/groups/:id` |
| Split | Comment added | other participants | `/split/expenses/:id` |
| Split | Reminder ("Remind") | the debtor | `/split/friends/:id` |
| Party | Birthday person needs your vote | other 2 members | `/party/birthdays` |
| Party | Vote decision (approved/rejected) | all members | `/party/birthdays` |
| Party | IPO created / you are listed as applicant | members | `/party/ipos` |
| Party | Result recorded (allotted / not allotted), parties generated | co-applicants | `/party/dashboard` |
| Party | Claim made, awaiting your approval | members except claimer | `/party/dashboard` |
| Party | Claim approved → given, or cancelled | giver and receiver | `/party/dashboard` |
| Party | Special party declared | other members | `/party/dashboard` |
| Party | Admin override or rules change | affected members | `/party/more` |
| Party | Daily job: birthday today, allotment pending, SME profit pending | owner | per item |

**Acceptance (two devices or two emulators, users A and B):**
Insert a row via SQL for B → B sees it in-app within a few seconds (foreground), as a system notification when the app is backgrounded, and when the app is **swiped away** (killed). Tapping opens the right screen. Logging B out stops pushes to that device. Invalid token gets purged. Unit/SQL tests cover `notify()` never notifying the actor and respecting prefs.

---

## PART 7. SLICE: SPLIT (Splitwise-style; build in sub-slices)

Behavior reference is Part 8. Data model and RLS follow `MASTER_SPEC` Part 7, with the corrections below.

### Slice S1: friends (this is the flow the user will test first)
- **RPCs:** `split_find_user(query)` (exact username or email match only; returns id, display name, avatar; rate limited; never returns a list), `split_send_friend_request(target)`, `split_respond_friend_request(request_id, accept)`, `split_remove_friend`, `split_list_friends()` (with net balance per currency), `split_remind(friend_id)`.
- **Rules:** no self-request; no duplicate pending request; mutual friendship rows normalized (`user_a < user_b`); accepting creates the friendship and the hidden friend ledger used for non-group expenses.
- **Wire:** FAB **Add friend** (search by username/email → result card → "Send request"), Friends tab (list with balances, pending requests in/out with accept/decline/cancel), friend detail, Remind button.
- **Notifications:** per the Part 6 catalog.

**Acceptance (A and B on two devices, B's app killed):** A searches B by username, sends request → B's device shows a **push notification**; B taps it → Friends tab with the request; B accepts → A gets a push "B accepted"; both lists show each other; duplicate request is rejected with a clear message; SQL tests cover non-participants being unable to read the friendship.

### Slice S2: groups and expenses (core)
- Groups: create (name, type, currency, cover optional), add friends or registered users as members, **placeholder members** (name only), rename, settings (simplify debts), leave (only if the member's balance is zero), delete when all balances are zero (soft delete, restorable).
- Expense write RPC `split_save_expense(...)` is the only writer: validates membership, validates sums, **recomputes shares and debts server-side** with the same algorithm as the client preview (shared test vectors, Part 8.2), writes `expense_payers`, `expense_shares`, `expense_debts`, `expense_history`, `activity`, and notifications **in one transaction**. Optimistic concurrency: edit carries the `updated_at` it saw; a mismatch returns a conflict the UI handles.
- Split types: equal, exact, percentage, shares, adjustment; multiple payers; payer need not participate; receipt photo (private bucket).
- Wire: FAB **Add expense** (group or friend; paid by; split editor with live per-person preview and sum validation), expense detail, edit, delete, restore (undo snackbar), group detail tabs *Expenses | Balances | Totals | Members*.
**Acceptance:** 3 users in a group; one expense per split type (use Part 8.2 vectors, numbers must match to the paisa); multi-payer; edit by a different member; delete and restore; every action creates a notification for the other participants and the activity feed line; two-device realtime refresh of the open group.

### Slice S3: balances, simplify debts, settle up
- Balances RPC/view per member per currency per group, plus person-to-person across all groups and friend ledgers. Simplify-debts algorithm in `split/domain/` and mirrored in SQL (Part 8.3 vectors).
- Settle up: `split_record_payment(...)`, partial payments, suggested amount, delete/restore payment. Reflects instantly in balances, activity, and notifications ("B paid you ₹250").
**Acceptance:** run the Part 8.3 vector in a real group with the flag on and off; nets unchanged by simplification; settling every suggested transfer takes all balances to exactly zero; leaving a group with a non-zero balance is blocked.

### Slice S4: the rest of the Splitwise set
Comments (+notifications), edit history view, activity feed (per group and global, Splitwise-style sentences), search and filters, Reports tab (category/month charts, totals), CSV export, itemized bill splitting, recurring expenses (Edge Function + `pg_cron`), multi-currency with display-only converted totals (`exchange_rates` cached daily), realtime refresh, and **unregistered contacts**: adding a person who has no account by email creates a contact, sends an invite email through an Edge Function (`auth.admin.inviteUserByEmail`), and when that email signs up the contact converts into a pending friend request carrying the existing shared expenses.

---

## PART 8. SPLITWISE BEHAVIOR TO APPLY (with care)

Sources: Splitwise's own help center and app listing, and public explanations of its debt simplification ([Algorithm behind Splitwise's debt simplification](https://medium.com/@mithunmk93/algorithm-behind-splitwises-debt-simplification-feature-8ac485e97688), [Splitwise: what simplify debts does](https://splitwise.uservoice.com/knowledgebase/articles/107220-what-does-the-simplify-debts-setting-do), [App Store listing](https://apps.apple.com/app/splitwise-bill-splitter/id458023433)). Behaviors to reproduce:

1. **Groups have no admin.** Any member can add, edit or delete any expense in the group. Everyone involved gets notified; history records who changed what.
2. **Balances are per currency**, never silently merged. A person's friend balance sums across all shared groups plus non-group expenses.
3. **Simplify debts is per group and a setting.** It re-routes who pays whom **within the group only**, never changes anyone's net balance, never involves people outside the group, and never mixes currencies. A member may be told to pay someone they never directly owed. Turn it off and the raw pairwise debts show.
4. **Settle up records a payment** (it moves no money). Payments appear in the feed like expenses and can be deleted/restored.
5. **Deleting an expense** removes its effect on balances but keeps it in history and allows restore. Edits recompute everything.
6. **Leaving a group** requires a zero balance. People who left stay in history.
7. **"Remind"** sends a notification to the debtor.
8. **Activity feed sentences** read like Splitwise: "You added 'Dinner'. You owe ₹250.", "Aisha deleted 'Dinner'.", "Rahul paid you ₹400."
9. **Care points:** integer minor units always; every write atomic; server recomputes client numbers and rejects mismatches; idempotency key on create to survive retries; no user enumeration (exact-match search only); rate-limit search and requests; RLS on every table.

### 8.2 Split vectors (unit tests on both Dart and SQL must match exactly)
Largest-remainder rounding, ties broken by member id ascending. Members `a, b, c`.
- **Equal:** total 10000 → `a 3334, b 3333, c 3333`.
- **Percent:** total 1001, 50/25/25 → exact 500.5/250.25/250.25 → `a 501, b 250, c 250`.
- **Shares 2:1:1:** total 1001 → `a 501, b 250, c 250`; total 1000 → `500/250/250`.
- **Adjustment:** total 1000, adjustment `a +100`, others 0 → remainder 900 split equally → owed `a 400, b 300, c 300`. Negative remainder is invalid.
- **Exact:** shares must sum to total, else reject.
- **Debt derivation (multi-payer):** paid `a 2000, b 1000`, owed `a 1000, b 1000, c 1000` → nets `a +1000, b 0, c −1000` → `c owes a 1000`.
- **Single payer excludes own share:** paid `a 3000`, owed `a 1000, b 2000` → `b owes a 2000`.
- Algorithm: net = paid − owed; each debtor's deficit is spread across creditors in proportion to their credit, with largest-remainder rounding.

### 8.3 Simplify-debts vector
Nets `A +50, B +30, C −40, D −40` (sum 0). Greedy: largest creditor with largest debtor, transfer the minimum, repeat, tie-break by id. Expected transfers: `C→A 40`, `D→B 30`, `D→A 10`. Assert: every member's net is unchanged, transfers ≤ n−1, result deterministic.

---

## PART 9. SLICES: PARTY

**Mechanism reference:** `D:\PartyTracker\netlify\functions\api.ts` and `daily-job.ts`, `src/shared/utils.ts`, `supabase-schema.sql`, pages in `src/pages/*`. Port behavior from these functions (names and lines as of the reviewed commit):

| Behavior | Legacy location |
|---|---|
| Audit logging | `createAuditLog` (165) |
| Birthday obligation generation | `ensureBirthdayObligations` (747); **apply decision D-2** (generate on the birthday date) |
| Claim/approve state (was stored in audit logs) | `enrichObligationsWithApprovals` (793) and routes 1790, 1865, 1983; **apply D-3, D-3b** with real tables |
| Dashboard aggregation | `GET /dashboard` (866) |
| Persons add and vote (2-of-3, weak proof) | 1152, 1240 |
| IPO create, apply, result entry | 1441, 1526, 1580 |
| IPO settlement | `runIPOSettlement` (1665); **apply D-5** (per giver profit) |
| Obligations list, claim, approve, cancel, admin toggles | 1764–2033 |
| Special party | 2176 |
| Admin: persons, IPO/applications corrections, parties, members, rules, audit, export | 2236–3169; **apply D-4** (approved persons immutable) |
| History and logs | 3083–3270 |

### Slice P1: data and rules
Migrations, RLS, RPCs per `MASTER_SPEC` 6.3–6.4 (including `party.members`, `obligation_claims`, `obligation_approvals`), seed of the 3 members + admin + `rules_config`, domain ports with tests (`calculateIPOSettlement`, `calculateVotingResult`, birthday/leap-year helpers, special party yearly limit, proof strength). Shared test vectors prove Dart and SQL agree.

### Slice P2: Dashboard, IPOs, Birthdays
Wire Dashboard (totals, pending obligations by slot, needs-your-vote, awaiting-profit, upcoming birthdays), IPOs (create, **I Applied**, record result with generated-parties preview, SME profit entry), Birthdays (Add Person with proof upload to `party-proofs`, voting, strong/weak badge), with notifications from the Part 6 catalog.

### Slice P3: obligations, special party, history, rules, admin
Claim → approve (2-of-3) → given, cancel, admin override with mandatory reason, special party once per calendar year, History, Rules screen bound to live `rules_config`, Activity logs, Admin portal (members: reset password, unlock, clear email, resend OTP; parties; IPO corrections with re-settlement; rules config with version bump; audit trail with JSON diff; export). Edge Function `party-daily-job` at 09:00 IST (birthdays today, allotment reminders, SME profit reminders) writing notifications.

**Acceptance (accounts: admin + user1, user2, user3; use two devices and sign in and out):**
1. user1 adds a birthday person with an image proof; user2 and user3 get a **push**; user2 votes yes → approved; the obligation is created **on the birthday date** (simulate by running the job with a date override in a test).
2. Admin creates an SME IPO; user1 and user2 apply; user1 records "allotted, profit ₹1,500", user2 "not allotted" → obligation user1→user2 ₹100 (above threshold) is created; co-applicant gets a push.
3. user1 taps **Claim Given**; user2 and user3 get a push; user2 **Approve Given** → status given (2-of-3), user1 cannot approve own claim; cancel flow resets to pending.
4. user3 declares the special party: ₹100 obligations to the other two; the button is disabled with "Used for year …".
5. Admin overrides an obligation with a reason; the audit trail shows before/after; non-admins cannot call admin RPCs (SQL tests).

---

## PART 10. PHASE ORDER AND GATES

| Phase | Slices | Gate |
|---|---|---|
| P0 | Strip | Part 4 gate |
| P1 | H1 | acceptance script passes; widget tests for every MyMoney/Budgets/Categories/Accounts action; Dart ↔ Kotlin schema version equal |
| P2 | H2 | SMS fixtures parse; overlay or notification appears; Kotlin `SmsParserTest` green; app builds after package rename |
| P3 | H3 | statement import with dedup, exports, backup/restore verified |
| P4 | O1, O2 | auth flows verified, Secure Account works, RLS tests green |
| P5 | O3 | two-device push test (foreground, background, killed) verified |
| P6 | S1 → S4 | friend-request push test, then each sub-slice acceptance |
| P7 | P1 → P3 | the five-step Party acceptance |
| P8 | Hardening | `dart run tool/check_wiring.dart` (no flag) exits 0, all RLS tests green, empty/error/offline states, release APK builds, README lets a fresh machine and fresh Supabase project reproduce the app |

Run **one phase at a time** and stop after each report (Part 3.5). Do not "also quickly add" later phases.

---

## PART 11. WHAT TO DO WHEN BLOCKED

- A legacy behavior is unclear → read the legacy code first; if still unclear, ask the user one specific question and continue with other slices that are not affected.
- The UI lacks something a feature needs → add it in the same style and note it in the report.
- A step cannot be verified in your environment → mark `WIRED-UNVERIFIED`, list the exact manual commands and the expected result, and ask the user to run them.
- Something in `MASTER_SPEC` contradicts a working legacy behavior → keep the legacy behavior unless the decision table says otherwise, and record the choice in `docs/DECISIONS.md`.
- Never "fix" a failing test by weakening it or by special-casing its data.

---

## PART 12. GOLDEN PATH (the final end-to-end proof; run on 2 devices or emulators and record it)

1. **Fresh install** → Hisaab opens with no login; grant SMS, overlay and notification permissions.
2. **Hisaab:** add a manual expense; send the HDFC and Swiggy SMS fixtures → records appear as pending with the overlay; categorize one from the overlay; the home-screen widget updates.
3. **Statement upload:** import a bank statement PDF (with password if needed); duplicates of the SMS records are flagged; import the new rows; MyMoney and Analysis reflect them; export a PDF and CSV; back up and restore.
4. **Sign up** a Split account on device A (email OTP) and a second account on device B.
5. **Friend flow:** A finds B by username and sends a request → **B's device shows a push** (app closed); B accepts → A gets a push.
6. **Split:** A creates a group with B, adds an equal expense and a multi-payer percentage expense; B gets pushes; B edits one; balances match the vectors; simplify debts on; B settles up; balances reach zero; A deletes and restores an expense.
7. **Party:** log in as a provisioned member, complete Secure Account; add a birthday person with proof (others get pushes and vote); run an IPO with two applicants, record results, claim and approve the generated party; declare the special party; admin overrides one obligation with a reason.
8. **Logout/login** on each device; sessions persist across app restarts; logging out stops that device's pushes; Hisaab data is untouched.
9. `dart run tool/check_wiring.dart` exits 0, `flutter analyze` is clean, all tests pass, release APK builds.

If any step fails, the project is not done.
