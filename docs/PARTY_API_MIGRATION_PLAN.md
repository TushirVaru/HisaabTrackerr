# Step 5 Plan: Migrate Flutter Party Module to the PartyTracker Website API

> **Status:** Plan only — **no code changes made**. Waiting for owner approval before implementation.
> **Context:** Direct `anon` / `authenticated` database access to the 9 legacy Party tables (`users`, `persons`, `obligations`, `ipos`, `applications`, `rules_config`, `audit_logs`, `otps`, `job_state`) is now revoked (Step 4 complete). The live PartyTracker website's Netlify Functions API (`netlify/functions/api.ts`) is the single trusted server accessing those tables with `SUPABASE_SERVICE_ROLE_KEY`.

---

## 1. Plain-language summary

Today, the Flutter app's **Party** tab tries to read and write Supabase tables directly using the phone's `anon`/user session. Because direct access is now revoked, those queries fail or return empty data.

The fix is to have the Flutter Party module call the **same HTTPS API** that the PartyTracker website already uses (`<PARTYTRACKER_API_URL>/api/...`). Every rule, validation, audit log, and permission check then happens in one place on the server. The **Split** and **Hisaab** modules are **not** affected.

---

## 2. Login & safe token storage

### Why two sessions exist
- **Supabase Auth session** continues to power **Split** and shared app features (profile, FCM tokens, notifications).
- **PartyTracker JWT** (issued by `POST /api/login`, 7-day expiry, signed with Netlify `JWT_SECRET`) powers **Party** API calls via `Authorization: Bearer <token>`.

### Proposed auth flow
1. Add `PARTYTRACKER_API_BASE_URL` (e.g. `https://<site>.netlify.app/api`) to app config (never hardcode secrets; base URL is public).
2. On Party login, the user enters their **PartyTracker username + password** and the app calls `POST /api/login`.
3. Store the returned JWT **only** in OS-encrypted storage using `flutter_secure_storage` (Android Keystore / EncryptedSharedPreferences) — **never** in `SharedPreferences`, SQLite, or app logs.
4. Keep the decoded non-sensitive user metadata (`id`, `username`, `displayName`, `role`, `slot`, `emailVerified`, `mustChangeCredentials`) in memory / Riverpod state (refreshed on unlock).
5. **Logout / account switch:** Delete the stored PartyTracker JWT whenever the user signs out of HisaabTrackerr **or** taps "Sign out of Party" so a second user on the same phone never sees the previous user's Party session.
6. **Expired / invalid token (`401`):** Clear the stored JWT automatically and show the PartyTracker login screen with a clear message (*"Your Party session expired. Please sign in again."*).
7. **Token rotation:** When `JWT_SECRET` is rotated in Netlify, existing tokens return `401` and users simply sign in again once.

### Note on dependencies
`pubspec.yaml` currently does **not** include `flutter_secure_storage` or `http` (direct dependency). Adding `flutter_secure_storage` (and `http` if not resolved transitively) will be needed during implementation.

---

## 3. How this fits the existing `PartyLockGate` lock screen

Keep the existing **local device lock** (`PartyLockGate` + Android biometric / physical password prompt) untouched as Layer 1, and add the PartyTracker API session as Layer 2:

```text
User taps Party tab
  └─> Layer 1: App Supabase Auth check (already in PartyShellScreen)
        └─> Layer 2: PartyLockGate (existing local password / biometric prompt)
              └─> Layer 3: PartyTracker API session check (new)
                    ├─ Valid JWT stored  → open Party tabs & fetch /api/dashboard
                    └─ No JWT / 401      → show PartyTracker username/password login
                                           (plus Forgot Password → email OTP reset)
```

Why this order works well:
- People who already set up fingerprint unlock get the exact same unlock experience when switching to the Party tab.
- The local lock only hides the UI; **real data protection** comes from the PartyTracker JWT on the server.
- Locking again when leaving the Party tab or backgrounding the app (`partyLockUnlockedProvider = false`) continues to work unchanged.
- Do **not** store the PartyTracker password on the phone to "auto-login" — store only the JWT.

---

## 4. Screen-by-screen & action-by-action mapping

All paths below are relative to `<PARTYTRACKER_API_BASE_URL>/api` and send `Authorization: Bearer <party_jwt>` (except `/login`, `/forgot-password`, `/reset-password`).

### Core shell & auth
| Flutter screen / flow | Current Supabase call | Website API endpoint | Notes |
|---|---|---|---|
| Party login (new) | *(uses Supabase Auth)* | `POST /login` | `{ username, password }` → `{ token, user }`. Returns `401` on bad credentials. |
| Forgot password | *(was local base64 email recovery)* | `POST /forgot-password` | Sends 6-digit OTP by email (no OTP returned in API). Returns `502` if email fails. |
| Reset password | *(none)* | `POST /reset-password` | `{ username, code, newPassword }`. |
| First-time secure account | *(none)* | `POST /secure-account`, `POST /resend-otp`, `POST /verify-email` | Needed if `user.mustChangeCredentials === true`. |
| Resolve current user identity (`currentPartyIdentityProvider`) | Queries `profiles`, `users`, `party_members` | `user` object from `POST /login` (+ `GET /members`) | Use `user.id` and `user.slot` directly — **no email matching**. |

### `PartyDashboardScreen`
| UI element / action | Current Supabase call | Website API endpoint | Notes |
|---|---|---|---|
| Summary cards (You Owe / Owed to You / pairs) | `partyObligationsProvider` → `party_obligations` / `obligations` | `GET /dashboard` | Prefer server-computed dashboard data (`obligations`, balances, upcoming birthdays, active IPOs). |
| Obligations list | Same | `GET /dashboard` or `GET /obligations` | See **Gap 2** on field shape & claim data. |
| Active IPOs card | `partyIPOsProvider` → `party_ipos` / `ipos` | `GET /dashboard` or `GET /ipos` | — |
| Quick action: Create IPO | `createIPO()` → `party_ipos.insert` | `POST /ipos` | See **Gap 1** on payload shape. |
| Quick action: Declare Special Party | `declareSpecialParty()` → `obligations.insert` | `POST /profile/special-party` | Server computes amount from `rules_config`, enforces 1/year, and logs audit. |
| Action: Claim Given | `claimGiven()` → `party_obligation_claims.insert` | `POST /obligations/:id/claim-given` | Takes **obligation ID** (see **Gap 3**). |
| Action: Approve Given | `approveGiven()` → `party_obligation_approvals.insert` | `POST /obligations/:id/approve-given` | Takes **obligation ID** (see **Gap 3**). |
| Action: Cancel Claim | `cancelClaim()` → `party_obligation_claims.update` | `POST /obligations/:id/cancel-claim` | Takes **obligation ID** (see **Gap 3**). |
| Action: Apply for IPO | `applyIPO()` → `party_applications.insert` | `POST /ipos/:id/apply` | Server enforces rules & logs audit. |

### `PartyBirthdaysScreen`
| UI element / action | Current Supabase call | Website API endpoint | Notes |
|---|---|---|---|
| List persons & votes | `partyPersonsProvider` → `party_persons` / `persons` | `GET /persons` | Returns legacy `persons` rows with `votes` shape from the server. |
| Add person proposal | `addPerson()` → `party_persons.insert` | `POST /persons` | Proofs should be uploaded using `GET /cloudinary/signature` (see **Gap 5**). |
| Vote Yes / No | `votePerson()` → `party_person_votes.upsert` | `POST /persons/:id/vote` | Server enforces voting rules & handles repeat vote/upsert. |

### `PartyIPOsScreen`
| UI element / action | Current Supabase call | Website API endpoint | Notes |
|---|---|---|---|
| List IPOs | `partyIPOsProvider` → `party_ipos` / `ipos` | `GET /ipos` | — |
| Create IPO | `createIPO()` → `party_ipos.insert` | `POST /ipos` | See **Gap 1**. |
| Load applications per IPO | `PartyService.getApplications(ipoId)` → `applications` | `GET /ipos/:id` | Returns IPO details + applications in one call (avoids N+1 queries). |
| Apply for IPO | `applyIPO()` → `party_applications.insert` | `POST /ipos/:id/apply` | — |
| Update application (allotted / not allotted / profit) | `updateApplication()` → `party_applications.update` | `PATCH /applications/:id` | Server recalculates & creates IPO obligations when settled. |

### `PartyHistoryScreen`
| UI element / action | Current Supabase call | Website API endpoint | Notes |
|---|---|---|---|
| Past obligations, persons, IPOs | `partyObligationsProvider`, `partyPersonsProvider`, `partyIPOsProvider` | `GET /history` | Single server endpoint already builds history view. |

### `PartyRulesScreen`
| UI element / action | Current Supabase call | Website API endpoint | Notes |
|---|---|---|---|
| Read current rules config | `partyRulesProvider` → `party_rules` / `rules_config` | `GET /rules-config` | Convert rupees → paise once in repository (see Section 8). |

### `PartyProfileScreen`
| UI element / action | Current Supabase call | Website API endpoint | Notes |
|---|---|---|---|
| Declare Special Party | `declareSpecialParty()` → `obligations.insert` | `POST /profile/special-party` | Already matches. |
| *(Optional website parity)* | Not currently wired | `PATCH /profile/display-name`, `/username`, `/password`, `/email` | Only wire if owner wants parity later. |

### `PartyLogsScreen`
| UI element / action | Current Supabase call | Website API endpoint | Notes |
|---|---|---|---|
| View audit logs | `partyAuditLogsProvider` → `party_audit_logs` / `audit_logs` | `GET /logs` (or `GET /admin/audit-logs` for admin) | Verify response columns match `PartyAuditLog.fromJson` (see **Gap 4**). |

### `PartyAdminScreen` *(currently unrouted in Flutter)*
| UI element / action | Current Supabase call | Website API endpoint | Notes |
|---|---|---|---|
| Update rules | `adminUpdateRules()` → `party_rules.insert` + audit | `PATCH /admin/rules-config` | Only allow when `role == 'admin'`. |
| Override obligation status | `adminSetObligationStatus()` → `party_obligations.update` | `PATCH /obligations/:id/given` or `PATCH /obligations/:id/pending` | Check whether `reason` is persisted (see **Gap 6**). |

---

## 5. Gaps & mismatches to resolve before coding

1. **Create IPO payload (`POST /ipos`):** Verify exact field names expected by the website API (`name`, `type`, `expected_allotment_date` vs camelCase) and update the Flutter repository DTO accordingly.
2. **Obligation shape & names:** `GET /dashboard` and `GET /obligations` return the website's legacy column names (`from_slot` / `to_slot` / `kind` / `status` / `claim_*`) rather than the `party_obligations` schema. Map them explicitly in a single `PartyObligation.fromApiJson` factory.
3. **Claim / Approve / Cancel IDs:** Flutter currently passes `claimId` to `approveGiven` and `cancelClaim` (against non-existent `party_obligation_claims`). The website API takes **`:obligationId`** on:
   - `POST /api/obligations/:id/claim-given`
   - `POST /api/obligations/:id/approve-given`
   - `POST /api/obligations/:id/cancel-claim`
4. **Audit log shape:** `GET /api/logs` returns `audit_logs` rows (`actor`, `action`, `entity_type`, `before`, `after`, `description`, `created_at`). Confirm the Dart model parses those field names.
5. **Proof uploads:** Adding birthday proofs in Flutter should upload via `GET /api/cloudinary/signature` (already exists on the server) instead of storing raw/base64 blobs or querying Supabase Storage.
6. **Admin override reason:** Check whether `PATCH /api/obligations/:id/given` and `/pending` store a `reason` string in `audit_logs` (or need a small optional `reason` field).
7. **Unrouted screen:** `PartyAdminScreen` is not linked from `PartyShellScreen`. Decide whether to keep it out of scope for now or expose it only when `user.role == 'admin'`.
8. **Missing `health` check handling:** Use `GET /api/health` only for debugging/connectivity checks, never as an auth check.
9. **Password recovery for `PartyLockGate`:** Confirm whether to keep the local lock password independent of the PartyTracker account password (recommended — local lock just protects the tab on this device, and PartyTracker account password reset goes through `POST /api/forgot-password`).

---

## 6. Realtime replacement

Because direct access to the 9 legacy Party tables is revoked, Supabase Realtime `onPostgresChanges` subscriptions in `party_controller.dart` will **stop receiving events** and should be removed.

Replacement strategy (simple, reliable, zero extra server cost):
1. **Refresh after every mutation:** After any successful `POST` / `PATCH` / `DELETE`, invalidate the affected Riverpod providers (`partyDashboardProvider`, `partyObligationsProvider`, `partyPersonsProvider`, `partyIPOsProvider`, `partyAuditLogsProvider`, `partyRulesProvider`).
2. **Pull-to-refresh** on every Party tab (already wired on Dashboard, Birthdays, IPOs, Logs).
3. **Refresh on tab open & app resume:** Re-fetch `GET /dashboard` when the user unlocks the Party tab or returns from background.
4. **Optional lightweight polling:** While the Party tab is **visible and unlocked**, optionally poll `GET /dashboard` every 30–60 seconds, pausing immediately when the user leaves the Party tab or backgrounds the app.

---

## 7. Who gets Party notifications (**never** the 30-profile fallback)

Currently, `PartyController._notifyPartyMembers()` in Flutter has a **buggy fallback**: if `party_members` is empty (and it does not exist in the live DB!), it queries:
```dart
client.from('profiles').select('id, display_name, email').limit(30)
```
That notifies up to **30 arbitrary app users** about private Party events.

### Fix
1. **Remove `_notifyPartyMembers()` and the 30-profile fallback completely** from Flutter.
2. **Single source of truth for Party members:** `public.users` where `role = 'member'` (and `slot in (1, 2, 3)` — plus `admin` if the owner wants admin notified).
3. **Explicit linking (no email matching):** Add a nullable unique column `auth_user_id uuid references auth.users(id)` to `public.users` and populate it once for the 3–4 Party members.
4. **Send notifications from the server only:** When a Party action happens in `netlify/functions/api.ts` (new birthday proposal, new IPO, special party declared, claim submitted/approved, obligation updated):
   - Query `public.users` for recipients (excluding the actor).
   - For each recipient with a non-null `auth_user_id`, insert a row into `public.notifications` (using `SUPABASE_SERVICE_ROLE_KEY`) so the existing Supabase database webhook → `push-notification` Edge Function sends the FCM push.
   - Optionally also send email using the website's existing Gmail transporter (`getEmailTransporter()`), so email secrets never live in the APK.
   - If a recipient has no `auth_user_id`, **skip push** (never fall back to arbitrary `profiles` rows or email matching).

---

## 8. Money units contract

| Layer | Unit | Example (₹50) |
|---|---|---|
| Live Supabase legacy tables (`rules_config`, `obligations`, `applications`, `ipos`) | **Whole rupees (major unit)** | `50` |
| PartyTracker website API (`GET` & `POST` / `PATCH`) | **Whole rupees (major unit)** | `50` |
| Flutter `Money.format(int amountPaise)` | **Paise (minor unit, × 100)** | `5000` |

### Strict rule
- **One conversion boundary only:** inside the new `PartyApiRepository`:
  - **On read (API → Dart model):** `paise = (rupees * 100).round()`
  - **On write (Dart model → API):** `rupees = (paise / 100).round()` (or better, send user-entered rupees directly without round-tripping through paise).
- Remove all `* 100` / `/ 100` conversions from screens, dialogs, and Riverpod providers.
- Fix the fallback defaults in `partyRulesProvider` so they match `rules_config` in rupees (no ₹50 vs ₹5,000 mismatch).

---

## 9. Proposed implementation order (after approval)

1. **Data layer:** Add `flutter_secure_storage` (+ `http` if needed), create `lib/features/party/data/party_api_client.dart` and `party_api_repository.dart` with typed exceptions and the single rupee↔paise converter.
2. **Auth & session:** Add `PartySessionController` (login, secure JWT storage, logout on app sign-out, `401` handling) and wire it right after `PartyLockGate`.
3. **Read migration:** Switch Dashboard, Birthdays, IPOs, History, Rules, and Logs providers from Supabase queries/Realtime to `PartyApiRepository`.
4. **Write migration:** Switch all mutations (`createIPO`, `applyIPO`, `updateApplication`, `addPerson`, `votePerson`, `claimGiven`, `approveGiven`, `cancelClaim`, `declareSpecialParty`) to API endpoints.
5. **Notifications cleanup:** Remove `_notifyPartyMembers()` (and the 30-profile fallback) from Flutter; add `auth_user_id` linking and server-side notification dispatch only after owner approves the DB migration.
6. **Tests & device verification:** Unit tests for API JSON mapping, rupee↔paise conversion, and `401` token clearing; manual test on two devices covering login, lock screen, every tab, and every action.

---

## 10. Decisions needed from you before implementation

1. **Website base URL:** Confirm the exact production Netlify URL for `PARTYTRACKER_API_BASE_URL`.
2. **Notification recipients:** When a Party event occurs, should push notifications go to the **other members only (`slot 1–3`)** or **members + admin**?
3. **Server-side push trigger:** Do you approve adding a nullable `auth_user_id` column on `public.users` so the PartyTracker server can send FCM pushes via the existing `public.notifications` table?
4. **Polling interval:** Should the Party tab auto-refresh every 30–60s while open, or only on tab open / resume / pull-to-refresh / after actions?
5. **`PartyAdminScreen`:** Keep it unrouted for now, or wire it for `role == 'admin'` users?
6. **Approve this plan** so we can start implementation (or tell me what to adjust).
