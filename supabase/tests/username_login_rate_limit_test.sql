-- Repeatable local test for Postgres-backed username-login rate limit.
-- Runs inside a transaction and rolls back at the end.

\set ON_ERROR_STOP on
begin;

create temp table ul_results (
  seq serial primary key,
  case_name text not null,
  passed boolean not null,
  detail text not null
);
grant insert, select on ul_results to anon, authenticated, service_role;
grant usage, select on all sequences in schema pg_temp to anon, authenticated, service_role;

do $$
declare
  v_blocked boolean;
  v_allowed boolean;
  v_i integer;
  v_bucket text := encode(digest('127.0.0.1:testuser', 'sha256'), 'hex');
  v_other  text := encode(digest('127.0.0.1:otheruser', 'sha256'), 'hex');
begin
  -- 1. anon CANNOT execute consume_username_login_attempt or read table
  set local role anon;
  v_blocked := false;
  begin perform public.consume_username_login_attempt(v_bucket, 15, 900); exception when insufficient_privilege then v_blocked := true; end;
  insert into ul_results (case_name, passed, detail) values ('anon: EXECUTE consume_username_login_attempt denied', v_blocked, '');

  v_blocked := false;
  begin perform * from public.username_login_rate_limits limit 1; exception when insufficient_privilege then v_blocked := true; end;
  insert into ul_results (case_name, passed, detail) values ('anon: SELECT username_login_rate_limits denied', v_blocked, '');

  -- 2. authenticated CANNOT execute or read table
  set local role authenticated;
  v_blocked := false;
  begin perform public.consume_username_login_attempt(v_bucket, 15, 900); exception when insufficient_privilege then v_blocked := true; end;
  insert into ul_results (case_name, passed, detail) values ('authenticated: EXECUTE consume_username_login_attempt denied', v_blocked, '');

  v_blocked := false;
  begin perform * from public.username_login_rate_limits limit 1; exception when insufficient_privilege then v_blocked := true; end;
  insert into ul_results (case_name, passed, detail) values ('authenticated: SELECT username_login_rate_limits denied', v_blocked, '');

  -- 3. service_role CAN call: attempts 1..15 allowed, 16th blocked
  set local role service_role;
  for v_i in 1..15 loop
    v_allowed := public.consume_username_login_attempt(v_bucket, 15, 900);
  end loop;
  insert into ul_results (case_name, passed, detail) values ('service_role: 15th attempt allowed', v_allowed = true, v_allowed::text);

  v_allowed := public.consume_username_login_attempt(v_bucket, 15, 900);
  insert into ul_results (case_name, passed, detail) values ('service_role: 16th attempt blocked (rate limited)', v_allowed = false, v_allowed::text);

  -- 4. Different bucket is independent and allowed
  v_allowed := public.consume_username_login_attempt(v_other, 15, 900);
  insert into ul_results (case_name, passed, detail) values ('service_role: separate username bucket allowed', v_allowed = true, v_allowed::text);
end $$;

reset role;
select seq, case when passed then 'PASS' else 'FAIL' end as result, case_name, detail from ul_results order by seq;
select count(*) filter (where passed) as passed, count(*) filter (where not passed) as failed, count(*) as total from ul_results;

rollback;
