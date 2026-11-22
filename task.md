# Unified Flutter App Implementation Tasks & Roadmap

This document outlines the master roadmap, architecture, and completion status for the unified Flutter application (Hisaab, Split, and Party modules).

---

## 1. Core Architecture
- **Tech Stack**: Flutter 3.x, Riverpod (AsyncNotifier, zero codegen), GoRouter with module shells and guards, Supabase.
- **Design System**: Master tokens (`#0F172A` background, `#1E293B` surface, `#334155` border, `#6366F1` primary, `#10B981` income, `#EF4444` expense, card radius 16, dialog radius 20).
- **State Management**: Riverpod for UI/Logic separation (Widget → Controller → Repository/Service → Data Source).
- **Database**: 
  - Hisaab: Local SQLite only (`hisaab_tracker.db` in WAL mode, zero cloud sync).
  - Split & Party: Supabase Postgres (Online, schemas `split` and `party`, strict RLS, Security Definer RPCs).

---

## 2. Phase Completion Summary

### ✅ Phase 0: Scaffold & Core Foundation
- Shared tokens ([app_colors.dart](file:///d:/HT-GH-PT/lib/core/theme/app_colors.dart)) and dark theme ([app_theme.dart](file:///d:/HT-GH-PT/lib/core/theme/app_theme.dart)).
- Pure Dart `Money` utility with integer minor units & exponent table ([money.dart](file:///d:/HT-GH-PT/lib/core/utils/money.dart)).
- Pure Dart `ISTDateTime` (UTC+5:30) with leap-year birthday logic ([ist_date_time.dart](file:///d:/HT-GH-PT/lib/core/utils/ist_date_time.dart)).
- Shared UI components: `AppButton`, `AppTextField`, `StatCard`, `BadgeChip`, `EmptyState`, `ErrorView`, `LoadingView`.
- Config environment with `--dart-define` & `.env` fallback ([env.dart](file:///d:/HT-GH-PT/lib/core/config/env.dart)).
- Master Launcher screen with module cards and unread badge ([launcher_screen.dart](file:///d:/HT-GH-PT/lib/features/launcher/presentation/launcher_screen.dart)).

### ✅ Phase 1: Hisaab Module (Offline Personal Ledger)
- Local SQLite database only (`hisaab_tracker.db`, WAL mode, dual-access with Kotlin layer).
- Repositories: `AccountRepository`, `CategoryRepository`, `RecordRepository`, `BudgetRepository`.
- Screens: Records with day-grouped feed, Add Transaction, Analysis, Budgets, Categories, Accounts.
- Untouched and preserved in full compatibility with native Android layer.

### ✅ Phase 2: Auth, Profiles & Notifications
- Migration: [001_initial_auth_schema.sql](file:///d:/HT-GH-PT/supabase/migrations/001_initial_auth_schema.sql) (`citext` usernames, `public.profiles`, `public.notifications`, RLS, triggers).
- Edge Function: [auth-login](file:///d:/HT-GH-PT/supabase/functions/auth-login/index.ts) (server-side username resolution & lockout).
- Screens:
  - [login_screen.dart](file:///d:/HT-GH-PT/lib/features/auth/presentation/screens/login_screen.dart) (email or username login).
  - [signup_screen.dart](file:///d:/HT-GH-PT/lib/features/auth/presentation/screens/signup_screen.dart) (open signup for Split).
  - [forgot_password_screen.dart](file:///d:/HT-GH-PT/lib/features/auth/presentation/screens/forgot_password_screen.dart) (6-digit OTP recovery).
  - [secure_account_screen.dart](file:///d:/HT-GH-PT/lib/features/auth/presentation/screens/secure_account_screen.dart) (forced Party first-login flow).
  - [profile_screen.dart](file:///d:/HT-GH-PT/lib/features/profile/presentation/screens/profile_screen.dart) (account settings, display name, password change, default currency).
  - [notifications_screen.dart](file:///d:/HT-GH-PT/lib/features/notifications/presentation/screens/notifications_screen.dart) (in-app notification center with module filtering).
- Route guards: `authGuard`, `partyMemberGuard`, `mustChangeCredentialsGuard`.

### ✅ Phase 3: Party Module (Friends Group Agreement)
- Migration: [002_party_schema.sql](file:///d:/HT-GH-PT/supabase/migrations/002_party_schema.sql) (Party schema, members, obligations, claims, consensus approvals, audit logs, RPCs).
- Seed & Storage: [party_seed.sql](file:///d:/HT-GH-PT/supabase/seed/party_seed.sql) (`rules_config`, private `party-proofs` bucket).
- Scheduled Job: [party-daily-job](file:///d:/HT-GH-PT/supabase/functions/party-daily-job/index.ts) (09:00 IST birthday obligations & reminders).
- Domain Logic: [party_logic.dart](file:///d:/HT-GH-PT/lib/features/party/domain/party_logic.dart) (IPO-1..6, D-5 SME per-giver profit tiering, 2-of-3 voting consensus).
- Screens:
  - [party_dashboard_screen.dart](file:///d:/HT-GH-PT/lib/features/party/presentation/screens/party_dashboard_screen.dart) (group total outstanding, metrics, alerts, active obligations with claim/approve/dispute, upcoming birthdays carousel).
  - [party_ipos_screen.dart](file:///d:/HT-GH-PT/lib/features/party/presentation/screens/party_ipos_screen.dart) (IPO catalog, I Applied, Record Result modal with SME profit).
  - [party_birthdays_screen.dart](file:///d:/HT-GH-PT/lib/features/party/presentation/screens/party_birthdays_screen.dart) (slot filtering, Add Person sheet with weak/strong preview, voting cards).
  - [party_history_screen.dart](file:///d:/HT-GH-PT/lib/features/party/presentation/screens/party_history_screen.dart) (filters, search, settled cards).
  - [party_rules_screen.dart](file:///d:/HT-GH-PT/lib/features/party/presentation/screens/party_rules_screen.dart) (live agreement text with bound amounts).
  - [party_profile_screen.dart](file:///d:/HT-GH-PT/lib/features/party/presentation/screens/party_profile_screen.dart) (slot badge & annual special party declaration).
  - [party_admin_screen.dart](file:///d:/HT-GH-PT/lib/features/party/presentation/screens/party_admin_screen.dart) (rules editor, obligation overrides with mandatory reason).
  - [party_logs_screen.dart](file:///d:/HT-GH-PT/lib/features/party/presentation/screens/party_logs_screen.dart) (audit timeline).
  - [party_shell_screen.dart](file:///d:/HT-GH-PT/lib/features/party/presentation/screens/party_shell_screen.dart) (dedicated module bottom navigation).

### ✅ Phase 4: Split Module (Shared Group Expenses)
- Migration: [003_split_schema.sql](file:///d:/HT-GH-PT/supabase/migrations/003_split_schema.sql) (`split.groups`, `group_members`, `expenses`, `expense_payers`, `expense_shares`, `expense_debts`, `settlements`, `friendships`, `activity`, RPCs).
- Domain Logic: [split_logic.dart](file:///d:/HT-GH-PT/lib/features/split/domain/split_logic.dart):
  - 5 Split types: Equal, Percentages, Shares (Ratio), Adjustment ($+/-$), Exact.
  - Hare-Niemeyer Largest-Remainder Method.
  - Line-item receipt itemization with proportional tax & tip.
  - Greedy debt simplification algorithm with invariant assertions.
- Screens:
  - [groups_tab_screen.dart](file:///d:/HT-GH-PT/lib/features/split/presentation/screens/groups_tab_screen.dart) (groups list, create group modal with placeholders).
  - [group_detail_screen.dart](file:///d:/HT-GH-PT/lib/features/split/presentation/screens/group_detail_screen.dart) (Expenses, Balances with simplified debts, Totals, Members).
  - [add_expense_screen.dart](file:///d:/HT-GH-PT/lib/features/split/presentation/screens/add_expense_screen.dart) (multi-payer, all split types, live validation).
  - [settle_up_screen.dart](file:///d:/HT-GH-PT/lib/features/split/presentation/screens/settle_up_screen.dart) (record payments, prefilled suggested amount).
  - [friends_tab_screen.dart](file:///d:/HT-GH-PT/lib/features/split/presentation/screens/friends_tab_screen.dart) (friend list, 1-on-1 balances, friend requests).
  - [activity_tab_screen.dart](file:///d:/HT-GH-PT/lib/features/split/presentation/screens/activity_tab_screen.dart) (recent activity timeline).
  - [split_shell_screen.dart](file:///d:/HT-GH-PT/lib/features/split/presentation/screens/split_shell_screen.dart) (dedicated module bottom navigation).

### ✅ Phase 5: Hardening & Release
- Android configuration: `minSdk = 26`, `targetSdk = 34`, internet permissions configured.
- Comprehensive Master Documentation ([README.md](file:///d:/HT-GH-PT/README.md)) with step-by-step Supabase setup, migrations, Edge Functions, `--dart-define` compilation, and ADB grant commands.
- Verification & Unit Test Suite:
  - [money_test.dart](file:///d:/HT-GH-PT/test/unit/money_test.dart)
  - [ist_date_time_test.dart](file:///d:/HT-GH-PT/test/unit/ist_date_time_test.dart)
  - [validators_test.dart](file:///d:/HT-GH-PT/test/unit/validators_test.dart)
  - [party_logic_test.dart](file:///d:/HT-GH-PT/test/unit/party_logic_test.dart)
  - [split_logic_test.dart](file:///d:/HT-GH-PT/test/unit/split_logic_test.dart)
  - [party_test.sql](file:///d:/HT-GH-PT/supabase/tests/party_test.sql)
  - [split_test.sql](file:///d:/HT-GH-PT/supabase/tests/split_test.sql)
  - [widget_test.dart](file:///d:/HT-GH-PT/test/widget_test.dart)
