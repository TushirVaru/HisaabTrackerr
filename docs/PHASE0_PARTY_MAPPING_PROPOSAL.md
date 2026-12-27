# Phase 0: Party Mapping Specification (Verified From `C:\Work\PartyTracker` Source)

> **Status:** Proposal only — **NOT approved yet.** Zero code or database changes made.
> **Source read (read-only):** `C:\Work\PartyTracker\supabase-schema.sql`, `netlify/functions/api.ts`, `netlify/functions/daily-job.ts`, and `src/lib/supabase.ts`.

---

## 1. Database Keys Used by the Old PartyTracker Website

| Context | File | Key Used | RLS Impact |
|---|---|---|---|
| **Server API** | `netlify/functions/api.ts:17–24` | `SUPABASE_SERVICE_ROLE_KEY` (with fallback chain down to `VITE_SUPABASE_ANON_KEY`) — **confirmed present in Netlify env vars** | `service_role` **bypasses RLS** |
| **Scheduled Daily Job** | `netlify/functions/daily-job.ts:7–15` | `SUPABASE_SERVICE_ROLE_KEY` (same fallback chain) | `service_role` **bypasses RLS** |
| **Browser Client** | `src/lib/supabase.ts:1–10` | Creates `supabase` with `VITE_SUPABASE_URL` + `VITE_SUPABASE_ANON_KEY` — **unused anywhere else in `src/`** (all reads/writes go through `/.netlify/functions/api`) | Safe to tighten `anon` / `authenticated` RLS without breaking the website UI |

> **Important RLS bug in `C:\Work\PartyTracker\supabase-schema.sql` (lines 209–217):**
> Every policy reads `CREATE POLICY "Enable all for service role" ON <table> FOR ALL USING (true);` **without `TO service_role`**. In PostgreSQL, omitting `TO` applies the policy to **`PUBLIC`** (including `anon` and `authenticated`).

---

## 2. Explicit Identity Bridge (NO Email Matching)

Per owner instruction:
- Add **additive, nullable** column to `public.users`:
  ```sql
  ALTER TABLE public.users
    ADD COLUMN IF NOT EXISTS auth_user_id UUID UNIQUE REFERENCES auth.users(id);
  ```
- Backfill the 3 member rows (slots 1, 2, 3) and optional admin row explicitly by ID (one-time reviewed migration after owner confirms `public.users` rows).
- Helper functions (`SECURITY DEFINER`, fixed `search_path = public`):
  - `current_party_user_id()` → `SELECT id FROM public.users WHERE auth_user_id = auth.uid()`
  - `is_party_member()` → `EXISTS (SELECT 1 FROM public.users WHERE auth_user_id = auth.uid() AND role IN ('member', 'admin'))`
  - `is_party_admin()` → `EXISTS (SELECT 1 FROM public.users WHERE auth_user_id = auth.uid() AND role = 'admin')`
- **No email matching anywhere.**

### `users.select()` Warning Before Restricting Columns
- **Old website (`api.ts`, `daily-job.ts`):** Calls `supabase.from('users').select('*')` using `service_role`, which ignores column-level revokes on `anon`/`authenticated`.
- **Flutter app (`party_controller.dart:579`):** Calls `client.from('users').select()` (all columns including **`password_hash`**, `email`, `failed_logins`, `locked_until`!).
- **Required order before Phase 1 restricts columns:**
  1. Update `party_controller.dart:579` to select only safe display columns (`.select('id, username, display_name, role, slot, auth_user_id')`).
  2. Then run `REVOKE SELECT ON public.users FROM anon, authenticated;` and grant `SELECT (id, username, display_name, role, slot, auth_user_id)` to `authenticated` (or expose via a view/RPC).

---

## 3. Exact Schema, Shapes, Status Values & Server Writes

### A. `persons` (Birthdays)
- **Columns:** `id`, `name`, `owner_slot (1|2|3)`, `birth_day (1–31)`, `birth_month (1–12)`, `birth_year`, `date_is_common`, `photo`, `proofs (JSONB[])`, `proof_strength ('strong'|'weak')`, `status ('pending'|'approved'|'rejected')`, `votes (JSONB[])`, `created_by (UUID -> users.id)`, `decided_at`, `created_at`, `updated_at`.
- **Unique:** `UNIQUE(owner_slot, name)`.
- **`POST /api/persons` writes:** `status: 'pending'`, `votes: []`, `proof_strength: hasNonText ? 'strong' : 'weak'`, `created_by: req.user.userId` (`users.id`).
- **Exact `votes` JSONB shape (`api.ts:1278–1282`):**
  ```json
  [
    { "voter_slot": 2, "vote": "yes", "voted_at": "2026-12-27T06:00:00.000Z" }
  ]
  ```
- **Voting rules:**
  - Owner (`person.owner_slot === slot`) cannot vote (automatic `yesCount = 1`).
  - Each other slot may vote `'yes'` or `'no'` once while `status === 'pending'`.
  - `yesCount >= 2` → `status = 'approved'`, `decided_at = now()`, runs `ensureBirthdayObligations()`.
  - `noCount >= 2` → `status = 'rejected'`, `decided_at = now()`.
- **Audit entry:** `action: 'create_person'` / `'vote_person'`, `entity: 'person'`, `actor: users.id`.

### B. `ipos` & `applications`
- **`ipos` columns:** `id`, `name (UNIQUE)`, `type ('mainboard'|'sme')`, `expected_allotment_date (DATE)`, `created_by (UUID -> users.id)`.
- **`applications` columns:** `id`, `ipo_id (FK -> ipos.id ON DELETE CASCADE)`, `user_id (UUID -> users.id)`, `status ('awaiting'|'allotted'|'not_allotted')`, `allotment_count (INTEGER)`, `profit (NUMERIC(10,2) rupees)`, `status_set_at`, `profit_set_at`.
- **Unique:** `UNIQUE(ipo_id, user_id)`.
- **Note:** Flutter currently inserts `'applied'`, which **violates** the `CHECK (status IN ('awaiting', 'allotted', 'not_allotted'))` constraint.
- **Role rule:** Only `role = 'member'` (slots 1, 2, 3) may apply; `admin` is blocked.
- **Audit entries:** `create_ipo` (`entity: 'ipo'`), `apply_ipo` / `update_application` (`entity: 'application'`).

### C. `obligations` (All Amounts in RUPEES `NUMERIC(10,2)`)
- **Columns:** `id`, `kind ('ipo'|'birthday'|'special')`, `ref_id (TEXT)`, `year (INTEGER)`, `from_user (UUID -> users.id)`, `to_user (UUID -> users.id)`, `amount (NUMERIC(10,2) rupees)`, `status ('pending'|'given')`, `given_at`, `given_by (UUID -> users.id)`.
- **Unique:** `UNIQUE(kind, ref_id, year, from_user, to_user)`.
- **Exact row generation rules:**
  - **Birthday (`daily-job.ts`):** `kind = 'birthday'`, `ref_id = "${person.id}-${year}"`, `year = IST year`, 2 rows (`from_user = owner.id`, `to_user = each other member.id`), `amount = rules.birthday_amount`, `status = 'pending'`.
  - **Special Party (`api.ts:2176–2228`):** Max 1 per user per year. `kind = 'special'`, `ref_id = "special-${user.id}-${year}"`, `year = current year`, 2 rows (`from_user = user.id`, `to_user = each other member.id`), `amount = rules.special_party_amount`, `status = 'pending'`.
  - **IPO Settlement (`api.ts:1665–1756`):** Runs when all member applications are decided (and SME allotted rows have non-null `profit`).
    - If `allotted.length === 0` or `notAllotted.length === 0`: deletes pending rows for that IPO.
    - `amount = type === 'mainboard' ? rules.mainboard_amount : (profit <= rules.sme_threshold ? rules.sme_amount_below : rules.sme_amount_above)`.
    - 1 row per `(allotted.user_id -> not_allotted.user_id)` with `kind = 'ipo'`, `ref_id = ipoId`, `status = 'pending'`.
    - Audit: `actor = null`, `action = 'ipo_settlement'`, `entity = 'obligation'`.

### D. `rules_config` (Rupees `NUMERIC(10,2)`)
- **Columns:** `id`, `birthday_amount` (default `50`), `special_party_amount` (default `100`), `mainboard_amount` (default `50`), `sme_threshold` (default `1000`), `sme_amount_below` (default `50`), `sme_amount_above` (default `100`), `version` (incremented on update), `updated_by (UUID -> users.id)`.
- **Audit entry:** `actor = admin users.id`, `action = 'admin_update_rules_config'`, `entity = 'rules_config'`, `before`, `after`.

### E. `audit_logs`
- **Columns:** `id`, `actor (UUID -> users.id, nullable)`, `action (TEXT)`, `entity (TEXT: 'auth'|'user'|'person'|'ipo'|'application'|'obligation'|'rules_config')`, `before (JSONB)`, `after (JSONB)`, `reason (TEXT)`, `created_at`.

### F. Claims & Approvals — **DEFERRED**
- In the old website (`api.ts:1790–1982`), claims and approvals are **not** stored in separate tables — they are reconstructed by scanning `audit_logs` (`entity = 'obligation'`, `action IN ('party_claim_given', 'party_approval', 'party_claim_rejected', 'party_settled_approved')`). When `totalApprovals >= 2` (or admin approves), `obligations` is updated to `status = 'given'`, `given_at = now()`, `given_by = claim.claimed_by`.
- **Per owner instruction:** `claimGiven`, `approveGiven`, and `cancelClaim` are **deferred** from the mapping until Phase 2 / explicit approval.

---

## 4. Proposed Mapping for Flutter App (Requires Owner Approval)

| Flutter Action | Proposed Target & Rules |
|---|---|
| `proposePerson` | Insert into `persons` (`created_by = current_party_user_id()`, `status = 'pending'`, `votes = []`, `proof_strength`) + `audit_logs` (`create_person`, `person`). |
| `votePerson` | Server RPC appending `{ voter_slot, vote, voted_at }` into `persons.votes`, rejecting owner or repeat vote, updating `status`/`decided_at` + `audit_logs` (`vote_person`, `person`). |
| `addIPO` | Insert into `ipos` (`created_by = current_party_user_id()`) + optional `applications` row with `status = 'awaiting'` + `audit_logs`. |
| `applyIPO` | Insert into `applications` (`user_id = current_party_user_id()`, `status = 'awaiting'`; members only) + `audit_logs`. |
| `updateApplication` | Update `applications` (`status` in `'allotted'|'not_allotted'`, `allotment_count`, `profit` in **rupees**) + `audit_logs`. *(Settlement RPC can be added after approval.)* |
| `declareSpecialParty` | Server RPC inserting **2 rows** into `obligations` (`kind = 'special'`, `ref_id = 'special-' || party_uid || '-' || year`, `from_user = party_uid`, `to_user = each other member`, `amount = rules_config.special_party_amount` rupees, `status = 'pending'`). |
| `adminSetObligationStatus` | Update `obligations` (`status` in `'pending'|'given'`, `given_at`, `given_by`) + `audit_logs` (`mark_given` / `unmark_given`). |
| `adminUpdateRules` | Update `rules_config` (rupees, `version + 1`, `updated_by = party_uid`) + `audit_logs` (`admin_update_rules_config`). |
| `_notifyPartyMembers` | Look up `users.auth_user_id` (where `role = 'member'` and `auth_user_id IS NOT NULL`). **Remove `profiles.limit(30)` fallback.** |
| `claimGiven` / `approveGiven` / `cancelClaim` | **DEFERRED.** |
| `users` read in `party_controller.dart:579` | Change `.select()` → `.select('id, username, display_name, role, slot, auth_user_id')` **before** revoking `password_hash` from `authenticated`. |

---

## 5. Additional Security Finding Noted From Old Website Source
*(For Phase 1 awareness only — not touched in Phase 0.)*
- `api.ts:288–290` contains hardcoded default-password checks (`admin123` / `user123`) that bypass bcrypt when matched, and an offline fallback with hardcoded accounts (`api.ts:220–226`). Flagged for owner review separately from this repo's Phase 1.
