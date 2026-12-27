# Phase 0: Live Supabase Schema Summary (Read-Only OpenAPI Inventory)

Captured via read-only PostgREST OpenAPI metadata (`GET /rest/v1/`). Contains **table and column names only** (no rows, no keys, no tokens).

## Live `public` Tables (21 total)

### Party & Legacy Auth Tables (9)
- `users`: `id`, `username`, `display_name`, `role`, `slot`, `password_hash`, `email`, `email_verified`, `must_change_credentials`, `failed_logins`, `locked_until`, `created_at`, `updated_at`
- `persons`: `id`, `name`, `owner_slot`, `birth_day`, `birth_month`, `birth_year`, `date_is_common`, `photo`, `proofs`, `proof_strength`, `status`, `votes`, `created_by`, `decided_at`, `created_at`, `updated_at`
- `obligations`: `id`, `kind`, `ref_id`, `year`, `from_user`, `to_user`, `amount`, `status`, `given_at`, `given_by`, `created_at`, `updated_at`
- `ipos`: `id`, `name`, `type`, `expected_allotment_date`, `created_by`, `created_at`, `updated_at`
- `applications`: `id`, `ipo_id`, `user_id`, `status`, `allotment_count`, `profit`, `status_set_at`, `profit_set_at`, `created_at`, `updated_at`
- `rules_config`: `id`, `birthday_amount`, `special_party_amount`, `mainboard_amount`, `sme_threshold`, `sme_amount_below`, `sme_amount_above`, `version`, `updated_at`, `updated_by`
- `audit_logs`: `id`, `actor`, `action`, `entity`, `before`, `after`, `reason`, `created_at`
- `otps`: `id`, `user_id`, `purpose`, `code_hash`, `expires_at`, `attempts`, `used_at`, `created_at`
- `job_state`: `id`, `last_run_date`, `email_log`, `created_at`, `updated_at`

### Shared & Split Tables (12)
- `profiles`: `id`, `email`, `username`, `display_name`, `avatar_url`, `created_at`, `updated_at`
- `fcm_tokens`: `id`, `user_id`, `token`, `platform`, `updated_at`
- `notifications`: `id`, `user_id`, `module`, `title`, `body`, `data`, `route`, `is_read`, `read_at`, `created_at`
- `split_groups`: `id`, `name`, `type`, `default_currency`, `simplify_debts`, `invite_code`, `cover_path`, `created_by`, `created_at`, `updated_at`, `deleted_at`
- `split_group_members`: `id`, `group_id`, `user_id`, `placeholder_name`, `role`, `invited_email`, `joined_at`
- `split_expenses`: `id`, `group_id`, `description`, `amount`, `currency`, `expense_date`, `category`, `notes`, `receipt_path`, `split_type`, `created_by`, `created_at`, `updated_at`, `deleted_at`
- `split_expense_payers`: `id`, `expense_id`, `member_id`, `amount`, `paid`, `created_at`
- `split_expense_shares`: `id`, `expense_id`, `member_id`, `amount`, `owed`, `input_percent`, `input_shares`, `input_adjust`, `created_at`
- `split_settlements`: `id`, `group_id`, `from_member`, `to_member`, `amount`, `currency`, `paid_on`, `payment_method`, `notes`, `created_by`, `created_at`
- `split_friends`: `id`, `user_id`, `friend_id`, `friend_name`, `contact_info`, `status`, `created_at`
- `split_activity`: `id`, `group_id`, `actor_id`, `action`, `details`, `created_at`
- `split_expense_comments`: `id`, `expense_id`, `user_id`, `body`, `created_at`

## Key Verified Differences vs `SETUP_SUPABASE.sql`
1. **None of the `party_*` tables exist live.** Live uses the 9 tables above (`users`, `persons`, `obligations`, `ipos`, `applications`, `rules_config`, `audit_logs`, `otps`, `job_state`).
2. **`split_email_queue` does NOT exist live** (`HEAD /rest/v1/split_email_queue` returned `404 Not Found`), so no `party_password_recovery` rows exist there.
3. **`profiles` does NOT have `is_party_member`, `is_party_admin`, `party_slot`, or `must_change_credentials`.** Those live on `public.users` (`role`, `slot`, `must_change_credentials`).
4. **Extra sensitive tables to protect in Phase 1 RLS:** `users` (`password_hash`), `otps` (`code_hash`), `job_state` (`email_log`), and `audit_logs`.

## Still Needed From Owner (Cannot Be Read via PostgREST)
- Full DDL dump (`supabase db dump --schema public -f supabase/migrations/00000000_baseline.sql`).
- Output of `pg_policies`, `pg_publication_tables`, `information_schema.triggers`, and `information_schema.routines` from **SQL Editor**.
- **"Verify JWT"** ON/OFF state for each Edge Function (`send-email`, `friend-request-action`, `group-invite-action`, `push-notification`).
- Webhook target details (no secret values).
- Completed `docs/BEHAVIOUR.md`, confirmation of the real Party members, approval of the forgot-password change, and rotation of the Brevo/Resend key.
