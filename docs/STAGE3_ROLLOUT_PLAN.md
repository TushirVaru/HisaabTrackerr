# Stage 3 Production Rollout Plan (Split RLS, Email, Confirm Email & Username Login)

This plan uses an **expand → migrate → contract** rollout so existing phones keep working while the backend is prepared, and locks down the database **only after every user's phone has the new APK**.

> **Important rules**
> - Run every step in the exact order below. Do not skip a verification check.
> - **Never** run `npx supabase db reset --linked` on the live project (`ttjtlkyfvagcpnfrjucg`).
> - **Never** push local-only files (`.env`, `android/app/src/debug/res/xml/network_security_config.xml`, `supabase/migrations/00000000000000_baseline.sql`).
> - **Enter all secrets in the Supabase Dashboard UI** — do not type API keys or SMTP passwords into a terminal or commit/paste them into chat.
> - **Do not** run Step 7 (File 3 lockdown) until **every** user's phone has installed the new APK (Step 5) and Confirm email is verified (Step 6).

---

## Pre-rollout overview: branches, commits & order

- **HisaabTrackerr branch:** `feat/split-rls-rpcs` (**`82e0f10` or newer** — includes `248d966`, `5e91610`, `06ae280`)
- **PartyTracker static page branch:** `feat/email-confirmed-page` (commit **`e57f060`** in `C:\Work\PartyTracker-secfix`, adds `public/email-confirmed.html` → served at `https://party-tracker.netlify.app/email-confirmed.html`; deploy before Step 6)
- **Step sequence:**
  - **Step 0:** Back up live database (roles, `public` schema/data, `auth` schema/data) to a folder outside the repo.
  - **Step 1:** Email prerequisites (`20261229000000_email_send_rate_limit.sql` **first**, new Brevo key in Dashboard, deploy `send-email`).
  - **Step 2:** Legacy Party policy cleanup (`20261229100001_legacy_party_cleanup.sql`).
  - **Step 3:** Additive SQL (`20261229100002_rls_helpers_additive.sql`, `20261229100004_username_login_rate_limit.sql`, `20261229100005_profiles_username_lower_unique.sql`).
  - **Step 4:** Deploy `username-login` with `--no-verify-jwt`.
  - **Step 5:** Build (`--split-per-abi --build-number=2`), test `x86_64` in-place update on emulator, and distribute APK to **every** phone *(HARD GATE)*.
  - **Step 6:** Deploy `email-confirmed.html`, configure Brevo SMTP & Site URL, **send test emails to a second mailbox FIRST**, then turn ON Confirm email and verify.
  - **Step 7:** Final RLS lockdown (`20261229100003_rls_lockdown.sql`).
  - **Step 8:** Revoke the **old** Brevo API key (only after Step 5 & Step 6 pass).
- **Rollbacks:** All matching SQL rollback scripts are in `supabase/rollbacks/`.

---

## Step 0 — Back up the live database (outside the repo)

**Who:** Owner (local terminal in `C:\Work\HTT-GH-PT\HT-GH-PT`, already linked to `ttjtlkyfvagcpnfrjucg`).

> **Why:** Always take a complete schema + data backup **before** touching live. Store it **outside** the git repository so no user data is ever committed.

### Actions
```powershell
$backupDir = "C:\Work\db-backups\stage3-20261229"
New-Item -ItemType Directory -Force -Path $backupDir | Out-Null

# 1. Roles (if supported by your Supabase plan/CLI permissions)
npx supabase db dump --linked --role-only -f "$backupDir\roles.sql"

# 2. Public schema and data
npx supabase db dump --linked --schema public -f "$backupDir\public_schema.sql"
npx supabase db dump --linked --schema public --data-only -f "$backupDir\public_data.sql"

# 3. Auth schema and data (dump explicitly in case default dump skips auth.users / identities)
npx supabase db dump --linked --schema auth -f "$backupDir\auth_schema.sql"
npx supabase db dump --linked --schema auth --data-only -f "$backupDir\auth_data.sql"
```

### Verify
Confirm every backup file exists and is non-empty:
```powershell
Get-ChildItem $backupDir | Select-Object Name, Length, LastWriteTime
```
Expected: all files present with `Length > 0` (especially `public_schema.sql`, `public_data.sql`, and `auth_data.sql`). If any `auth` or `roles` dump fails due to Supabase permissions, also take a manual backup from **Supabase Dashboard → Database → Backups** (or note which file failed before continuing).

### Rollback
Not applicable (read-only backup). Keep `$backupDir` safely outside the repo until Stage 3 is stable.

---

## Step 1 — Email prerequisites (`email_send_log`, dashboard secrets, `send-email`)

**Who:** Owner (Supabase Dashboard + local terminal).

### Actions
1. **Create `public.email_send_log` FIRST (required before deploying `send-email`):**
   Confirmed on live (2026-12-29): `public.email_send_log` does **not** exist yet. Run `supabase/migrations/20261229000000_email_send_rate_limit.sql` in **Supabase Dashboard → SQL Editor**:
   ```sql
   create table if not exists public.email_send_log (
     id bigint generated always as identity primary key,
     user_id uuid not null references auth.users(id) on delete cascade,
     event_type text not null default 'generic',
     sent_at timestamptz not null default now()
   );

   create index if not exists idx_email_send_log_user_sent_at
     on public.email_send_log (user_id, sent_at desc);

   alter table public.email_send_log enable row level security;
   revoke all on public.email_send_log from anon, authenticated;
   ```

2. **Generate a NEW Brevo API key and enter secrets in the Supabase Dashboard (do NOT revoke the old key yet):**
   - In Brevo, create a **new** API key. **Keep the old Brevo key active** until Step 8 so older APKs keep sending email (unless there is evidence of abuse, in which case revoke it immediately).
   - Open **Supabase Dashboard → Edge Functions → Secrets** and add/update:
     - `EMAIL_API_KEY` = *(paste your new Brevo API key in the dashboard)*
     - `EMAIL_FROM` = `HisaabTrackerr <YOUR_VERIFIED_SENDER>` *(keep this placeholder in the public repo; enter your real Brevo-verified Gmail address in the dashboard — Brevo will rewrite it to a `brevosend.com` address)*
     - `EMAIL_HOURLY_LIMIT` = `30`
   - *(Note: `SUPABASE_URL` and `SUPABASE_SERVICE_ROLE_KEY` are provided automatically by Supabase.)*

3. **Deploy `send-email` Edge Function** (from `feat/split-rls-rpcs`, commit **`82e0f10` or newer**):
   ```powershell
   npx supabase functions deploy send-email --project-ref ttjtlkyfvagcpnfrjucg
   ```

### Verify
1. Confirm `email_send_log` exists with RLS enabled:
   ```sql
   select relname, relrowsecurity
   from pg_class
   where relnamespace = 'public'::regnamespace and relname = 'email_send_log';
   ```
   Expected: `email_send_log | true`.
2. Confirm an **anonymous** request (anon key only, no signed-in user JWT) is rejected with `401` *(PowerShell-safe stdin piping)*:
   ```powershell
   '{"to":"test@example.com","subject":"Test","text":"Test"}' |
     curl.exe -i -s -X POST "https://ttjtlkyfvagcpnfrjucg.supabase.co/functions/v1/send-email" `
       -H "apikey: <ANON_KEY>" `
       -H "Authorization: Bearer <ANON_KEY>" `
       -H "Content-Type: application/json" `
       --data-binary "@-"
   ```
   Expected: HTTP `401` (`Invalid or expired user session.`).

### Rollback
- Redeploy the previous `send-email` version from **Supabase Dashboard → Edge Functions → `send-email`** if needed.
- To remove the table (only if nothing uses it): `drop table if exists public.email_send_log;`

### Impact on old APKs
- **Can still do:** Everything, including sending email via the old Brevo key (still active until Step 8).
- **Cannot do:** Old APKs calling `send-email` without a real signed-in user JWT receive `401`.

---

## Step 2 — Legacy Party table policy cleanup (File 1)

**Who:** Owner (Supabase Dashboard → SQL Editor).

> Direct `anon`/`authenticated` table privileges on the 9 legacy Party tables were already revoked earlier. File 1 only drops the leftover permissive RLS policies; RLS stays enabled.

### Actions
Run the full contents of `supabase/migrations/20261229100001_legacy_party_cleanup.sql` in **Supabase Dashboard → SQL Editor**.

### Verify
```sql
select tablename, policyname
from pg_policies
where schemaname = 'public'
  and tablename in (
    'applications','audit_logs','ipos','job_state',
    'obligations','otps','persons','rules_config','users'
  )
order by 1, 2;
```
Expected: `0` rows returned. Open `https://party-tracker.netlify.app` and confirm login + dashboard still work.

### Rollback
Run `supabase/rollbacks/rollback_20261229100001_legacy_party_cleanup.sql` in SQL Editor. *(Restores policies only; privileges remain revoked unless explicitly re-granted.)*

### Impact on old APKs
- **No change.** Split, Hisaab, and Auth are unaffected; Party uses the website API in the new APK.

---

## Step 3 — Additive helpers, login rate limit & case-insensitive unique username

**Who:** Owner (Supabase Dashboard → SQL Editor).

These three migrations are **purely additive**. They do not remove or tighten any existing policy or grant.

### Actions
Run in **SQL Editor**, in this order:
1. `supabase/pending/20261229100002_rls_helpers_additive.sql` (adds `public.rpc_rate_limits` and `SECURITY DEFINER` RPCs).
2. `supabase/pending/20261229100004_username_login_rate_limit.sql` (adds `public.username_login_rate_limits` and `public.consume_username_login_attempt`, locked to `service_role`).
3. `supabase/pending/20261229100005_profiles_username_lower_unique.sql`:
   - Confirmed on live (2026-12-29): no case-insensitive duplicate usernames exist.
   - Adds `profiles_username_lower_uidx` on `public.profiles (lower(username)) where username is not null`.
   - Keeps `profiles_username_key` intact.
   - The new APK (`82e0f10`+) maps the duplicate-username trigger error (`Database error saving new user`) to: `"That username is already taken. Please choose a different username."`

### Verify
```sql
select routine_name
from information_schema.routines
where routine_schema = 'public'
  and routine_name in (
    'get_visible_profiles','search_users_minimal','send_friend_request',
    'respond_friend_request','join_group_by_code','create_split_group',
    'notify_related_user','notify_friend_request','notify_group_chat',
    'consume_username_login_attempt'
  )
order by 1;
```
Expected: all `10` function names returned.

```sql
select indexname, indexdef
from pg_indexes
where schemaname = 'public'
  and tablename = 'profiles'
  and indexname = 'profiles_username_lower_uidx';
```
Expected: `1` row returned (`UNIQUE INDEX ... (lower(username)) WHERE (username IS NOT NULL)`).

```sql
select has_function_privilege('anon', 'public.consume_username_login_attempt(text, integer, integer)', 'execute') as anon_exec,
       has_function_privilege('authenticated', 'public.consume_username_login_attempt(text, integer, integer)', 'execute') as auth_exec,
       has_function_privilege('service_role', 'public.consume_username_login_attempt(text, integer, integer)', 'execute') as service_exec;
```
Expected: `false | false | true`.

### Rollback
Run in reverse order:
- `supabase/rollbacks/rollback_20261229100005_profiles_username_lower_unique.sql`
- `supabase/rollbacks/rollback_20261229100004_username_login_rate_limit.sql`
- `supabase/rollbacks/rollback_20261229100002_rls_helpers_additive.sql`

### Impact on old APKs
- **No change** for existing users. New sign-ups reusing an existing username in different casing are blocked by the index (old APKs may show `Database error saving new user`; the new APK shows the clear message).

---

## Step 4 — Deploy `username-login` Edge Function

**Who:** Owner (local terminal in `C:\Work\HTT-GH-PT\HT-GH-PT`).

### Actions
```powershell
npx supabase functions deploy username-login --no-verify-jwt --project-ref ttjtlkyfvagcpnfrjucg
```
*(`--no-verify-jwt` is required so signed-out users can call it.)*

### Verify
PowerShell-safe `curl.exe` request *(quoting pattern verified against local Supabase)*:
```powershell
'{"username":"nonexistent_user_check","password":"wrongpassword"}' |
  curl.exe -i -s -X POST "https://ttjtlkyfvagcpnfrjucg.supabase.co/functions/v1/username-login" `
    -H "apikey: <ANON_KEY>" `
    -H "Content-Type: application/json" `
    --data-binary "@-"
```
Expected: HTTP `401`, body `{"error":"Invalid username or password."}`.

Confirm the hashed attempt was written:
```sql
select count(*) from public.username_login_rate_limits;
```
Expected: `>= 1` row (64-char SHA-256 hex `bucket_key`, no raw IP/username).

### Rollback
Disable or redeploy the previous version in **Supabase Dashboard → Edge Functions → `username-login`**. Only the new APK calls it.

### Impact on old APKs
- **No change.** Old APKs still look up email directly until Step 7.

---

## Step 5 — Build, test `x86_64` in-place update & distribute new APK

**Who:** Owner.

### Existing `versionCode` values (inspected with `aapt2 dump badging`)
Previous builds used `--split-per-abi`, so Android assigned ABI-prefixed `versionCode` values:

| Built APK | ABI | `versionCode` | `versionName` |
|---|---|---|---|
| `HisaabTrackerr.apk` / `app-arm64-v8a-release.apk` | `arm64-v8a` | **`2001`** | `1.0.0` |
| `app-armeabi-v7a-release.apk` | `armeabi-v7a` | **`1001`** | `1.0.0` |
| `app-x86_64-release.apk` | `x86_64` | **`4001`** | `1.0.0` |
| `app-release.apk` (universal, Dec 17) | universal | `1` | `1.0.0` |

> **Warning:** Building without `--split-per-abi` (e.g., `--target-platform android-arm64`) produces `versionCode=1`, which Android **refuses to install** over `2001` (`INSTALL_FAILED_VERSION_DOWNGRADE`). Always use **`--split-per-abi --build-number=2`** (or higher).

### Actions
1. **Verify `.env`** points to live `SUPABASE_URL`, `SUPABASE_ANON_KEY`, and `PARTYTRACKER_API_BASE_URL`, and contains **no** `EMAIL_API_KEY` or `EMAIL_API_URL`.
2. **Build from commit `82e0f10` or newer** with `--split-per-abi --build-number=2`:
   ```powershell
   cd C:\Work\HTT-GH-PT\HT-GH-PT
   git log -n 1 --oneline   # confirm 82e0f10 or newer
   C:\flutter\bin\flutter.bat build apk --release --split-per-abi --build-number=2
   ```
   *(Uses the same signing key as previous APKs so users update **in place** without losing local Hisaab SQLite data.)*
3. **Confirm new `versionCode` values with `aapt2`:**
   ```powershell
   $aapt = (Get-ChildItem "$env:LOCALAPPDATA\Android\Sdk\build-tools" -Recurse -Filter aapt2.exe | Sort-Object FullName -Descending | Select-Object -First 1).FullName
   & $aapt dump badging build\app\outputs\flutter-apk\app-arm64-v8a-release.apk | Select-String "^package:"
   & $aapt dump badging build\app\outputs\flutter-apk\app-x86_64-release.apk | Select-String "^package:"
   ```
   Expected: `arm64-v8a` → **`versionCode='2002'`**, `x86_64` → **`versionCode='4002'`**.
4. **Save a copy of the OLD `x86_64` APK (`versionCode=4001`) before rebuilding** so you can test old → new in-place update on the `x86_64` emulator:
   ```powershell
   # Run BEFORE Step 5.2 (the rebuild overwrites app-x86_64-release.apk):
   Copy-Item build\app\outputs\flutter-apk\app-x86_64-release.apk C:\Work\old-app-x86_64-4001.apk
   ```
   Then after Step 5.2, test on the booted **`x86_64`** emulator:
   ```powershell
   adb -s emulator-5554 install -r C:\Work\old-app-x86_64-4001.apk
   # Open the app and add 1 sample Hisaab transaction, then update WITHOUT uninstalling:
   adb -s emulator-5554 install -r build\app\outputs\flutter-apk\app-x86_64-release.apk
   # Confirm app opens normally and the sample Hisaab transaction is still present.
   ```
   *(Not yet run here because no emulator was booted; the attached device was a physical phone and was left untouched.)*
5. **Tell every user before installing:**
   > **Back up your Hisaab data first** (in-app Export / Backup), and **NEVER uninstall the old app**. Just tap the new APK to update in place — uninstalling permanently deletes your local Hisaab transactions.
6. Distribute the matching ABI APK (`app-arm64-v8a-release.apk` for modern phones) to **every** user and install it.

### Verify (on your phone after updating)
- Existing local Hisaab transactions are still present.
- Sign in with username **and** sign in with email.
- Friends: search (debounced), send/accept/decline friend request.
- Split: create group, join by invite code, invite by email, add friend (creator only).
- Expense & settle up: recipient receives email via `send-email` (new Brevo key).
- Chat: send message with mention, notification arrives.
- Party tab: unlocks with local lock and loads from `https://party-tracker.netlify.app/api`.

### Rollback
If a blocking bug occurs, rebuild the previous commit with a **higher** `--build-number` (e.g., `--build-number=3`); Android does not allow installing a lower `versionCode` without uninstalling.

### Gate before Steps 6 & 7
- [ ] Old (`4001`) → new (`4002`) `x86_64` in-place update verified on emulator (Hisaab data preserved).
- [ ] Every active user has backed up and installed the new APK built from `82e0f10` or newer (`versionCode=2002`).
- [ ] At least one test email sent via `send-email` (new Brevo key) has arrived.

---

## Step 6 — Confirmation landing page, Brevo SMTP, second-mailbox test & Confirm email

**Who:** Owner (PartyTracker deploy + Supabase Dashboard). Run **after** Step 5 gate and **before** Step 7 lockdown.

### Actions
1. **Deploy the static confirmation landing page to PartyTracker:**
   - Merge/deploy branch `feat/email-confirmed-page` (commit **`e57f060`** in `C:\Work\PartyTracker-secfix`, which adds `public/email-confirmed.html`).
   - Verify `https://party-tracker.netlify.app/email-confirmed.html` opens cleanly in a browser and shows the *"Email step complete — return to HisaabTrackerr and sign in"* message.
2. **Configure Site URL in Supabase Dashboard → Authentication → URL Configuration:**
   - Set **Site URL** to: `https://party-tracker.netlify.app/email-confirmed.html`
   - *(No extra deep-link redirect URLs are needed because sign-up sets no `emailRedirectTo` and the app handles no confirmation link.)*
3. **Configure Custom SMTP (Brevo SMTP) in Supabase Dashboard → Authentication → SMTP Settings:**
   - Enable Custom SMTP: **ON**
   - Sender email: `HisaabTrackerr <YOUR_VERIFIED_SENDER>` *(keep this placeholder in the public repo; enter your real Brevo-verified Gmail address in the dashboard — Brevo will rewrite it to a `brevosend.com` address. If the UI requires a bare email in Sender email, enter just the verified Gmail address there and `HisaabTrackerr` in Sender name.)*
   - Sender name: `HisaabTrackerr`
   - Host: `smtp-relay.brevo.com`
   - Port: `587`
   - Username: *(your Brevo SMTP login — enter in Dashboard)*
   - Password: *(your Brevo SMTP key — enter in Dashboard)*
4. **Send real test emails to a SECOND mailbox BEFORE turning Confirm email ON:**
   - Because Brevo rewrites Gmail senders to `brevosend.com`, test deliverability to a **different** email address (not your own sender Gmail):
     1. Trigger a real app email via `send-email` (e.g., friend invite or expense notification) to the second mailbox.
     2. Trigger a Supabase Auth email (e.g., **Reset Password** for a test account on that second mailbox) so Brevo **SMTP** is also tested.
     3. Confirm **both** arrive in the second mailbox (check **Spam / Junk** too) and note whether they land in Inbox or Spam.
   - **STOP if either email fails to arrive — do NOT turn Confirm email ON yet.**
5. **Turn ON Confirm email** *(only after step 4 succeeds)*:
   - In **Supabase Dashboard → Authentication → Sign In / Providers → Email**, enable **Confirm email** → **Save**.

### Verify (with a fresh test email address)
1. In the new APK (`82e0f10`+), sign up with a new email and unused username.
   - Expected: app shows `"We sent a confirmation link to <email>. Check your inbox and spam folder, confirm your email, then sign in."` with a **Resend confirmation email** button (does **not** sign the user in).
2. Try signing in with that email **before** confirming.
   - Expected: `"Please confirm your email before signing in. Check your inbox or resend the confirmation email."` and a **Resend confirmation email** button.
3. Try signing in with that **username** + correct password **before** confirming.
   - Expected: same clear message (HTTP `403` from `username-login`).
4. Try signing up with the same username in different casing (e.g., `TestUser` vs `testuser`).
   - Expected: `"That username is already taken. Please choose a different username."`
5. Tap **Resend confirmation email**, open the Brevo email, click the confirmation link → lands on `https://party-tracker.netlify.app/email-confirmed.html` → return to app and sign in with email and username.
   - Expected: both succeed.

### Rollback
Toggle **Confirm email** OFF in **Supabase Dashboard → Authentication → Sign In / Providers → Email** if SMTP delivery has an outage.

### Impact on old APKs
- Old APKs **cannot** handle Confirm email cleanly (they treat `signUp()` with `session == null` as signed in and have no resend button). That is why Step 6 runs only after Step 5.

---

## Step 7 — Final RLS lockdown (File 3)

**Who:** Owner (Supabase Dashboard → SQL Editor).

> **STOP — Run only after Step 5 AND Step 6 pass.**

### Actions
Run the full contents of `supabase/pending/20261229100003_rls_lockdown.sql` in **SQL Editor**.
- Drops all `anon_all_*` and `auth_all_*` policies on the 11 Split & shared tables.
- Revokes `anon` access on those tables.
- Enables strict membership/ownership RLS policies.
- Removes direct client `INSERT` on `split_friends` (must use `send_friend_request`).
- Adds immutability and same-group integrity triggers.

### Verify
1. Confirm **no** `anon_all_*` or `auth_all_*` policies remain:
   ```sql
   select tablename, policyname
   from pg_policies
   where schemaname = 'public'
     and (policyname like 'anon_all_%' or policyname like 'auth_all_%')
   order by 1, 2;
   ```
   Expected: `0` rows.
2. Confirm unauthenticated `anon` read of `profiles` is denied:
   ```powershell
   curl.exe -i -s "https://ttjtlkyfvagcpnfrjucg.supabase.co/rest/v1/profiles?select=id,email&limit=1" `
     -H "apikey: <ANON_KEY>"
   ```
   Expected: HTTP `401`/`403` or `[]` — never another user's email or data.
3. On two real phones with the new APK (`82e0f10`+), verify username login, friend request, group create/join/expense/settle/chat/mentions, and notifications. Watch Dashboard Logs for unexpected `42501` / RLS errors for 24 hours.

### Rollback
Emergency only: run `supabase/rollbacks/rollback_20261229100003_rls_lockdown.sql` in SQL Editor. *(Reopens data access — re-apply File 3 as soon as fixed.)*

### Impact on old APKs
- **Cannot do:** Old APKs stop working for Split and Auth (username login, search, friend requests, viewing peer names, joining/creating groups, inserting notifications).
- **Can still do:** Local-only Hisaab tracking on the device.

---

## Step 8 — Revoke the old Brevo API key

**Who:** Owner (Brevo Dashboard).

> **Only do this after:** every phone has the new APK (`82e0f10`+), a test email via `send-email` has arrived, and Step 6 SMTP email delivery is confirmed. *(Exception: if you see evidence of abuse/unauthorized emails, revoke the old key immediately.)*

### Actions
1. In Brevo → **SMTP & API → API Keys**, revoke/delete the **old** API key that shipped in older APKs.
2. Keep the **new** API key (stored in Supabase Dashboard → Edge Functions → Secrets as `EMAIL_API_KEY`) and the SMTP key active.

### Verify
Trigger one more email (e.g., test expense or settlement) in the new APK and confirm it arrives.

---

## Summary table: old APK vs new APK at each step

| Step | What happens on live | Old APK | New APK (`82e0f10`+, `versionCode=2002`) |
|---|---|---|---|
| **0** | Full live DB backup saved outside repo | No change | No change |
| **1** | `email_send_log` + **new** Brevo key in Dashboard + deploy `send-email` | Still works (old key active) | Full email via `send-email` |
| **2** | Drop leftover policies on 9 legacy Party tables | No change | Works |
| **3** | Add File 2 RPCs + `username_login_rate_limits` + `lower(username)` unique index | No change (raw error on case-dup signup) | Clear duplicate-username error |
| **4** | Deploy `username-login --no-verify-jwt` | No change | Full username login ready |
| **5** | Build (`--split-per-abi --build-number=2`), test `x86_64`, install on **every** phone | Transitional (back up & never uninstall) | **Full functionality** |
| **6** | Deploy `email-confirmed.html`, Brevo SMTP, second-mailbox test, turn ON Confirm email | Breaks on new sign-ups | Clean confirm + resend flow |
| **7** | Apply File 3 RLS lockdown | **Split & Auth break** | **Full functionality, data protected** |
| **8** | Revoke **old** Brevo API key | Email stops (no active users left) | Unaffected (uses new key) |

---

## Open follow-ups (outside Stage 3 rollout)

1. **Stage 2 security backlog:**
   - Replace plain query-parameter links in `friend-request-action` and `group-invite-action` with single-use, expiring, hashed tokens and no state changes on `GET`.
   - Require a shared secret header on the `push-notification` database webhook endpoint.
