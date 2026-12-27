# Phase 0: Backend Schema Inventory (Action Required From Owner)

## Why This Matters
`SETUP_SUPABASE.sql` in this repository does **not** match the live Supabase database:
- The app reads `profiles.is_party_member`, `profiles.is_party_admin`, `profiles.party_slot`, `profiles.must_change_credentials`.
- The app reads legacy Party tables (`users`, `obligations`, `persons`, `ipos`, `rules_config`, `audit_logs`) in addition to the `party_*` tables created by `SETUP_SUPABASE.sql`.
- `supabase/migrations/20261219_fcm_tokens.sql` creates `public.fcm_tokens`.
- **Every later phase (especially Phase 1 RLS tightening) must be written against the REAL live schema, not the stale `SETUP_SUPABASE.sql`.**

## Known Divergence (`SETUP_SUPABASE.sql` vs App Code)

| Area | `SETUP_SUPABASE.sql` | App / Live Queries |
|---|---|---|
| `party_*` tables | `party_members`, `party_ipos`, `party_applications`, `party_obligations`, `party_obligation_claims`, `party_obligation_approvals`, `party_persons`, `party_person_votes`, `party_rules`, `party_audit_logs` | Also queries `users`, `persons`, `obligations`, `ipos`, `rules_config`, `audit_logs` |
| `fcm_tokens` | Not in `SETUP_SUPABASE.sql` | In `supabase/migrations/20261219_fcm_tokens.sql` (confirmed live) |
| RLS policies | Loops over **all** public tables creating `FOR ALL USING (true)` for `anon` and `authenticated` | Live policies **must be verified** |
| Realtime publication | Adds `split_groups`, `split_group_members`, `split_expenses`, `split_settlements`, `notifications`, `split_email_queue` | App also subscribes to `split_activity`, `split_friends`, `split_expense_payers`, `split_expense_shares`, and Party tables |
| `split_activity` columns | Need live verification (`actor_id`, `action`, `details` confirmed via REST sample) | `group-invite-action` writes legacy columns (`actor`, `actor_name`, `type`, `entity_id`, `payload`) |

## Exact Commands / Queries for the Owner to Run (Read-Only)

1. **Schema dump** (from a machine with Supabase CLI linked to the project):
   ```bash
   supabase db dump --schema public -f supabase/migrations/00000000_baseline.sql
   ```
2. **In Supabase Dashboard → SQL Editor**, run these **read-only** queries and share the output:
   ```sql
   -- 1. All RLS policies on public and storage
   select * from pg_policies where schemaname in ('public', 'storage');

   -- 2. All tables in Supabase Realtime publication
   select * from pg_publication_tables where pubname = 'supabase_realtime';

   -- 3. All triggers in public schema
   select event_object_table, trigger_name, action_timing, event_manipulation, action_statement
   from information_schema.triggers
   where trigger_schema = 'public'
   order by event_object_table, trigger_name;

   -- 4. All functions in public schema
   select routine_name, security_type, data_type
   from information_schema.routines
   where routine_schema = 'public'
   order by routine_name;

   -- 5. Tables with RLS enabled or disabled (catches tables with security off!)
   select relname, relrowsecurity from pg_class
   where relnamespace = 'public'::regnamespace and relkind = 'r'
   order by relname;

   -- 6. Exact column types in public schema
   select table_name, column_name, data_type from information_schema.columns
   where table_schema = 'public'
   order by table_name, ordinal_position;

   -- 7. Constraints & FK cascade rules (shows what gets deleted with a member)
   select conrelid::regclass, pg_get_constraintdef(oid) from pg_constraint
   where connamespace = 'public'::regnamespace
   order by conrelid::regclass::text;

   -- 8. Real Party users (for owner confirmation of members/slots)
   select id, display_name, role, slot, email from public.users order by slot;
   ```
3. **In Supabase Dashboard → Integrations → Database Webhooks**, share each webhook's name, table, events, and target URL (do **not** paste secret values).
4. **In Supabase Dashboard → Edge Functions**, share the **Verify JWT** toggle state (ON/OFF) for each function:
   - `send-email`
   - `friend-request-action`
   - `group-invite-action`
   - `push-notification`
