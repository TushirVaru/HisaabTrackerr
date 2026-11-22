# UNIFIED APP: MASTER SPECIFICATION AND BUILD PROMPT
### Modules: **Hisaab** (personal ledger) · **Split** (Splitwise-style group expenses) · **Party** (friends-group agreement tracker)

> **How to use this file.** Paste the whole file into your coding agent at the start of a new, empty Flutter repo. It is the single source of truth. Build in the phases of Part 12, one phase at a time. Part 13 lists open decisions where the two source specs and the legacy code disagree; the stated default applies until you change it.

---

## PART 0. AGENT OPERATING RULES (apply in every phase)

1. Build ONE phase at a time. At the end of a phase, stop, summarize what was built and what was tested, then wait for review.
2. Do not invent features or silently change business rules. If something is ambiguous and not covered by Part 13, ask.
3. Layering is strict: **widget → controller (Riverpod) → repository → data source**. No business logic in widgets. No Supabase or SQLite calls outside `data/`.
4. All rule logic (IPO settlement, voting, birthday dates, split rounding, debt simplification, statement parsing, dedup) lives in `domain/` as pure Dart (no Flutter, no Supabase imports) with unit tests.
5. Every screen handles loading, error, empty and offline states.
6. `flutter analyze` and `flutter test` must pass before a phase is declared done.
7. No secrets in the repo. The Supabase URL and anon key come from `--dart-define`. The service-role key exists only inside Edge Functions.
8. Money: online tables store **integer minor units** (paise/cents) as `bigint`. Hisaab keeps its legacy `REAL` columns for compatibility with the Kotlin layer (see 5.2). Display formatting always goes through one shared `Money` utility.
9. All date logic for Party and for reminders uses **IST (Asia/Kolkata)**. Timestamps are stored in UTC.
10. Legacy repos are **reference only**. Copy them into `reference/hisaabtracker/` and `reference/partytracker/` (read-only, never imported) and port from there. The legacy code wins over prose when behavior is unclear, except where Part 13 says otherwise.
11. Never delete or weaken a security fix described in `reference/hisaabtracker/SECURITY_AUDIT_REPORT.md` or `SECURITY_CHECKLIST.md`.

---

## PART 1. PRODUCT OVERVIEW

One Android app, three independent modules, reached through one persistent bottom navigation bar (Hisaab · Split · Party · Profile) with a second, module-specific bar above it (see Part 2A and 3.2).

| Module | Origin | Data location | Login needed | One-line purpose |
|---|---|---|---|---|
| **Hisaab** | HisaabTracker (Flutter + Kotlin) | **Local SQLite only, never uploaded** | No | Privacy-first personal ledger: reads bank SMS, parses transactions, one-tap categorization overlay, budgets, analysis, bank-statement import, daily Gujarati PDF statement to WhatsApp, home-screen widgets. |
| **Split** | Splitwise clone (new build) | Supabase (online) | Yes (open signup) | Share expenses with friends and groups, track who owes whom, simplify debts, settle up. |
| **Party** | PartyTracker (React web, being ported) | Supabase (online) | Yes (fixed members + admin) | Enforce the "Friends Group Agreement" for 3 friends: IPO parties, birthday parties (voting), special parties, admin controls. |

### 1.1 Personas
- **Solo user (Hisaab):** wants private tracking, no account.
- **Split user:** anyone who signs up; creates groups, adds friends, adds expenses.
- **Party member:** one of exactly 3 slot members (Slot 1 Tushir, Slot 2 Darshan, Slot 3 Yash by default; names and usernames are seeded, not hard-coded).
- **Party admin:** role `admin`, slot `null`. Cannot apply to IPOs, vote, or be a giver/receiver.
- A single account can be a Split user and a Party member at the same time; Party access is granted by a row in `party.members`.

### 1.2 Platform and distribution
- **Android only** (minSdk 26, targetSdk 34). No iOS, no web, no desktop.
- Distributed as a **sideloaded APK**. Hisaab needs `READ_SMS`, `RECEIVE_SMS`, `WRITE_SECURE_SETTINGS` and an accessibility service, all of which the Play Store would reject. A future Play build would have to strip those features. That is out of scope.

---

## PART 2. TECH STACK (fixed; do not substitute)

| Concern | Choice |
|---|---|
| Framework | Flutter stable, Dart 3, Material 3, dark neon theme only (Part 2A) |
| State | `flutter_riverpod` (AsyncNotifier / Notifier, no codegen) |
| Navigation | `go_router` (one route table, auth/role guards, per-module shell routes) |
| Online backend | **Supabase only**: Auth, Postgres + RLS, RPC functions, Storage, Realtime, Edge Functions, `pg_cron` |
| Offline store (Hisaab) | `sqflite` + `path`, behind repository interfaces; same DB file is shared with Kotlin |
| Native Android | Kotlin (moved in unchanged from HisaabTracker), PDFBox-Android 2.0.27.0 |
| Files and media | `image_picker`, `file_picker`, Supabase Storage |
| Misc | `intl`, `flutter_secure_storage`, `shared_preferences`, `flutter_animate` (optional), `flutter_lints` |
| Models | Plain immutable Dart classes with `fromJson/toJson` (no freezed, no codegen) |
| Charts | One lightweight package (`fl_chart`) for Hisaab analysis and Split reports |

Removed from the legacy stack: Express/Netlify API, custom JWT, bcrypt, Nodemailer/Gmail, Cloudinary, MongoDB. Dio is not needed; all online calls go through `supabase_flutter` (RPC, queries, storage, functions).

**Visual design:** the legacy slate/indigo palette is **retired**. The whole app uses the neon-cyan-on-near-black design system in Part 2A (taken from the reference screenshot of the earlier merge attempt).

---

## PART 2A. UI/UX DESIGN SYSTEM (applies to every module)

The look is a **cyberpunk / neon HUD**: near-black canvas, a single neon-cyan accent, thin glowing outlines, rounded-square shapes, and a techno display typeface. Reference screenshot: Hisaab's "MyMoney" tab with an empty state, a glowing rounded-square "+" button, and **two stacked bottom bars**. Colors below were sampled from that screenshot unless marked *derived*.

### 2A.1 Color tokens
| Token | Value | Use |
|---|---|---|
| `bg` | `#0B0A0F` | screen background |
| `bar` | `#0F131C` | both bottom bars, cards, sheets, dialogs |
| `surfaceElevated` | `#141A24` *(derived)* | raised cards, inputs |
| `accent` | `#00F0F0` (sampled ≈ `#00F8F8`) | selected state, icons, links, glow |
| `accentFill` | `#003744` | selected-pill fill, tinted chips |
| `accentLine` | `#174046` | dividers, card borders, bar top border |
| `accentBorderSel` | `accent` at ~45% opacity (sampled ≈ `#1E777B`) | selected-pill border |
| `fabFill` | `#02AAAB` | FAB fill (with `accent` border and glow) |
| `textPrimary` | `#F1EFFC` | titles, body |
| `textSecondary` | `#9C9BA0` | subtitles, hints |
| `iconIdle` | `#565865` | unselected nav icons and labels |
| `emptyIcon` | `#E0E0E0` | empty-state illustration |
| `income` | `#19F58B` *(derived)* | credits, "you are owed" |
| `expense` | `#FF4D6D` *(derived)* | debits, errors, "you owe" (Split may use `#FF8A3D` for owe) |
| `warning` | `#FFC857` *(derived)* | warnings, special party |
| Chart palette *(derived)* | `#00F0F0`, `#FF4DD2`, `#B6FF3B`, `#FFC857`, `#9B6BFF`, `#38BDF8` | analysis and report charts |
| Party accents *(derived)* | birthdays `#FF5CA8`, IPOs `#38BDF8`, special `#FFC857` | Party cards and badges |

Radii: cards 16, dialogs 20, nav pills 16, FAB 14. Borders are 1px `accentLine`; selected or focused elements get a soft `accent` glow (`BoxShadow` blur 12–16, 30–40% alpha).

### 2A.2 Typography
The screenshot uses a **wide, squared techno face** for everything (title, subtitle, nav labels, empty-state text). It looks like Orbitron or a close relative; **confirm the exact font from the earlier project's theme or `pubspec.yaml`** and reuse it. Load it with `google_fonts` (bundle the font files so the app works offline, since Hisaab is offline-first). Letter-spacing is slightly open on subtitles and nav labels. If the wide face hurts readability for long text or dense tables (statements, expense lists, audit logs), use a clean companion face for body text only, and keep the techno face for titles, nav labels, amounts and numbers.

### 2A.3 App bar
- Centered **two-line title**: line 1 the screen name (white, ~20sp), line 2 a muted letter-spaced subtitle (for MyMoney, the current month and year, e.g. "November 2026").
- Right side: outlined `accent` icons, no filled backgrounds. MyMoney has a **calendar** (opens the month/year picker that scopes the list) and a **search** (opens an inline search field with the filter button inside it). Split and Party app bars add a notifications bell with unread badge.
- No back arrow on module root screens.

### 2A.4 Two stacked bottom bars (core of the layout)
Top to bottom, at the bottom of every screen inside a module: **FAB area → Local bar → Global bar**.
- **Global bar (lowest):** Hisaab (wallet icon), Split (people icon), Party (party-popper icon), Profile (person icon). Party is hidden for users who are not Party members (3 items then).
- **Local bar (directly above):** the active module's own sections (3.2). Profile has no local bar.
- Both bars: fill `bar`, 1px `accentLine` top border, ~56dp tall, same item style.
- **Selected item:** rounded-rect pill (radius 16) with `accentFill` background, `accentBorderSel` border, icon and label in `accent`, plus a short 2–3dp underline indicator below the label. **Unselected:** icon and label in `iconIdle`, no pill.
- Labels ~11sp, letter-spaced, single line (truncate gracefully; the screenshot shows long labels clipping, so size items for the longest label).
- Both bars stay visible on every module root screen. Pushed detail screens (expense detail, record edit, admin pages, full-screen forms) hide **both** bars.

### 2A.5 Speed-dial FAB
- **Closed:** 56dp rounded-square (radius 14), `fabFill` with a 2dp `accent` border, outer `accent` glow, white "+" icon; right-aligned, 16dp above the local bar.
- **Open (tap):** the "+" rotates 45° into "×"; a dim scrim covers the content (bars stay visible but dimmed); **four mini action buttons (40dp rounded-squares) stack upward** from the FAB, each with a short label to its left. Tapping an action closes the dial and runs it; tapping the scrim or "×" closes it. Back button closes it first.
- Staggered 150–200ms slide/fade; respect the system "reduce motion" setting.
- Built once as a shared `SpeedDialFab` widget in `core/widgets/` that takes a list of up to four `(icon, label, onTap)` actions. Per-module defaults are in 3.2.

### 2A.6 Components
- **Cards and sheets:** fill `bar`, 1px `accentLine` border, radius 16; selected or pressed gets the `accent` glow.
- **Inputs:** `surfaceElevated` fill, `accentLine` border, `accent` border and glow on focus, `expense` on error.
- **Chips and badges:** `accentFill` with `accent` text for neutral; semantic colors for status (done, pending, claimed, given).
- **Empty state:** large `emptyIcon` illustration, white title, muted one-line hint that names the next action ("Tap the + button to add your first transaction").
- **Charts:** neon chart palette on `bg`; thin 1px gridlines in `accentLine`; always label values, never color alone.
- **Dialogs and bottom sheets:** radius 20, `bar` fill.

### 2A.7 Motion and accessibility
Transitions 150–250ms, no long animations. Minimum touch target 48dp. Text contrast at least 4.5:1 (`textPrimary` on `bg` is fine; check `iconIdle` and `textSecondary` on small sizes). Status is never conveyed by color alone (add icon or text). Release builds have no debug banner.

---

## PART 3. APP ARCHITECTURE

### 3.1 Repository layout
```
lib/
  main.dart, app.dart
  core/
    config/        env (dart-define), constants
    theme/         tokens, ThemeData
    router/        go_router config, guards
    supabase/      client provider, error mapper
    errors/        Failure types
    utils/         Money, IST date helpers, validators, formatters
    widgets/       AppButton, AppTextField, StatCard, BadgeChip, EmptyState, ErrorView, LoadingView
  features/
    shell/         global bottom bar, module local-bar scaffolds, SpeedDialFab host
    auth/          data/ domain/ presentation/
    profile/       app-level profile and settings
    notifications/ shared in-app notification center
    hisaab/        data/ (sqflite repos) domain/ presentation/ platform/ (MethodChannel)
    split/         data/ domain/ presentation/
    party/         data/ domain/ presentation/
android/           Kotlin from HisaabTracker (package renamed consistently)
supabase/
  migrations/      numbered SQL, one change per file
  functions/       edge functions
  tests/           SQL RLS tests
  seed/            seed scripts (party members, rules)
reference/         read-only legacy copies
```
Each feature has `data/` (repositories, data sources), `domain/` (entities and pure logic), `presentation/` (screens, controllers, widgets). **Features never import each other.** They share only `core/`, `auth/` and `notifications/`.

### 3.2 Navigation model
There is **no launcher screen**. The app opens straight into the last-used module with **two persistent bottom bars** (visual spec in 2A.4):
- **Global bar** (outer `StatefulShellRoute.indexedStack`, one branch per item): **Hisaab · Split · Party · Profile**. Party appears only for Party members. Each branch keeps its own state when you switch.
- **Local bar** (a nested `StatefulShellRoute` inside each module branch, rendered directly above the global bar). Profile has none.
  - **Hisaab (5):** **MyMoney** (the records feed, header "MyMoney" + current month), **Analysis**, **Budgets**, **Accounts**, **Categories**. The old *Settings* tab is no longer in the bar: it moves to **Profile → Hisaab settings** (everything listed under Settings in 5.9).
  - **Split (4):** **Groups**, **Friends**, **Activity**, **Reports** (spending charts and totals). The old *Account* tab's content moves to **Profile → Split settings**.
  - **Party (5):** **Dashboard**, **Birthdays**, **IPOs**, **History**, **More** (Rules, Activity logs, My profile and Special Party, Admin portal for admins).
- **Profile tab (single screen, no local bar):** account (display name, username, email, password), notification center, **Hisaab settings**, **Split settings**, **Party settings** (members only), app info, sign out.
- **Speed-dial FAB** (2A.5) with these defaults. Other tabs get a plain single-action FAB where an "add" exists (budget, account, category), otherwise none.
  - *Hisaab / MyMoney:* **Add expense**, **Add income**, **Transfer between accounts**, **Scan today's SMS**. (Check the old code for a transfer flow; the old spec only mentions "transfers" in the Accounts screen description. If it does not exist, replace this action with **Import statement**.)
  - *Split / Groups and Friends:* **Add expense**, **Settle up**, **Create group**, **Add friend**.
  - *Party / Dashboard and IPOs:* **Add IPO**, **Record IPO result**, **Add birthday person**, **Declare special party** (members only; admins see only the actions they can use).
- **Login gating is per module and inline:** Hisaab needs no login at all (the SMS receiver and widgets keep working when the app is closed). When logged out, the Split and Party tabs show a login screen **inside the tab** with both bars still visible. A logged-in user who is not a Party member never sees the Party item. Logging out never touches Hisaab data.
- Pushed detail and form screens (record edit, expense detail, admin pages, add-person, record-result) open above the shell and hide **both** bars.
- Widget deep links `add_transaction` and `scan_sms` (Hisaab home-screen widgets) open the Hisaab branch on MyMoney; `add_transaction` also opens the add-expense form, `scan_sms` runs the SMS scan.
- Guards: `authGuard` (Split, Party), `partyMemberGuard`, `partyAdminGuard`, `mustChangeCredentialsGuard` (redirects to Secure Account).

### 3.3 Error and state conventions
- Repositories return typed `Failure` (network, auth, permission, validation, conflict, unknown).
- Controllers expose `AsyncValue<T>`. Mutations expose a command state (idle / running / success / failure).
- A shared `ErrorView` and `EmptyState` are used everywhere. Online screens show an offline banner and cached last-known data where cheap (read-through cache is optional; correctness first).

---

## PART 4. BACKEND (one Supabase project)

### 4.1 Auth strategy
- Supabase Auth, email + password, **open signup** (needed by Split).
- `public.profiles` (id → `auth.users`, `username` unique citext, `display_name`, `avatar_url`, `must_change_credentials` bool default false, `created_at`, `updated_at`). Created by trigger on signup. All signed-in users can read profiles (to find people by username or email); each user updates only their own row.
- **Username login (needed by Party):** Supabase Auth only knows email. The login screen accepts **email or username**. Both go through the Edge Function `auth-login`, which resolves a username to its email *server-side* (never returns the email to the client), signs in, tracks `failed_logins`/`locked_until` in `party.member_security` for Party members (5 failures → 15-minute lock, mirroring the legacy rule; confirm numbers in `reference/partytracker/netlify/functions/api.ts` login route), and returns the session.
- **Party first-login flow (Secure Account):** Party members and the admin are provisioned by a seed script / admin Edge Function (`party-admin-provision`) with a temporary password and `must_change_credentials = true`. On first login the app forces: new username (4–20 chars), new password (8+ chars), email address, then a **6-digit email OTP** (Supabase email OTP) to verify. No master codes, no autofill, no backdoor passwords.
- Forgot password: Supabase password-recovery email OTP (6-digit) → set new password.
- Admin member tools (Party): reset password to a temp value, unlock, clear email, resend OTP. These call the Edge Function with the service role after verifying the caller is a Party admin.

### 4.2 Schemas and RLS principles
- Schemas: `public` (profiles, notifications), `split`, `party`. **RLS enabled on every table. No `USING (true)` policies.**
- **Writes go through RPC functions** (`security definer`, `set search_path = ''`, explicit membership/role checks inside). Direct `insert/update/delete` on business tables is revoked from `authenticated`; clients read tables (RLS-filtered) and call RPCs to change data.
- Helper functions: `split.is_group_member(group_id)`, `party.is_member()`, `party.is_admin()`, `party.current_slot()`.
- Every Party admin action and every state-changing Party RPC writes to `party.audit_logs` (actor, action, entity, before, after, reason).

### 4.3 Storage buckets (private, RLS on `storage.objects`)
- `receipts` (Split expense receipts, group cover photos, avatars use a separate public-read `avatars` bucket).
- `party-proofs` (birthday proof images, audio, video). Readable only by Party members.

### 4.4 Scheduled work (Edge Functions + `pg_cron`)
| Function | Schedule | Job |
|---|---|---|
| `party-daily-job` | 09:00 IST daily | Create birthday obligations for today's birthdays; allotment reminders; SME profit reminders (every 3 days); write in-app notifications. Replaces `netlify/functions/daily-job.ts`. |
| `split-recurring` | hourly | Materialize due recurring expenses. |
| `split-fx-rates` | daily | Cache exchange rates (display conversion only). |

All jobs are idempotent (safe to run twice). Email sending is dropped; reminders become rows in `public.notifications` shown in the in-app notification center. Push (FCM) is out of scope for now but the table must carry what push would need.

### 4.5 Shared notifications
`public.notifications`: `id`, `user_id`, `module` (`party|split`), `type`, `title`, `body`, `entity_type`, `entity_id`, `payload jsonb`, `read_at`, `created_at`. RLS: user reads/updates own rows only; RPCs and Edge Functions insert. The Split and Party app bars show a bell with an unread badge, and Profile lists the same center; the bell opens the notification center; tapping a notification deep-links to the entity.

---

## PART 5. MODULE: HISAAB (offline, privacy-first personal ledger)

**Principle: zero cloud.** No Hisaab data is ever sent to Supabase or any server. No telemetry, no accounts. All data lives in `hisaab_tracker.db` in the app's protected storage.

### 5.1 Source of truth
Port from `reference/hisaabtracker`. Keep the Kotlin code **as-is**; only the package id changes (see 5.12). Split the 688-line `database_helper.dart` and 1,550-line `settings_screen.dart` into smaller units; behavior must not change.

### 5.2 Dual-access SQLite (critical constraint)
Both Flutter (`sqflite`) and native Kotlin (`SQLiteOpenHelper` in `AppDatabaseHelper.kt`) read and write **the same file**: `hisaab_tracker.db`, WAL mode, `PRAGMA foreign_keys = ON`, `synchronous = NORMAL`. Consequences:
- The Dart repositories must open the same path Kotlin uses (the app's `databases/` directory) with the same name and version.
- Any schema or migration change must be made **in Dart and Kotlin together** and the database version bumped in both.
- Amounts stay `REAL` in this DB for compatibility with Kotlin (it is a personal ledger; the integer-money rule applies to the online modules).
- The SMS receiver can write while the Flutter UI is open; use WAL and short transactions.

### 5.3 Schema
```sql
CREATE TABLE accounts (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  name TEXT NOT NULL,
  sender_ids TEXT,                 -- comma-separated SMS sender headers, e.g. "HDFCBK,HDFC"
  icon TEXT,                       -- material icon name
  opening_balance REAL DEFAULT 0.0
);
CREATE TABLE categories (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  name TEXT NOT NULL,
  icon TEXT NOT NULL,
  color TEXT NOT NULL,             -- "#RRGGBB"
  type TEXT NOT NULL,              -- 'expense' | 'income'
  sort_order INTEGER NOT NULL,
  is_hidden INTEGER DEFAULT 0
);
CREATE TABLE records (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  amount REAL NOT NULL,
  type TEXT NOT NULL,              -- 'debit' | 'credit'
  category_id INTEGER,             -- NULL while pending/unparsed
  account_id INTEGER,
  merchant TEXT,
  note TEXT,
  datetime INTEGER NOT NULL,       -- epoch milliseconds
  raw_sms TEXT NOT NULL,           -- original SMS, or "Manual Entry" / "Statement Import"
  status TEXT NOT NULL,            -- 'done' | 'pending' | 'unparsed'
  parse_confidence REAL DEFAULT 0.0,
  FOREIGN KEY (category_id) REFERENCES categories(id) ON DELETE SET NULL,
  FOREIGN KEY (account_id)  REFERENCES accounts(id)  ON DELETE CASCADE
);
CREATE TABLE merchant_category_map (
  merchant_key TEXT PRIMARY KEY,   -- lowercase normalized merchant
  category_id INTEGER NOT NULL,
  use_count INTEGER DEFAULT 1,
  FOREIGN KEY (category_id) REFERENCES categories(id) ON DELETE CASCADE
);
CREATE TABLE budgets (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  category_id INTEGER NOT NULL,
  month TEXT NOT NULL,             -- 'YYYY-MM'
  amount REAL NOT NULL,
  UNIQUE(category_id, month),
  FOREIGN KEY (category_id) REFERENCES categories(id) ON DELETE CASCADE
);
-- indexes (engineered for 1M+ rows)
CREATE INDEX IF NOT EXISTS idx_records_datetime ON records(datetime DESC);
CREATE INDEX IF NOT EXISTS idx_records_status   ON records(status);
CREATE INDEX IF NOT EXISTS idx_records_type     ON records(type);
CREATE INDEX IF NOT EXISTS idx_records_category ON records(category_id);
CREATE INDEX IF NOT EXISTS idx_records_account  ON records(account_id);
CREATE INDEX IF NOT EXISTS idx_records_amount   ON records(amount);
CREATE INDEX IF NOT EXISTS idx_budgets_month    ON budgets(month);
CREATE INDEX IF NOT EXISTS idx_categories_type_order ON categories(type, is_hidden, sort_order);
```
**Seeds.** Default account: "Primary Account", opening balance 0, icon `account_balance`. Expense categories (icon, color): Food & Drinks (restaurant, #F97316), Groceries (shopping_cart, #10B981), Shopping (shopping_bag, #EC4899), Transport & Fuel (directions_car, #06B6D4), Bills & Utilities (receipt_long, #8B5CF6), Entertainment (movie, #EAB308), Health & Medical (medical_services, #EF4444), Personal Care (spa, #F43F5E), Education (school, #3B82F6), Home & Rent (home, #64748B), Investment (trending_up, #14B8A6), Other Expense (more_horiz, #94A3B8). Income categories: Salary (account_balance_wallet, #10B981), Business (storefront, #3B82F6), Investments & Dividends (show_chart, #14B8A6), Freelance & Consulting (laptop_mac, #8B5CF6), Rental Income (real_estate_agent, #06B6D4), Gifts & Grants (card_giftcard, #EC4899), Refunds & Cashback (replay, #EAB308), Other Income (savings, #64748B). (Verify against `lib/data/seed_categories.dart` and `SeedData.kt`; they must match.)

### 5.4 Dart layer (repositories)
Replace the single `DatabaseHelper` with interfaces and sqflite implementations: `AccountRepository`, `CategoryRepository`, `RecordRepository` (query with `TransactionFilter`, paging, delete + balance recalculation, dedup verification), `BudgetRepository`, `MerchantMapRepository`, plus `BackupService` (db copy/restore). Models: `TransactionRecord`, `Category`, `Account`, `Budget`, `MerchantCategoryMap`, `TransactionFilter` (type all/debit/credit; status all/done/pending/unparsed/failed; min/max amount; categoryId; accountId; searchKeyword; `isDefault`; immutable with `copyWith`). Keep `toMap/fromMap` lossless. Account balance = `opening_balance + Σ credits − Σ debits`.

### 5.5 SMS pipeline (Kotlin, unchanged)
`SmsReceiver` (priority 999, `SMS_RECEIVED`): assemble multipart PDUs → filter (reject OTP/promo/password; require financial polarity keyword and a currency token `Rs`/`INR`/`₹`) → parse via `SmsParser` + `parser_rules.json` (HDFC, SBI, ICICI, Axis, Indian Bank patterns, plus universal heuristic fallback that avoids "Available Balance"/"Limit" amounts and extracts VPA, "to/towards", "from/by", account last-4) → insert into `records` (`pending` if parsed, `unparsed` if only an amount was found) → refresh widgets → show overlay (if `SYSTEM_ALERT_WINDOW`) or a heads-up notification with category actions.
- `parser_rules.json` stays an asset: `filters.ignore_keywords`, `debit_keywords`, `credit_keywords`, and the `senders` list.
- `SmsParserTest.kt` (JUnit) must keep passing.

### 5.6 Overlay quick-categorize
`OverlayDialogActivity` (translucent, over any app or lock screen): red `-₹amount` for expense, green `+₹amount` for income, account and merchant shown, note field with autofocus, top-8 most-used category chips (SQL aggregate). Tapping a chip sets status `done`, updates `merchant_category_map` (increments `use_count`), refreshes widgets, dismisses with an exit animation. `OverlayService` and `NotificationHelper` are the fallbacks.

### 5.7 Daily statement → WhatsApp (Kotlin, unchanged)
- `DailyStatementScheduler`: `AlarmManager.setExactAndAllowWhileIdle`, default 9:00 PM, reschedules on `BOOT_COMPLETED` and `USER_PRESENT`; if the phone was locked or a payment app was open, the send is flagged and fires on unlock.
- `PreflightChecker`: screen interactive, unlocked, no banking/UPI app in foreground.
- `PdfStatementGenerator`: native `PdfDocument`/`Canvas`, A4 595×842, 36pt margins, header with debit/credit/net badges, table (Date, Time, Category, Merchant/Narration, Account, Type, Amount), page 1 holds 22 rows, later pages 28; language `en` or `gu` (via `GujaratiTranslator`, ~250-term offline dictionary).
- `WhatsAppAutoSendService` (ephemeral accessibility service): enabled just before sending via `A11yToggler` (`WRITE_SECURE_SETTINGS`), latch waits for `onServiceConnected`, failsafe alarm at T+60s (`FailsafeReceiver`), `ACTION_SEND` PDF through `FileProvider`, auto-selects the configured contact, taps Send, presses HOME, then disables itself. **Payment-app shield:** if any UPI/banking app (Google Pay, PhonePe, Paytm, BHIM, Cred, YONO, iMobile, …) reaches the foreground, abort and disable immediately.
- ADB grants needed for hands-free mode: `pm grant <APP_ID> android.permission.WRITE_SECURE_SETTINGS` and `...PACKAGE_USAGE_STATS`.

### 5.8 Home-screen widgets (Kotlin, unchanged)
`HisaabWidgetProvider` + `HisaabDashboardWidgetProvider`, 8 sizes (1x2, 2x2, 3x2, 3x3, 4x1, 4x2, 4x3, 4x4) showing balance, today's income/expense, month stats, recent transactions, budgets (4x4) and quick actions (+Add, Scan SMS, Sync). Refreshed on `ACTION_WIDGET_REFRESH` and after every write.

### 5.9 Flutter screens
- **MyMoney (formerly Records):** app bar title "MyMoney" with the selected month and year as subtitle; **calendar icon** opens the month/year picker that scopes the feed; **search icon** opens an inline search field (merchant/note/amount, debounced) that holds the filter button with its active-filter badge. Day-grouped feed ("Today • 21 Nov", "Yesterday", "EEE, dd MMM yyyy"), summary header (expense and income for the selected month and filter), swipe-to-delete with confirmation, balance recalculation and widget refresh, tap to edit. Empty state: receipt icon, "No transactions yet", "Tap the + button to add your first transaction". The speed-dial FAB (3.2) lives here.
- **Record edit dialog:** amount, type, category, account, date, note.
- **Filter sheet:** type, status (All / Success / Needs Category / Unparsed), amount range, category, account, Reset All / Apply.
- **Analysis:** month/year picker, net-flow card (income, expense, savings), category breakdown with % bars, daily-spend trend chart.
- **Budgets:** per-category monthly budgets, progress bars (normal < 80%, warning 80–100%, exceeded > 100%), **Copy from Previous Month**.
- **Categories:** expense/income tabs, drag-reorder (persist `sort_order`), hide/show, create/edit (24-swatch color picker, 50+ icons), safe delete with reassignment of linked records.
- **Accounts:** list with live balances, create/edit (name, icon, opening balance).
- **Hisaab settings** (reached from **Profile → Hisaab settings**, not a bottom-bar tab): permission diagnostics (SMS, overlay, notifications, battery optimization, exact alarm, secure settings, usage stats, accessibility), "Scan Today's SMS", daily-statement config (toggle, phone, time, test alarm, test send), Import Bank Statement, Export CSV, Export PDF (range + language), Backup DB, Restore DB.
- **Statement import:** PDF (PDFBox, password support) or CSV; regex parser for `dd/MM/yyyy`, `dd-MMM-yyyy`, `yyyy-MM-dd`, Dr/Cr, UPI RRN, merchant cleanup; **3-pass dedup**: (1) 12-digit UPI reference, (2) same day + amount + type, (3) ±72 h window with merchant substring; duplicates pre-flagged and unchecked with an explanatory badge, new rows checked; bulk import in one tap.

### 5.10 Flutter ↔ Android MethodChannel contract
Channel: `<APP_ID>/native` (was `com.example.hisaabtracker/native`). Keep method names and payloads exactly.

`updateWidgets`→bool · `getLaunchAction`→String? (`add_transaction`, `scan_sms`) · `canDrawOverlays`/`requestOverlayPermission` · `areNotificationsEnabled` · `hasSmsPermission`/`requestSmsPermission` · `isBatteryOptimizationIgnored`/`requestIgnoreBatteryOptimization` · `openNotificationSettings` · `openAppSettings` · `exportCsvFile {content}`→Map · `backupDatabase`→Map · `restoreDatabase`→Map · `scanTodaySms`→Map · `getDailyStatementConfig`→{enabled,phone,hour,minute} · `saveDailyStatementConfig`(Map)→bool · `isAccessibilityServiceEnabled` · `openAccessibilitySettings` · `canWriteSecureSettings` · `hasUsageStatsPermission`/`openUsageStatsSettings` · `testA11yToggle {enable}` · `checkPreflight`→Map · `testSendDailyStatement {phone}`→Map · `canScheduleExactAlarms`/`openExactAlarmSettings` · `testTriggerAlarmIn5Seconds` · `exportPdfStatement {startDate,endDate,language}`→Map · `pickAndExtractPdf`→Map · `extractPdfWithPassword {uri,password}`→Map. Wrap in a typed `HisaabNativeBridge` class; no raw `invokeMethod` outside it.

### 5.11 Permissions (AndroidManifest)
`RECEIVE_SMS`, `READ_SMS`, `SYSTEM_ALERT_WINDOW`, `USE_FULL_SCREEN_INTENT`, `POST_NOTIFICATIONS`, `FOREGROUND_SERVICE` (+`_SPECIAL_USE`, `_DATA_SYNC`), `WAKE_LOCK`, `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS`, `SCHEDULE_EXACT_ALARM`, `USE_EXACT_ALARM`, `RECEIVE_BOOT_COMPLETED`, `INTERNET`, `WRITE_SECURE_SETTINGS` (`tools:ignore="ProtectedPermissions"`), `PACKAGE_USAGE_STATS`. `<queries>` for `com.whatsapp`, `com.whatsapp.w4b` and the `SEND` + `application/pdf` intent. Keep all receivers, services, widget providers and the accessibility config declared as in the reference manifest.

### 5.12 Package-id rename checklist
The package id changes the Kotlin `package` lines and directory, `applicationId` in `build.gradle`, the manifest, the MethodChannel name, the `FileProvider` authority, and the ADB commands. Do these together, then verify the bridge, SMS receiver, widgets and alarm on a real device.

### 5.13 Tests to keep and port
`security_and_parsing_test.dart` (SQL-injection payloads, XSS strings, 10,000-char fuzz, model round-trips), `transaction_filter_and_delete_test.dart`, `load_stress_test.dart` (100k) and `load_stress_test_1m.dart` (1M rows, indexed queries ≈ under 18 ms), and the Kotlin `SmsParserTest`.

---

## PART 6. MODULE: PARTY (friends-group agreement tracker, online)

### 6.1 Purpose and membership
Automates the **Friends Group Agreement** for a fixed 3-member group plus one admin, removing disputes about who owes a party ("treat" or fixed money due) after two kinds of event: IPO outcomes and birthdays, plus a yearly Special Party.
- Slots 1, 2, 3 (default Tushir / Darshan / Yash; aliases `user1..user3` are seed data only). Admin: role `admin`, slot `null`.
- Access = a row in `party.members(user_id, slot, role)`. Exactly 3 members + 1 admin in v1.
- The admin can **never** be an IPO applicant, voter, or party giver/receiver.
- Amounts are never hard-coded in the UI; they come from `party.rules_config`.

### 6.2 The agreement (business rules; implement exactly)

**IPO rules**
- **IPO-1** A party arises only when **2 or more members applied to the same company's IPO**.
- **IPO-2** An allottee owes a party to each applicant who applied but was **not allotted**. With several allottees, each independently owes each non-allotted member. **Allottees never owe each other.**
- **IPO-3** Members who did not apply are excluded from giving and receiving for that IPO.
- **IPO-4** Exactly **one** party per giver→receiver pair per company, regardless of lots or shares.
- **IPO-5 Mainboard:** fixed `mainboard_amount` (default ₹50) per recipient; no profit entry needed.
- **IPO-6 SME:** allottee enters realized **profit** after selling. Profit ≤ `sme_threshold` (default ₹1,000) → `sme_amount_below` (₹50); profit > threshold → `sme_amount_above` (₹100). Zero or negative profit → base tier. The amount is computed **per giver from that giver's own profit** (see D-5).
- Settlement runs when **every member application for that IPO has a result** (and, for SME, every allotted application has a profit entered), and at least 2 members applied. If after a correction there are 0 allotted or 0 non-allotted, delete that IPO's **pending** obligations. If amounts change, update pending ones; never touch `given` ones. Idempotent via the unique key `(kind, ref_id, year, from_user, to_user)`.

**Birthday rules**
- **BDY-1** Each member keeps their own list of people; each person belongs to exactly one owner slot. `UNIQUE(owner_slot, name)`.
- **BDY-2** Welcome party: not applicable (fixed membership).
- **BDY-3** On approval, an annual obligation of `birthday_amount` (default ₹50) is owed from the **owner** to **each other member**, due on the person's birthday every year. Feb 29 birthdays fall on Feb 28 in non-leap years. Timing: see D-2.
- **BDY-4 Special Party:** each member may declare **one per calendar year**; it instantly creates `special_party_amount` (default ₹100) from that member to each other member (ref id `special-<userId>-<year>`). Disabled until Jan 1 once used.
- **BDY-5 Voting (2 of 3):** new person starts `pending`; the **owner's YES is automatic**. One more YES from the other two → `approved`. Two NOs → `rejected` (no penalty). Owner cannot vote; each member votes once. Proof is mandatory: image/audio/video/text. **Text-only proof is flagged "Weak Proof"**; any file proof is "Strong".
- **BDY-6** Party loan facility: informal, offline, not tracked.
- **BDY-7** Immutability: an **approved** entry is permanent. No delete, owner transfer or renaming, even by the admin (see D-4 for the legacy conflict).

**Obligation lifecycle (peer approval)**
1. Generated as `pending`.
2. **Claim given:** the giver, the receiver, or the admin marks it given (see D-3).
3. **Approve given:** another member confirms. Consensus is 2-of-3: the claimer counts as the first confirmation, **one more member** approves → `given`. The claimer cannot approve their own claim. An admin approval settles immediately.
4. **Cancel claim:** any member involved in the group can dispute and reset it to `pending` (the legacy route had no auth check; add one: members and admin only).
5. **Admin override:** admin can set an obligation `given` or back to `pending`, and adjust amounts, always with a **mandatory reason** written to the audit log.

**GEN-1 Rules config:** only the admin edits it; every change increments `version` and writes a before/after audit entry.

### 6.3 Data model (`party` schema)
Port from `reference/partytracker/supabase-schema.sql` with these changes.

| Legacy table | New |
|---|---|
| `users` | **Dropped.** Identity is `auth.users` + `public.profiles`. Role and slot live in `party.members`. |
| `otps` | **Dropped** (Supabase email OTP). |
| `job_state` | **Dropped** (`pg_cron`). |
| `persons` | Keep; `owner_slot`, `proofs jsonb`, `votes jsonb`, `status`, `proof_strength`, `decided_at`. `created_by` → `auth.users`. |
| `ipos` | Keep (`name` unique, `type` mainboard/sme, `expected_allotment_date`). |
| `applications` | Keep (`UNIQUE(ipo_id,user_id)`, `status` awaiting/allotted/not_allotted, `allotment_count`, `profit`, `status_set_at`, `profit_set_at`). |
| `obligations` | Keep and **add claim state** (below). Amount stored as integer paise. |
| `rules_config` | Keep as a single row; amounts in paise. |
| `audit_logs` | Keep. |

New tables replacing the legacy "claim/approval stored in audit_logs" hack:
```sql
create table party.members(
  user_id uuid primary key references auth.users, slot int check (slot in (1,2,3)),
  role text not null check (role in ('member','admin')),
  unique(slot), check ((role='admin') = (slot is null)));
create table party.member_security(
  user_id uuid primary key references auth.users, failed_logins int default 0, locked_until timestamptz);
create table party.obligation_claims(
  id uuid primary key default gen_random_uuid(),
  obligation_id uuid not null references party.obligations on delete cascade,
  claimed_by uuid not null references auth.users, claimed_at timestamptz default now(),
  status text not null default 'active' check (status in ('active','cancelled','settled')),
  resolved_by uuid, resolved_at timestamptz);
create unique index on party.obligation_claims(obligation_id) where status='active';
create table party.obligation_approvals(
  claim_id uuid references party.obligation_claims on delete cascade,
  approver_id uuid references auth.users, approved_at timestamptz default now(),
  primary key(claim_id, approver_id));
```
Add `party.special_parties` only if admin-created "special" parties need extra metadata; otherwise they are plain `obligations` rows with `kind='special'`.

Keep the legacy CHECK constraints and indexes, and the `updated_at` triggers. Seed `rules_config` with: birthday 50, special 100, mainboard 50, SME threshold 1000, below 50, above 100, version 1.

### 6.4 RPC contract (replaces ~60 Express routes)
Every RPC checks `auth.uid()`, membership/admin where needed, and writes `audit_logs` for state changes.

| Area | RPCs |
|---|---|
| Dashboard | `party_dashboard()` → pending obligations grouped by slot, group total, awaiting-profit counts, upcoming birthdays (next 6, with days-until), persons needing my vote, recent IPOs with applications and parties |
| Persons | `party_add_person(...)`, `party_vote_person(person_id, vote)` (also generates obligations on approval), reads via RLS-filtered selects |
| IPOs | `party_create_ipo`, `party_apply_ipo(ipo_id)`, `party_update_application(id, status, allotment_count, profit)` (owner only; triggers settlement check), internal `party_run_ipo_settlement(ipo_id)` |
| Obligations | `party_claim_given`, `party_approve_given`, `party_cancel_claim`, `party_declare_special_party()` |
| Profile | via Supabase Auth + `profiles` (display name, username, password, email with re-verification) |
| Admin | `party_admin_add_person` / `edit_person` / `delete_person` (pending/rejected only, D-4), `party_admin_decide_person`, `party_admin_edit_ipo`, `party_admin_add_application`, `party_admin_correct_application` (+ re-settle), `party_admin_delete_application`, `party_admin_delete_ipo`, `party_admin_settle_ipo`, `party_admin_set_obligation_status(id, status, reason)`, `party_admin_create_party` / `edit_party` / `delete_party` (manual special parties), `party_admin_update_rules(...)`, `party_admin_export_data()`; member management through the Edge Function (reset password, unlock, clear email, resend OTP) |
| History/logs | `party_history(filters)`, `party_logs(...)` (members see non-sensitive activity, admin sees audit trail) |

The legacy `api.ts` is the behavioral reference for each route; read the route before writing the RPC.

### 6.5 Domain logic to port (pure Dart + tests)
From `src/shared/utils.ts`: `calculateIPOSettlement`, `calculateVotingResult`, `getNextBirthday` (leap-year aware), `getDaysUntilBirthday`, `isBirthdayBetween`, `canDeclareSpecialParty`, `validateProofStrength`, `isNameUnique`, `formatCurrency`, `getTodayIST`. The server RPCs implement the same rules in SQL; the Dart copies are used for previews (for example the "generated parties" breakdown after recording a result) and are covered by the same test vectors as the SQL. Test cases must include: 2 applicants with 1 allotted; 3 applicants with 2 allotted; all allotted; none allotted; SME profit exactly at threshold; negative profit; Feb 29 in leap and non-leap years; vote sequences YES/NO/NO etc.

### 6.6 Screens
- **Auth screens:** Login (email or username + password, no hints), Forgot Password (username → 6-digit OTP + new password), **Secure Account** (forced when `must_change_credentials`: new username 4–20, password 8+, email, 6-digit OTP).
- **Dashboard:** greeting with slot, refresh, **Group Total Outstanding** banner, Birthday Obligations card (pink accent: count and ₹), IPO Obligations card (sky-blue accent), both as neon-outlined cards per 2A.6, **Needs Your Vote** section, **Awaiting Profit Entry** warning, obligation rows (debtor → creditor, amount, event tag such as "Swiggy IPO" or "Rahul's Birthday", actions Claim Given / Approve Given / Cancel Claim with approval progress), upcoming-birthdays carousel (6 items; "Today! 🎂", "Tomorrow", "In N days").
- **Birthdays:** filter tabs (Slot 1, 2, 3, Pending Approvals), **Add Person** sheet (name, day 1–31, month 1–12, optional year, "date is common knowledge", proof picker or text; banner "Text-only proof will be flagged as Weak Proof"), voting card (name, owner badge, date, proof preview, Strong 🛡️ / Weak ⚠️ badge, YES/NO avatar chips, Approve in green and Reject in red).
- **IPOs:** list of IPOs, **I Applied**, applied IPOs grouped by company with status chips (Awaiting ⏳, Allotted ✅, Not Allotted ❌), **Record Result** modal (status; for SME + allotted also profit and lot count) that shows the generated parties breakdown. IPOs are entered manually or from an admin-curated catalog; **the legacy `liveIpo.ts` list is hard-coded sample data and must not be ported** (see D-6).
- **History:** chips (All, IPO, Birthday, Special, Given/Settled, Rejected candidates), search by member or company, expanded cards (date settled, amount, giver, receiver, audit reference).
- **Rules:** full agreement text (IPO-1..6, BDY-1..7, GEN-1) with **live amount chips** bound to `rules_config`, plus config version and last-amended time.
- **My profile (Party)** (under the **More** tab; account-wide fields also appear in the global Profile tab): avatar with slot badge, change username/password/email, **Declare Annual Special Party (₹100)** with confirmation; when used: "Used for year 2026. Resets on Jan 1, 2027."
- **Activity logs:** member-visible log with download.
- **Admin portal** (admin only): Members (failed logins, unlock, reset password, clear email, resend OTP), Parties (toggle pending/given, adjust amounts, with reason), IPO corrections (edit status/profit, re-run settlement, add/delete applications, delete IPO), Rules config form, Audit trail (searchable, expandable JSON diff), Data export.

### 6.7 Scheduled job (replaces `daily-job.ts`)
Port exactly three behaviors from `reference/partytracker/netlify/functions/daily-job.ts`: (1) birthday obligations on the birthday date, Feb 29 handled; (2) allotment-result reminders for applications still `awaiting` from the expected allotment date; (3) SME profit reminders every 3 days for allotted applications with no profit. Output is in-app notifications (deduplicated by type + reference + day), not email.

### 6.8 Proof storage
Birthday proofs (image, audio, video, text) upload to the `party-proofs` bucket; `persons.proofs` stores `{kind, path|text}`. Replaces Cloudinary. Enforce size limits client- and server-side.

---

## PART 7. MODULE: SPLIT (Splitwise-style shared expenses, online, open signup)

Reference: Splitwise's published feature set (App Store listing and review sources: groups and private friendships, any currency, equal/exact/percent/share splits, multiple payers, simplify debts, settle up, comments, edit history, restore deleted items, recurring bills, activity feed, notifications, CSV export, itemized receipts, charts). Splitwise's paywall, ad model and daily expense cap are **not** replicated: every feature below is free. Payment-provider integrations (Venmo, PayPal, Paytm) are out of scope; settling means **recording** a payment.

### 7.1 Concepts
- **People:** registered users, found by username or email; **placeholder members** (name only, no account) can be added to a group and later claimed by a real user.
- **Friends:** a mutual relationship (request → accept) that enables non-group expenses and a person-to-person balance across all groups.
- **Groups:** type `home | trip | couple | other`, default currency, optional cover photo, `simplify_debts` flag. **Groups have no admin**: any member can add, edit and delete any expense (matches Splitwise). Group creator may delete the group only when all balances are zero.
- **Expense:** description, date, category, notes, optional receipt, one currency, total, one or more **payers**, and a **split** among participants. An **IOU** is just an exact-split expense with a shortcut UI.
- **Payment (settlement):** a recorded transfer from one person to another in a currency, optionally in a group.
- Everything is **per currency**; balances never mix currencies unless showing an optional converted total.

### 7.2 Money rules
- Amounts are `bigint` minor units with a per-currency exponent table (INR 2, USD 2, JPY 0, KWD 3, …).
- **Shares must always sum exactly to the total.** Distribute remainders with the **largest-remainder method**, tie-broken deterministically by user id, so repeated calculation gives identical results (client preview and server RPC use the same algorithm and the same test vectors).
- Split types: **equal** (chosen participants), **exact amounts** (must sum to total), **percentages** (must sum to 100), **shares** (e.g. 2:1:1), **adjustment** (per-person +/- amounts applied, remainder split equally). Payer need not be a participant. **Multiple payers** allowed (paid amounts must sum to total).
- Store the original input (percent / shares / adjustment) in `expense_shares.input_*` so editing reloads exactly what was entered.

### 7.3 Data model (`split` schema; key tables)
```sql
create table split.groups(
  id uuid primary key default gen_random_uuid(), name text not null,
  type text not null default 'other' check (type in ('home','trip','couple','other')),
  default_currency char(3) not null default 'INR', simplify_debts boolean default true,
  cover_path text, created_by uuid references auth.users, created_at timestamptz default now(),
  deleted_at timestamptz);
create table split.group_members(
  id uuid primary key default gen_random_uuid(), group_id uuid references split.groups on delete cascade,
  user_id uuid references auth.users, placeholder_name text,
  joined_at timestamptz default now(), left_at timestamptz,
  check ((user_id is null) <> (placeholder_name is null)));
create table split.invites(
  id uuid primary key default gen_random_uuid(), group_id uuid references split.groups on delete cascade,
  email text, code text unique, created_by uuid, expires_at timestamptz, accepted_by uuid);
create table split.friendships(
  user_a uuid, user_b uuid, status text check (status in ('pending','accepted')),
  requested_by uuid, primary key(user_a,user_b), check (user_a < user_b));
create table split.expenses(
  id uuid primary key default gen_random_uuid(), group_id uuid references split.groups,
  description text not null, total bigint not null check (total > 0), currency char(3) not null,
  expense_date date not null, category text, notes text, receipt_path text,
  split_type text not null, created_by uuid, created_at timestamptz default now(),
  updated_by uuid, updated_at timestamptz, deleted_at timestamptz, recurring_id uuid);
create table split.expense_payers(expense_id uuid references split.expenses on delete cascade,
  member_id uuid, paid bigint not null, primary key(expense_id, member_id));
create table split.expense_shares(expense_id uuid references split.expenses on delete cascade,
  member_id uuid, owed bigint not null, input_percent numeric, input_shares numeric,
  input_adjust bigint, primary key(expense_id, member_id));
-- derived by the write RPC so balances are exact and queries are cheap:
create table split.expense_debts(expense_id uuid references split.expenses on delete cascade,
  debtor uuid, creditor uuid, amount bigint not null check (amount > 0),
  primary key(expense_id, debtor, creditor));
create table split.settlements(
  id uuid primary key default gen_random_uuid(), group_id uuid references split.groups,
  from_member uuid, to_member uuid, amount bigint not null check (amount > 0),
  currency char(3) not null, paid_on date not null, method text, note text,
  created_by uuid, created_at timestamptz default now(), deleted_at timestamptz);
create table split.expense_history(id uuid primary key default gen_random_uuid(),
  expense_id uuid, editor uuid, changed_at timestamptz default now(), before jsonb, after jsonb);
create table split.comments(id uuid primary key default gen_random_uuid(),
  expense_id uuid references split.expenses on delete cascade, user_id uuid, body text not null,
  created_at timestamptz default now(), deleted_at timestamptz);
create table split.activity(id uuid primary key default gen_random_uuid(), group_id uuid,
  actor uuid, type text not null, entity_id uuid, payload jsonb, created_at timestamptz default now());
create table split.recurring_expenses(id uuid primary key default gen_random_uuid(),
  group_id uuid, template jsonb not null, interval text check (interval in ('weekly','fortnightly','monthly','yearly')),
  next_run date not null, ends_on date, active boolean default true, created_by uuid);
create table split.exchange_rates(base char(3), quote char(3), rate numeric not null,
  as_of date not null, primary key(base, quote, as_of));
```
`member_id` references `group_members.id` so placeholders work; for non-group (friend) expenses use a per-friendship pseudo-group (a hidden group with `type='other'`, flagged `is_friend_ledger`) so all expense logic stays uniform. Placeholder claim = an RPC that re-points the member row to the real `user_id` after invite acceptance.

### 7.4 Balances and debt simplification
- **Net per member per currency per group:** `Σ paid − Σ owed + Σ settlements_out − Σ settlements_in` (exposed as a view/RPC `split_group_balances(group_id)`).
- **Person-to-person balance** (friends screen, across all groups and friend ledger): from `expense_debts` minus settlements between the pair.
- **Simplify debts** (per group, per currency, when the flag is on): compute each member's net, repeatedly match the largest creditor with the largest debtor, transfer `min(credit, debt)`, until all nets are zero. Properties that tests must assert: every member's net is **unchanged** by simplification; the number of transfers is ≤ n−1; the result is deterministic (stable tie-break). The algorithm is pure Dart in `split/domain/` and mirrored in SQL for the server view; both share test vectors. When off, show raw pairwise debts.
- Settling up creates a `settlements` row, immediately reflected in balances and the activity feed.

### 7.5 Features (all required)
1. **Auth and profile:** open signup/login, display name, avatar, default currency.
2. **Groups:** create (name, type, currency, cover photo), member management, invite by username, email or share code/link, placeholder members, rename, edit settings, leave (only with zero balance), delete and **restore deleted groups**.
3. **Friends:** add by username/email, accept/decline, friend list with net balance (per currency) across everything, **remind** (creates an in-app notification), friend-only expenses.
4. **Add/edit expense:** all split types, multiple payers, category, notes, date, receipt photo, currency. Live validation (sums), live preview of each person's share. **Edit history** per expense (who changed what). **Soft delete + restore** with activity entry.
5. **Itemize receipt (manual):** split a bill by line items, each item assigned to one or more people, tax/tip shared proportionally; result feeds an exact-split expense. OCR scanning is a later add-on, not required.
6. **Settle up:** record payment (amount, date, method note), partial payments, settle-all suggestion per person/group, delete/restore payment.
7. **Balances UI:** group screen header ("You owe / You are owed"), per-member balances, simplified-debts view, "who should pay next" hint (member with the largest negative balance for the group).
8. **Comments** on expenses with timestamps and soft delete.
9. **Activity feed:** per group and global, with human-readable lines ("Aisha added 'Dinner' · you owe ₹250"), pagination.
10. **Notifications (in-app):** expense added/edited/deleted, payment recorded, added to group, friend request, reminder.
11. **Search and filters:** by description, group, person, category, date range, amount range, currency.
12. **Reports:** spending by category and by month (charts), group totals, "total you paid" vs "your share".
13. **Export:** CSV per group or all; JSON backup of your Split data.
14. **Recurring expenses:** weekly, fortnightly, monthly, yearly; edit or stop; generated by `split-recurring`.
15. **Multi-currency:** any ISO currency per expense; balances separate per currency; optional **display-only** converted total using cached `exchange_rates`. Never auto-merge currencies in stored balances.
16. **Realtime:** open group and activity screens update live through Supabase Realtime; fall back to pull-to-refresh.
17. **Offline (stretch, Phase 5):** queue expense creation while offline and sync with idempotency keys.

### 7.6 Screens
- **Groups tab:** list with per-group balance chip, "Settled up" state. The speed-dial FAB (3.2) offers Add expense, Settle up, Create group, Add friend. **Group detail** (pushed, both bars hidden): header with cover, balance summary, tabs *Expenses | Balances | Totals | Members*, add-expense button, overflow (settings, export, simplify toggle, leave, delete).
- **Friends tab:** friends with balances, add friend, invitations.
- **Activity tab:** global feed with filters.
- **Reports tab:** spending by category and by month, group totals, total paid vs your share.
- **Profile → Split settings** (replaces the old Account tab): default currency, notification settings, CSV/JSON export, backup.
- **Add expense:** description, amount + currency, "paid by" (single or multiple), "split" (type picker, participant checkboxes, per-type inputs), date, category, notes, receipt, save. **Expense detail:** breakdown, comments, history, edit, delete/restore.
- **Settle up:** pick payer/payee, amount (prefilled with the suggested amount), date, note.

### 7.7 Security (RLS)
- Group data is readable/writable only by current members (`split.is_group_member`). Friend-ledger data only by the two friends. Profiles readable by any signed-in user; no table is readable by `anon`.
- All writes through RPCs that recompute shares and `expense_debts` server-side; the client's computed numbers are advisory and **rejected if they disagree**.
- Receipts live in a private bucket; storage policies tie access to group membership.

---

## PART 8. CROSS-MODULE FEATURES

### 8.1 Shell summaries
There is no launcher. The persistent bars (2A.4) are the entry point. Small live badges on the **global bar** items: Hisaab (count of records needing a category, read locally), Split (unread notifications), Party (pending votes plus obligations awaiting your action, members only). Badges never block navigation and must not trigger network calls while Split or Party is logged out.

### 8.2 Profile tab (app-level profile and settings)
This is the global **Profile** tab (2A.4, 3.2), a single scrollable screen with sections: Account, Notifications, Hisaab settings, Split settings, Party settings (members only), About. Contents: display name, avatar, username, email (re-verification), change password, default currency (Split), notification preferences (per module, per type), data export (Split JSON, Party export for admins, Hisaab backup shortcut), sign out, delete account (Split data removal rules documented; Hisaab local data is untouched and clearly labeled as device-only). Shows app version and build flavor.

### 8.3 Notification center
Single list across Split and Party with filters, mark-read, deep links to the entity. Hisaab's own Android notifications (categorize prompts, daily statement) stay native and separate.

### 8.4 Privacy statement (shown on first launch)
Hisaab data never leaves the phone. Split and Party data is stored in the project's Supabase database and visible only to the people in the relevant group or the Party members. No analytics or ad SDKs.

---

## PART 9. SECURITY REQUIREMENTS

- **No `USING (true)` RLS.** Each table has explicit select policies; writes via RPC only. Add an SQL test per table proving a non-member cannot read or write.
- **Party legacy gap to fix:** the old schema's "service role" policies were permissive and the API was the only gate; the new design enforces membership in the database.
- RPCs are `security definer` with `set search_path = ''` and validate `auth.uid()` and role on every call; never trust a user id from the client.
- Supabase anon key in the app is fine; the service-role key only in Edge Functions' secrets.
- Login lockout (Party) and Supabase's own rate limits; OTP attempts limited; OTP codes expire.
- Passwords and sessions: session stored by `supabase_flutter` in secure storage; no password ever logged.
- Proof and receipt buckets private; short-lived signed URLs only.
- Hisaab: keep every fix in `SECURITY_AUDIT_REPORT.md`; SQL always parameterized; parser fuzz tests stay green. The accessibility service remains ephemeral and the payment-app shield stays.
- No logging of SMS bodies, transaction data, or tokens to any remote service.

## PART 10. PERFORMANCE REQUIREMENTS

- Hisaab: indexed queries on 1M rows stay in the tens of milliseconds (benchmark kept). Lists page with keyset pagination (`datetime < ?`), never load all rows.
- Split/Party lists: paginate (50 per page); balances computed in SQL (views/RPC), not in Dart loops over all expenses.
- Cold start to the first screen under 2 seconds on a mid-range Android device; Hisaab opens without waiting on network or Supabase init.

## PART 11. TESTING STRATEGY

| Layer | What | Tool |
|---|---|---|
| Domain (Dart) | IPO settlement, voting, birthday math, Feb 29, split rounding (largest remainder), all five split types, debt simplification invariants, statement parser, 3-pass dedup, SMS parser (Dart-side helpers) | `flutter test` |
| Kotlin | `SmsParserTest` (all banks, OTP/promo rejection, balance-vs-amount confusion) | JUnit |
| SQL | RLS per table (non-member denied), RPC authorization (wrong role denied), settlement idempotency, claim/approve state machine, admin-cannot-apply, double-vote blocked | SQL scripts in `supabase/tests/` (pgTAP or plain assertions) |
| Parity | SQL and Dart implementations of settlement, rounding and simplification produce identical outputs for shared vectors in `test_vectors/*.json` | `flutter test` + SQL test |
| Stress | 100k and 1M Hisaab rows; 10k-expense Split group balance query | existing benchmarks + new SQL benchmark |
| Widget | smoke test per module's main screen with fake repositories | `flutter test` |
| Manual device checklist | SMS → overlay → categorize; widgets; exact alarm after reboot; WhatsApp dispatch; login, OTP; two-device Split realtime | documented in README |

---

## PART 12. BUILD PHASES (run one at a time; each ends with review)

**Phase 0. Scaffold.** Project, `core/` (theme, router with guards, Supabase init via `--dart-define`, errors, Money, IST helpers, shared widgets), the **neon theme and tokens (2A)** with the bundled font, the **global bar + nested local bars + placeholder screens** for all three modules (Party hidden unless member), the reusable **`SpeedDialFab`** with the four default actions per module, `supabase/` folder, `reference/` copies, CI-style script running analyze + test.
*Done when:* the app runs and visually matches the reference screenshot (two stacked bars with the pill selected state, glowing rounded-square FAB that expands into four actions, centered two-line app bar with calendar and search icons, empty-state screen); switching global tabs preserves each module's local tab; analyze clean.

**Phase 1. Hisaab port.** Section 5 end to end: repositories over the shared DB, all screens, native bridge wrapper, Kotlin moved in with the package rename (5.12), tests ported.
*Done when:* every screen works offline; Dart and Kotlin tests pass; on a real device SMS → overlay → category works, widgets refresh, daily alarm survives reboot, statement import with dedup works, 1M benchmark still meets target.

**Phase 2. Auth, profiles, notifications.** Migrations for `profiles`, `notifications`; signup, login (email or username via `auth-login`), logout, password recovery with 6-digit OTP, profile edit, route guards, notification center shell.
*Done when:* a new user signs up and sees the inline login replaced by the Split and Party content; username login works; RLS tests pass; Hisaab still works with no login.

**Phase 3. Party.** Migrations + RLS + RPCs (6.3, 6.4), seed script (3 members + admin + rules), `party-admin-provision`, Secure Account flow, domain ports with shared test vectors, screens in this order: Dashboard, IPOs, Birthdays, History, Rules, Profile, Admin, Activity logs; storage for proofs; `party-daily-job`.
*Done when:* with three member accounts and one admin: full IPO flow (apply → results → obligations → claim → approve → given), SME tiering, birthday add → vote → approved → obligation on the right date, special party once per year, admin override with reason, all audited; SQL tests green.

**Phase 4. Split.** In order: groups and members (with placeholders and invites) → expenses with all split types and server-side recompute → balances and simplify debts → settle up → friends and non-group expenses → activity, comments, edit history, restore → receipts and itemize → search, reports, CSV/JSON export → recurring and FX → realtime → notifications.
*Done when:* 3+ test users run a trip: multi-payer and each split type, simplified balances equal the unsimplified nets, settle up brings all balances to zero, deleted expense restores, two devices see live updates, RLS tests green.

**Phase 5. Hardening and release.** Complete RLS pass, empty/error/offline states everywhere, performance checks (Part 10), optional offline queue for Split, release signing, README (Supabase setup, migrations, `--dart-define` values, seeding, building the APK, ADB grants for Hisaab, device checklist).
*Done when:* clean install from README works on a fresh device and Supabase project.

---

## PART 13. OPEN DECISIONS AND SOURCE CONFLICTS (defaults apply until you change them)

| ID | Conflict or gap | Evidence | Default |
|---|---|---|---|
| **D-1** | Party spec says "Dio + REST + JWT" and also "or Supabase"; earlier planning chose Supabase-only. | Party spec §4–5 | **Supabase only.** No REST layer. |
| **D-2** | Birthday obligation timing. Spec BDY-3: generated **on the birthday date** each year. Legacy `ensureBirthdayObligations()` creates the current year's obligation **immediately at approval**, and the daily job also creates on the date. | `api.ts` vs spec | **Follow the spec:** create on the birthday date (daily job). Do not back-date at approval. |
| **D-3** | Who may claim "given". Spec: the debtor claims. Legacy allows giver, receiver or admin. | spec §2.3 vs `claim-given` | **Giver, receiver or admin** (legacy). |
| **D-3b** | Approval count. Legacy requires 2 approvals counted from any member, and the claimer could approve their own claim. | `approve-given` | **2-of-3 consensus:** claimer is the first confirmation, one other member approves, claimer cannot self-approve, admin settles immediately. |
| **D-4** | BDY-7 says approved entries are immutable "even by the admin", but legacy has admin edit/delete routes for persons. | spec vs `api.ts` admin routes | **Immutable once approved.** Admin may edit/delete only `pending` or `rejected` entries, with audit. |
| **D-5** | SME amount. Spec: per giver from that giver's own profit. Legacy `runIPOSettlement` uses `allotted[0].profit` for everyone. | spec IPO-6 vs code | **Per giver, own profit** (spec). |
| **D-6** | Party spec shows a "Live Market Feed" of upcoming IPOs; the legacy `liveIpo.ts` is a hard-coded sample list plus an unverified API call. | `src/lib/liveIpo.ts` | **Manual IPO entry** now; optional admin-curated catalog later. No scraping or unverified API. |
| **D-7** | Legacy emails (OTP, reminders) via Gmail SMTP. | `api.ts`, `daily-job.ts` | OTP via Supabase Auth email; reminders become in-app notifications. Push later. |
| **D-8** | Party "claim/approval" state was stored in `audit_logs` rows. | `api.ts` helpers | Replaced by `obligation_claims` + `obligation_approvals` tables (6.3). |
| **D-9** | User asked for "different database" for Split, same organization. Planning chose one project with separate schemas. | conversation | **One Supabase project, schemas `split` and `party`**, one login. Switch only if you want two projects (doubles auth work). |
| **D-10** | Package id is currently `com.example.hisaabtracker`. | manifest | Choose your final id before Phase 1; set as `<APP_ID>` everywhere (5.12). |
| **D-11** | Lockout numbers (attempts, duration) not confirmed in this spec. | login route | Read `api.ts` login route and replicate; fallback 5 failures / 15 minutes. |
| **D-12** | Dedicated email for Split signup vs Party's username login. | design | Everyone has an email in Supabase; Party usernames resolve server-side. |
| **D-13** | Navigation. Earlier plan: launcher screen and one bar per full-screen module. Your reference screenshot shows **two persistent stacked bars** (global + local). | screenshot | **Screenshot wins:** no launcher; global bar (Hisaab, Split, Party, Profile) + local bar per module (3.2, 2A.4). |
| **D-14** | Hisaab had 6 tabs (incl. Settings); the screenshot's local bar shows 5 (MyMoney, Analysis, Budgets, Accounts, Categories). | screenshot | Settings moves to **Profile → Hisaab settings**. Split's Account tab likewise moves to Profile; Split gets a Reports tab. Party's special-party and rules live under **More**. |
| **D-15** | The four speed-dial actions per module are not defined by you, only drawn as four buttons. | sketch | Defaults in 3.2 (Hisaab: expense, income, transfer, scan SMS; Split: expense, settle up, group, friend; Party: add IPO, record result, add birthday person, special party). Change freely. |
| **D-16** | Typeface not identifiable from a screenshot. | screenshot | Looks like Orbitron or similar; the agent must confirm from your earlier project's theme and reuse it (2A.2). |
| **D-17** | Neon income/expense/warning/chart colors are not visible in the screenshot. | screenshot | Derived values in 2A.1 (marked *derived*); adjust to taste. |

## PART 14. ENVIRONMENT AND CONFIG

`--dart-define=SUPABASE_URL=...`, `--dart-define=SUPABASE_ANON_KEY=...`, optional `--dart-define=ENV=dev|prod`. Edge Function secrets: `SUPABASE_SERVICE_ROLE_KEY`, `APP_URL`. Seed script reads member usernames, display names, temp passwords and admin credentials from a git-ignored `.env`. Build: `flutter build apk --release --dart-define=...`.

## PART 15. OUT OF SCOPE (v1)

iOS, web, desktop, Play Store release, push notifications (FCM), payment-provider integrations, receipt OCR, syncing Hisaab data to any server, bank/account aggregation, ads or paywalls.

## PART 16. DEFINITION OF DONE (whole project)

All five phases accepted; `flutter analyze` clean; every test layer in Part 11 green; RLS tests prove no cross-user leakage; Hisaab works fully offline with no account; a README lets a fresh machine and fresh Supabase project reproduce the app; every Part 13 decision is either confirmed or updated in this document.
