-- Database-backed, race-safe rate limit for the `username-login` Edge Function.
-- Stores ONLY a SHA-256 hash of `ip:username` and a timestamp (no raw IPs or usernames).
-- Accessible ONLY to `service_role` (revoked from public, anon, authenticated).

create table if not exists public.username_login_rate_limits (
  id bigint generated always as identity primary key,
  bucket_key text not null,
  created_at timestamptz not null default now()
);

create index if not exists idx_username_login_rate_limits_bucket_time
  on public.username_login_rate_limits (bucket_key, created_at desc);

alter table public.username_login_rate_limits enable row level security;
revoke all on public.username_login_rate_limits from public, anon, authenticated;

-- Returns true if the attempt is allowed (and records it), false if rate-limited.
-- Serialized with pg_advisory_xact_lock so parallel requests cannot bypass the limit.
create or replace function public.consume_username_login_attempt(
  p_bucket_key text,
  p_max_attempts integer default 15,
  p_window_seconds integer default 900
)
returns boolean
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_clean text := trim(coalesce(p_bucket_key, ''));
  v_recent integer;
begin
  if v_clean = '' then
    return false;
  end if;

  perform pg_advisory_xact_lock(hashtextextended('username_login:' || v_clean, 0));

  -- Opportunistically prune old rows for this bucket.
  delete from public.username_login_rate_limits
  where bucket_key = v_clean
    and created_at < now() - make_interval(secs => greatest(p_window_seconds, 60));

  select count(*) into v_recent
  from public.username_login_rate_limits
  where bucket_key = v_clean
    and created_at >= now() - make_interval(secs => greatest(p_window_seconds, 60));

  if v_recent >= greatest(p_max_attempts, 1) then
    return false;
  end if;

  insert into public.username_login_rate_limits (bucket_key)
  values (v_clean);

  return true;
end;
$$;

revoke execute on function public.consume_username_login_attempt(text, integer, integer) from public, anon, authenticated;
grant execute on function public.consume_username_login_attempt(text, integer, integer) to service_role;
