# Phase 0: Party Legacy Schema Audit & Mapping Proposal

> **Live schema overrides `SETUP_SUPABASE.sql`.** No `party_*` tables will be created. This document records verified live findings and proposes how to map every Party read/write onto the existing legacy tables. **Awaiting owner approval before any code or DB change.**

## 0. Critical Question First: Is the Old PartyTracker Website / Scheduled Job Still Live?
> **CONFIRMED BY OWNER: YES — ACTIVE.**
> The old PartyTracker website and/or scheduled job (`job_state`, `otps`, `users`) **is actively using this database**.

**Hard constraints for Phase 1 and Phase 2:**
- Do **NOT** rename, drop, or alter existing columns, types, constraints, or rupee units on `users`, `persons`, `obligations`, `ipos`, `applications`, `rules_config`, `audit_logs`, `otps`, or `job_state`.
- Do **NOT** change the shape of `persons.votes` or `obligations.amount` (rupees).
- Any identity bridge column added to `public.users` (e.g., nullable `auth_user_id`) must be strictly **additive** so existing website/job queries keep working unchanged.
- **Confirmed from hosting env-var names (no values viewed):**
  - Has **`SUPABASE_SERVICE_ROLE_KEY`** (used by Netlify/server Functions — **bypasses RLS**).
  - Also has **`VITE_SUPABASE_ANON_KEY`** and **`VITE_SUPABASE_URL`** (verify in Phase 1 whether browser JS reads any table directly via `anon`, vs going through Functions).
  - Also uses `JWT_SECRET`, `GMAIL_USER`, `GMAIL_APP_PASSWORD`, `CLOUDINARY_*`, `APP_URL`.
  - **Key-rotation warning:** If the Supabase JWT secret / `service_role` key is rotated in Phase 1, update **`SUPABASE_SERVICE_ROLE_KEY`** and **`VITE_SUPABASE_ANON_KEY`** in the old website's hosting settings at the same time so it doesn't go down.

---

## 1. Verified Identity Gap: `public.users.id` vs `auth.users.id` (`profiles.id`)
Read-only comparison against live Supabase:
- `public.users`: **4 rows** (`admin` with `slot = null`, plus `member` slots `1`, `2`, `3`).
- `public.profiles`: **3 rows**.
- **ID overlap: 0 of 4.** Every single `public.users.id` returned `id_matches_profiles = False`.

Therefore, **assuming `auth.uid() == public.users.id` is broken** for every Party write and RLS rule.

### Verified Live Money Units
- `rules_config` sample: `birthday_amount = 50.00`, `special_party_amount = 100.00`, `mainboard_amount = 50.00`, `sme_threshold = 1000.00`, `sme_amount_below = 50.00`, `sme_amount_above = 100.00`, `version = 2`.
- `obligations` sample: `amount = 50.00` (rupees, NOT paise).

---

## 2. Verification of Every Party Write in `party_controller.dart`

| # | Method | Currently writes to | Live table | Verified status |
|---|---|---|---|---|
| 1 | `_notifyPartyMembers` (`:36–48`) | Reads `party_members`, falls back to `profiles.limit(30)` | `users` (no `party_members`) | **BROKEN — confirmed.** `party_members` fails with `PGRST205`, caught silently, so it falls back to notifying up to **30 arbitrary app users**. |
| 2 | `proposePerson` (`:98`) | `party_persons` | `persons` | **BROKEN** (`party_persons` does not exist). |
| 3 | `votePerson` (`:130`) | `party_person_votes` | `persons.votes` (column on `persons`) | **BROKEN** (`party_person_votes` does not exist). |
| 4 | `addIPO` (`:155`) | `party_ipos` | `ipos` | **BROKEN** (`party_ipos` does not exist). |
| 5 | `applyIPO` (`:184`) | `party_applications` | `applications` | **BROKEN** (`party_applications` does not exist). |
| 6 | `updateApplication` (`:208`) | `party_applications` | `applications` | **BROKEN** (`party_applications` does not exist). |
| 7 | `claimGiven` (`:231`) | `party_obligation_claims` | *(no live table — check `obligations.status` / `given_at` / `given_by`)* | **BROKEN** (`party_obligation_claims` does not exist). |
| 8 | `approveGiven` (`:257`) | `party_obligation_approvals` | *(no live table)* | **BROKEN** (`party_obligation_approvals` does not exist). |
| 9 | `cancelClaim` (`:281`) | `party_obligation_claims` | *(no live table)* | **BROKEN** (`party_obligation_claims` does not exist). |
| 10 | `declareSpecialParty` (`:301–318`) | `obligations` first (fallback `party_obligations`) | `obligations` | **BROKEN.** Writes `auth.uid()` into `from_user` (doesn't match any `public.users.id`) and `'group'` into `to_user`; fallback writes paise into non-existent `party_obligations`. |
| 11 | `adminSetObligationStatus` (`:344–356`) | `party_obligations`, `party_audit_logs` | `obligations`, `audit_logs` | **BROKEN** (neither `party_*` table exists). |
| 12 | `adminUpdateRules` (`:382–397`) | `party_rules`, `party_audit_logs` | `rules_config`, `audit_logs` | **BROKEN** (neither `party_*` table exists). |

---

## 3. Proposed Mapping to Existing Legacy Tables (NO `party_*` Tables Created)

### A. Identity Bridge: `auth.users.id` ↔ `public.users.id`
Recommended **least-invasive** approach (works whether or not the old website is still live):
1. Add a nullable column `auth_user_id uuid unique references auth.users(id)` on `public.users` (via a reviewed Phase 1 migration), **OR** keep a tiny read-only mapping helper `current_party_user_id()` (`SECURITY DEFINER`, fixed `search_path`) that matches `public.users.email` to the **verified** JWT email (`auth.jwt() ->> 'email'` with `email_confirmed_at IS NOT NULL`).
2. Add a matching helper `is_party_member()` and `is_party_admin()` used by RLS on **all 9 legacy Party tables** (`users`, `persons`, `obligations`, `ipos`, `applications`, `rules_config`, `audit_logs`, `otps`, `job_state`).
3. Never expose `users.password_hash`, `otps.code_hash`, or `job_state.email_log` to client roles (`SELECT` column restriction or server-only access).

### B. Table-by-Table Write Mapping (Exact Rupees Stored in DB)
| Action | Proposed Live Target | Notes |
|---|---|---|
| `_notifyPartyMembers` | Query `public.users` (excluding `admin` or keeping configured slots) mapped to `profiles.id` via verified `email` | **Remove** the `profiles.limit(30)` fallback completely. |
| `proposePerson` | `public.persons` (`created_by = party_user_id`, `owner_slot`, `birth_day`, `birth_month`, `birth_year`, `status`) | Matches existing live columns. |
| `votePerson` | Update `public.persons.votes` JSON/array via server RPC (or confirm exact `votes` shape from `pg_constraint` / sample row) | Avoids race conditions between concurrent votes. |
| `addIPO` | `public.ipos` (`name`, `type`, `expected_allotment_date`, `created_by = party_user_id`) | Matches live columns. |
| `applyIPO` / `updateApplication` | `public.applications` (`ipo_id`, `user_id = party_user_id`, `status`, `allotment_count`, `profit` in **rupees**) | Stop multiplying/dividing incorrectly across layers. |
| `claimGiven` / `approveGiven` / `cancelClaim` | Confirm with owner whether to drive via `obligations.status` / `given_at` / `given_by` directly (or defer as new feature) | Live has **no** separate claims/approvals tables. |
| `declareSpecialParty` | Server RPC inserting into `public.obligations` with `kind = 'special'`, `from_user = party_user_id`, `to_user = <each other member's users.id>`, `amount = rules_config.special_party_amount` (rupees), `year = current IST year` | Matches existing obligation shape (per-member rows in rupees). |
| `adminSetObligationStatus` | `public.obligations` + `public.audit_logs` (`actor`, `action`, `entity`, `before`, `after`, `reason`) | Admin-only via RLS/RPC. |
| `adminUpdateRules` | `public.rules_config` (amounts in **rupees**, increment `version`) + `public.audit_logs` | Admin-only via RLS/RPC. |

## 4. Decisions Needed Before Any Party Code or Migration
1. Is the old PartyTracker website or scheduled job (`job_state`, `otps`) still active against this database?
2. Which real `public.users` rows (from query #8 in `PHASE0_BACKEND_INVENTORY.md`) map to your active Supabase Auth accounts?
3. Do you approve the `auth_user_id` / verified-email mapping helper and the legacy-table write mapping above?
4. For `claimGiven` / `approveGiven` / `cancelClaim`, should we keep them deferred (Phase 2 report) or map them directly onto `obligations.status`?
