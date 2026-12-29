-- Rollback for Stage 3, File 1 (20261229100001_legacy_party_cleanup.sql).
-- Restores the previous policy definitions on the 9 legacy Party tables.
-- Note: table privileges remain revoked from Step 4 unless you also re-grant them.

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
    execute format(
      'create policy "Enable all for service role" on public.%I for all to public using (true)',
      t
    );
    execute format(
      'create policy %I on public.%I for all to anon using (true) with check (true)',
      'anon_all_' || t, t
    );
    execute format(
      'create policy %I on public.%I for all to authenticated using (true) with check (true)',
      'auth_all_' || t, t
    );
  end loop;
end $$;
