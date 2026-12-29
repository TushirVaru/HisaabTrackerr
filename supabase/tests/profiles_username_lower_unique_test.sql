-- Repeatable local test for case-insensitive unique index on public.profiles.username.
-- Runs inside a transaction and rolls back at the end.

\set ON_ERROR_STOP on
begin;

create temp table uq_results (
  seq serial primary key,
  case_name text not null,
  passed boolean not null,
  detail text not null
);

do $$
declare
  v_id1 uuid := '00000000-0000-4000-8000-00000000a001';
  v_id2 uuid := '00000000-0000-4000-8000-00000000a002';
  v_id3 uuid := '00000000-0000-4000-8000-00000000a003';
  v_id4 uuid := '00000000-0000-4000-8000-00000000a004';
  v_blocked boolean;
  v_ok boolean;
begin
  -- Seed minimal auth.users rows for FK constraints.
  insert into auth.users (id, email, aud, role, created_at, updated_at)
  values
    (v_id1, 'uq_test_1@test.local', 'authenticated', 'authenticated', now(), now()),
    (v_id2, 'uq_test_2@test.local', 'authenticated', 'authenticated', now(), now()),
    (v_id3, 'uq_test_3@test.local', 'authenticated', 'authenticated', now(), now()),
    (v_id4, 'uq_test_4@test.local', 'authenticated', 'authenticated', now(), now());

  -- 1. First username insert succeeds.
  v_ok := false;
  begin
    insert into public.profiles (id, email, username, display_name)
    values (v_id1, 'uq_test_1@test.local', 'CaseTestUser', 'User 1');
    v_ok := true;
  exception when others then
    v_ok := false;
  end;
  insert into uq_results (case_name, passed, detail) values ('insert initial username CaseTestUser succeeds', v_ok, '');

  -- 2. Different casing of same username is rejected (23505).
  v_blocked := false;
  begin
    insert into public.profiles (id, email, username, display_name)
    values (v_id2, 'uq_test_2@test.local', 'casetestuser', 'User 2');
  exception when unique_violation then
    v_blocked := true;
  end;
  insert into uq_results (case_name, passed, detail) values ('insert lowercase casetestuser rejected (unique_violation)', v_blocked, '');

  -- 3. Mixed casing of same username is rejected (23505).
  v_blocked := false;
  begin
    insert into public.profiles (id, email, username, display_name)
    values (v_id2, 'uq_test_2@test.local', 'CASETESTUSER', 'User 2');
  exception when unique_violation then
    v_blocked := true;
  end;
  insert into uq_results (case_name, passed, detail) values ('insert uppercase CASETESTUSER rejected (unique_violation)', v_blocked, '');

  -- 4. Distinct username succeeds.
  v_ok := false;
  begin
    insert into public.profiles (id, email, username, display_name)
    values (v_id2, 'uq_test_2@test.local', 'OtherTestUser', 'User 2');
    v_ok := true;
  exception when others then
    v_ok := false;
  end;
  insert into uq_results (case_name, passed, detail) values ('insert distinct username OtherTestUser succeeds', v_ok, '');

  -- 5. Multiple NULL usernames are allowed (partial index).
  v_ok := false;
  begin
    insert into public.profiles (id, email, username, display_name)
    values
      (v_id3, 'uq_test_3@test.local', null, 'User 3'),
      (v_id4, 'uq_test_4@test.local', null, 'User 4');
    v_ok := true;
  exception when others then
    v_ok := false;
  end;
  insert into uq_results (case_name, passed, detail) values ('multiple NULL usernames allowed', v_ok, '');
end $$;

select seq, case when passed then 'PASS' else 'FAIL' end as result, case_name, detail from uq_results order by seq;
select count(*) filter (where passed) as passed, count(*) filter (where not passed) as failed, count(*) as total from uq_results;

rollback;
