-- Stage 3, File 1 of 3: Legacy Party table policy cleanup.
-- Step 4 already revoked table privileges from anon/authenticated.
-- This drops leftover permissive policies for defense-in-depth. RLS stays ENABLED.
-- `service_role` bypasses RLS automatically, so PartyTracker website & daily-job keep working.

do $$
declare
  t text;
  legacy_tables text[] := array[
    'applications',
    'audit_logs',
    'ipos',
    'job_state',
    'obligations',
    'otps',
    'persons',
    'rules_config',
    'users'
  ];
begin
  foreach t in array legacy_tables loop
    execute format('drop policy if exists "Enable all for service role" on public.%I', t);
    execute format('drop policy if exists %I on public.%I', 'anon_all_' || t, t);
    execute format('drop policy if exists %I on public.%I', 'auth_all_' || t, t);
    -- Ensure RLS remains enabled.
    execute format('alter table public.%I enable row level security', t);
  end loop;
end $$;
