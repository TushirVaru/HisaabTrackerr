# Unified App - Hisaab + Split + Party

A unified Flutter Android app that merges three existing projects: HisaabTracker (offline expense tracking), Split (group expense splitting), and Party (private group obligation tracking).

## Project Status

### ✅ Phase 0: Scaffold (Complete)
- Flutter project structure with Material 3 dark theme
- Core architecture: `core/`, `features/` organization
- Riverpod state management setup
- GoRouter with StatefulShellRoute
- Bottom navigation shell
- Supabase integration setup

### ✅ Phase 1: Hisaab (Complete)
**Offline expense tracker with SQLite**

#### Implemented:
- **Domain Models**: Category, TransactionRecord, Account, Budget
  - All amounts stored as integer minor units (paise)
  - Security validations from audit report applied
- **Data Layer**:
  - Repository interfaces: AccountRepository, CategoryRepository, RecordRepository, BudgetRepository
  - SQLite implementations with proper transactions
  - Database helper with table creation and seed data
- **Presentation**:
  - HisaabHomeScreen with transaction list
  - Grouped by date (Today, Yesterday, dates)
  - Add transaction dialog
  - Swipe-to-delete
  - Filter by status (pending/done)
  - Record details view
- **Controllers**: Riverpod AsyncNotifier for records, accounts, categories, budgets

#### Features:
- ✅ Offline SQLite storage
- ✅ Transaction tracking (debit/credit)
- ✅ Categories (expense/income)
- ✅ Accounts with balances
- ✅ Budgets per category
- ✅ Minor unit (paise) storage
- ⚠️ SMS parsing (not implemented - needs native Android code)
- ⚠️ Widgets (not implemented - needs native Android code)
- ⚠️ Analysis/Reports screens (placeholder)

### ✅ Phase 2: Auth + Profiles (Complete)
**Supabase authentication and user profiles**

#### Implemented:
- **Database Schema** (`001_initial_auth_schema.sql`):
  - `public.profiles` table with RLS
  - Trigger to create profile on signup
  - Policies: anyone can read, users update own
- **Services**:
  - AuthService: sign up, sign in, sign out, password reset
  - ProfileService: profile CRUD, search, username availability
- **Presentation**:
  - LoginScreen with email/password
  - SignUpScreen with username and display name
  - ProfileScreen showing user info
  - Auth guard in router
- **State Management**: AuthController with Riverpod

#### Features:
- ✅ Email/password authentication
- ✅ Profile creation on signup
- ✅ Username and display name
- ✅ Route guards (redirect to login if not authenticated)
- ✅ Sign out functionality

### 🔄 Phase 3: Party (Partial)
**Private obligation tracker for 3 friends + admin**

#### Implemented:
- **Database Schema** (`002_party_schema.sql`):
  - `party.members` - 3 fixed slots + admin
  - `party.persons` - birthday entries with voting
  - `party.proofs` - evidence attachments
  - `party.votes` - voting on birthdays
  - `party.ipos` - IPO listings
  - `party.applications` - user IPO applications
  - `party.obligations` - party debts (ipo/birthday/special)
  - `party.rules_config` - settlement rules
  - `party.audit_logs` - admin actions
  - All tables have RLS policies
- **Domain Logic** (`party_logic.dart`):
  - `calculateIPOSettlement` - IPO party distribution
  - `calculateVotingResult` - birthday approval voting
  - `getNextBirthday` / `getDaysUntilBirthday` - date calculations
  - `validateProofStrength` - proof validation
- **Models**: PartyMember, PartyPerson, PartyIPO, PartyObligation
- **Service**: PartyService with basic queries

#### Remaining:
- ⚠️ Party screens (Dashboard, IPOs, Birthdays, Obligations, Admin)
- ⚠️ Party controllers (Riverpod state management)
- ⚠️ RPC functions for multi-step operations
- ⚠️ Daily job for birthday reminders
- ⚠️ File upload for proofs

### 🔄 Phase 4: Split (Schema Only)
**Full Splitwise clone with open signup**

#### Implemented:
- **Database Schema** (`003_split_schema.sql`):
  - `split.groups` - group management
  - `split.group_members` - member tracking
  - `split.expenses` - expense records
  - `split.expense_payers` - multiple payers support
  - `split.expense_shares` - split tracking

#### Remaining:
- ⚠️ Complete schema (settlements, friendships, comments, activity, recurring)
- ⚠️ RLS policies
- ⚠️ Domain logic (debt simplification, split calculations)
- ⚠️ Split service and models
- ⚠️ Split screens and controllers
- ⚠️ Realtime updates

### ❌ Phase 5: Hardening (Not Started)
- RLS test scripts
- Error and empty state handling
- Performance testing
- Release build configuration
- README with setup instructions

## Architecture

```
lib/
├── core/
│   ├── errors/          # Failure classes
│   ├── router/          # GoRouter configuration
│   ├── supabase/        # Supabase client wrapper
│   └── theme/           # Material 3 dark theme
├── features/
│   ├── auth/
│   │   ├── data/        # AuthService, ProfileService
│   │   └── presentation/
│   ├── hisaab/
│   │   ├── data/        # SQLite repositories
│   │   ├── domain/      # Entities, business logic
│   │   └── presentation/
│   ├── party/
│   │   ├── data/        # PartyService
│   │   ├── domain/      # Party logic, models
│   │   └── presentation/ (placeholder)
│   ├── split/
│   │   └── (placeholder)
│   └── shell/           # Bottom navigation
└── main.dart

supabase/
└── migrations/
    ├── 001_initial_auth_schema.sql
    ├── 002_party_schema.sql
    └── 003_split_schema.sql

reference/
├── hisaabtracker/       # Original Flutter app (read-only)
└── partytracker/        # Original React app (read-only)
```

## Tech Stack

- **Flutter**: Stable, Dart 3, Material 3
- **State Management**: flutter_riverpod (AsyncNotifier)
- **Navigation**: go_router with StatefulShellRoute
- **Backend**: Supabase (Auth, Postgres, Storage)
- **Local DB**: sqflite (Hisaab only)
- **Packages**: intl, path

## Setup

### Prerequisites
- Flutter SDK (stable)
- Supabase account and project
- Android SDK (for APK build)

### Configuration

1. **Supabase Setup**:
   ```bash
   # Create a Supabase project at https://supabase.com
   # Run migrations from supabase/migrations/ in SQL Editor
   ```

2. **Environment Variables**:
   The app expects Supabase credentials via `--dart-define`:
   ```bash
   flutter run --dart-define=SUPABASE_URL=your_url --dart-define=SUPABASE_ANON_KEY=your_key
   ```

3. **Install Dependencies**:
   ```bash
   flutter pub get
   ```

4. **Build**:
   ```bash
   # Debug APK
   flutter build apk --debug
   
   # Release APK (with env vars)
   flutter build apk --release \
     --dart-define=SUPABASE_URL=... \
     --dart-define=SUPABASE_ANON_KEY=...
   ```

## Database Schema

### Auth (Supabase Auth + public.profiles)
- Email/password authentication
- User profiles with username and display name
- RLS policies: read all, update own

### Hisaab (SQLite - local only)
- `accounts`, `categories`, `records`, `budgets`, `merchant_category_map`
- All amounts stored as integers (paise)
- Never synced to cloud

### Party (Postgres - party schema)
- Access restricted to party members only
- Fixed 3 members + 1 admin
- Birthday voting (2 yes = approved, 2 no = rejected)
- IPO settlement algorithm implemented
- Obligation tracking with claim/approve flow

### Split (Postgres - split schema)
- Open signup (anyone can join)
- Groups with multiple members
- Expenses with multiple payers
- Split by equal/exact/percentage/shares
- Debt simplification (to be implemented)

## Security

### Hisaab
- All security fixes from `SECURITY_AUDIT_REPORT.md` applied
- Amount validation (reject negative, astronomical values)
- SQLite transactions for multi-table operations
- Parameterized queries (no SQL injection)

### Auth & Profiles
- RLS enabled on all tables
- Users can only update their own profiles
- Email verification on signup

### Party
- RLS policies: only party members can access
- Members can only vote once per birthday
- Admin role for IPO management
- Audit logs for all admin actions

### Split
- RLS policies (to be implemented)
- Group membership required for access
- Soft delete for expenses

## Testing

```bash
# Run all tests
flutter test

# Run specific test
flutter test test/party_logic_test.dart

# Analyze code
flutter analyze
```

## Known Limitations

1. **Hisaab Native Features**: SMS parsing, home screen widgets, overlay dialog, and WhatsApp auto-send require Android native code from the original HisaabTracker repo. The Kotlin code exists in `reference/hisaabtracker/android/` but has not been integrated.

2. **Party Access Control**: The first admin must be manually inserted into `party.members` via SQL. There is no signup flow for party members.

3. **Split Incomplete**: Phase 4 is not finished. Only basic schema exists.

4. **No iOS Support**: Android-only by design (sideloaded APK distribution).

5. **Supabase Required**: Split and Party require Supabase. Hisaab works offline-only if Supabase is not configured.

## Current Build Status

- ✅ `flutter analyze lib/` passes (only minor info-level warnings)
- ✅ Debug APK builds successfully
- ✅ Hisaab feature fully functional
- ✅ Auth flow works (login/signup/logout)
- ⚠️ Party and Split are incomplete

## Next Steps

To complete the project:

1. **Finish Party Screens** (Phase 3):
   - Dashboard with overview
   - IPOs list and detail
   - Birthdays list and voting UI
   - Obligations tracking
   - Admin panel

2. **Complete Split Feature** (Phase 4):
   - Full schema with RLS
   - Debt simplification logic
   - All screens (groups, expenses, balances, settle up)
   - Realtime updates

3. **Hardening** (Phase 5):
   - RLS test scripts
   - Error handling on all screens
   - Performance optimization
   - Release configuration
   - User documentation

## License

This project ports code from:
- HisaabTracker (original author)
- PartyTracker (original author)

All new code written for this unified app.

---

**Last Updated**: 2026-12-01  
**UI System**: Unified Dark Fintech Theme (`Plus Jakarta Sans` + `Inter`), thumb-reachable module tabs, instant debit/credit popup alerts, and persistent local activity logging (`hisaab_activity.log`).  
**Flutter Version**: Stable  
**Dart Version**: 3.12+