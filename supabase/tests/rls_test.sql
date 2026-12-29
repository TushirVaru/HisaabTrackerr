-- Repeatable local RLS & RPC test suite for Stage 3 v2 (Files 2 & 3).
-- Runs inside a transaction and ROLLS BACK at the end.
-- Every access check executes as `anon` or `authenticated` (NEVER `postgres`).

\set ON_ERROR_STOP on
begin;

create temp table test_results (
  seq serial primary key,
  case_name text not null,
  passed boolean not null,
  detail text not null
);
grant insert, select on test_results to anon, authenticated;
grant usage, select on all sequences in schema pg_temp to anon, authenticated;

create or replace function pg_temp.act_as(p_role text, p_uid uuid default null)
returns void language plpgsql as $$
begin
  perform set_config(
    'request.jwt.claims',
    case when p_uid is null then '{}' else json_build_object('sub', p_uid::text, 'role', p_role)::text end,
    true
  );
  execute format('set local role %I', p_role);
end;
$$;

create or replace function pg_temp.act_as_admin()
returns void language plpgsql as $$
begin
  reset role;
  perform set_config('request.jwt.claims', '{}', true);
end;
$$;

create or replace function pg_temp.record(p_name text, p_ok boolean, p_detail text default '')
returns void language plpgsql as $$
begin
  insert into test_results (case_name, passed, detail) values (p_name, p_ok, p_detail);
end;
$$;

-- 5 test users (4 verified + 1 UNVERIFIED)
insert into auth.users (id, aud, role, email, email_confirmed_at, raw_app_meta_data, raw_user_meta_data, created_at, updated_at)
values
  ('11111111-1111-1111-1111-111111111111', 'authenticated', 'authenticated', 'creator@test.local',    now(), '{}', '{}', now(), now()),
  ('22222222-2222-2222-2222-222222222222', 'authenticated', 'authenticated', 'member@test.local',     now(), '{}', '{}', now(), now()),
  ('33333333-3333-3333-3333-333333333333', 'authenticated', 'authenticated', 'outsider@test.local',   now(), '{}', '{}', now(), now()),
  ('44444444-4444-4444-4444-444444444444', 'authenticated', 'authenticated', 'invitee@test.local',    now(), '{}', '{}', now(), now()),
  ('55555555-5555-5555-5555-555555555555', 'authenticated', 'authenticated', 'unverified@test.local', null,  '{}', '{}', now(), now())
on conflict (id) do nothing;

insert into public.profiles (id, email, username, display_name)
values
  ('11111111-1111-1111-1111-111111111111', 'creator@test.local',    'creator_test',    'Creator User'),
  ('22222222-2222-2222-2222-222222222222', 'member@test.local',     'member_test',     'Member User'),
  ('33333333-3333-3333-3333-333333333333', 'outsider@test.local',   'outsider_test',   'Outsider User'),
  ('44444444-4444-4444-4444-444444444444', 'invitee@test.local',    'invitee_test',    'Invitee User'),
  ('55555555-5555-5555-5555-555555555555', 'unverified@test.local', 'unverified_test', 'Unverified User')
on conflict (id) do update set email = excluded.email, username = excluded.username, display_name = excluded.display_name;

do $$
declare
  v_creator uuid := '11111111-1111-1111-1111-111111111111';
  v_member  uuid := '22222222-2222-2222-2222-222222222222';
  v_out     uuid := '33333333-3333-3333-3333-333333333333';
  v_new     uuid := '44444444-4444-4444-4444-444444444444';
  v_unver   uuid := '55555555-5555-5555-5555-555555555555';
  v_group_id uuid;
  v_other_group uuid;
  v_other_member_row uuid;
  v_invite_code text := 'TEST9999';
  v_friend_row uuid;
  v_email_req_row uuid;
  v_unver_req_row uuid;
  v_member_row uuid;
  v_creator_row uuid;
  v_placeholder_id uuid;
  v_unver_placeholder_id uuid;
  v_name_only_id uuid;
  v_exp_id uuid;
  v_cnt integer;
  v_blocked boolean;
  v_ok boolean;
  v_status text;
  v_email text;
  v_i integer;
begin
  -- ===== 1. ANON & PRIVATE HELPER CHECKS =====
  perform pg_temp.act_as('anon', null);

  v_blocked := false;
  begin perform * from public.profiles limit 1; exception when insufficient_privilege then v_blocked := true; end;
  perform pg_temp.record('anon: SELECT profiles denied', v_blocked);

  v_blocked := false;
  begin perform * from public.split_groups limit 1; exception when insufficient_privilege then v_blocked := true; end;
  perform pg_temp.record('anon: SELECT split_groups denied', v_blocked);

  v_blocked := false;
  begin perform public.send_friend_request(v_member, 'Member', null); exception when insufficient_privilege then v_blocked := true; end;
  perform pg_temp.record('anon: EXECUTE send_friend_request denied', v_blocked);

  v_blocked := false;
  begin perform public._consume_rate_limit(v_out, 'test', 5); exception when insufficient_privilege then v_blocked := true; end;
  perform pg_temp.record('anon: EXECUTE _consume_rate_limit denied', v_blocked);

  perform pg_temp.act_as('authenticated', v_out);
  v_blocked := false;
  begin perform public._consume_rate_limit(v_out, 'test', 5); exception when insufficient_privilege then v_blocked := true; end;
  perform pg_temp.record('authenticated: EXECUTE _consume_rate_limit denied', v_blocked);

  -- ===== 2. PROFILES.EMAIL CANNOT BE SPOOFED + SEARCH BY SPOOFED EMAIL =====
  perform pg_temp.act_as('authenticated', v_out);
  update public.profiles set email = 'spoofed@victim.local' where id = v_out;
  select email into v_email from public.profiles where id = v_out;
  perform pg_temp.record('profiles.email: client edit reverts to auth.users.email', v_email = 'outsider@test.local', coalesce(v_email, 'null'));

  perform pg_temp.act_as('authenticated', v_creator);
  select count(*) into v_cnt from public.search_users_minimal('spoofed@victim.local');
  perform pg_temp.record('search: spoofed email returns 0 rows', v_cnt = 0);

  select count(*) into v_cnt from public.search_users_minimal('member@test.local');
  perform pg_temp.record('search: confirmed auth.users email finds member', v_cnt = 1);

  select count(*) into v_cnt from public.search_users_minimal('unverified@test.local');
  perform pg_temp.record('search: unconfirmed email returns 0 rows', v_cnt = 0);

  select count(*) into v_cnt from public.search_users_minimal('%%%');
  perform pg_temp.record('search: wildcard %%% returns 0 (no dump)', v_cnt = 0);

  -- ===== 3. GROUP CREATION & PLACEHOLDERS (NAME-ONLY + EMAIL) =====
  perform pg_temp.act_as('authenticated', v_creator);
  v_group_id := public.create_split_group('RLS Test Trip', 'trip', 'INR', v_invite_code, array['Cash Only Bob']);
  select id into v_creator_row from public.split_group_members where group_id = v_group_id and user_id = v_creator;
  perform pg_temp.record('creator: create_split_group with name-only placeholder', v_group_id is not null and v_creator_row is not null);

  insert into public.split_group_members (group_id, placeholder_name, role)
  values (v_group_id, 'Offline Alice', 'member')
  returning id into v_name_only_id;
  perform pg_temp.record('creator: direct INSERT name-only placeholder succeeds', v_name_only_id is not null);

  insert into public.split_group_members (group_id, user_id, placeholder_name, invited_email, role)
  values (v_group_id, null, 'Invitee Placeholder', 'invitee@test.local', 'member')
  returning id into v_placeholder_id;

  insert into public.split_group_members (group_id, user_id, placeholder_name, invited_email, role)
  values (v_group_id, null, 'Unverified Placeholder', 'unverified@test.local', 'member')
  returning id into v_unver_placeholder_id;
  perform pg_temp.record('creator: add email placeholders succeeds', v_placeholder_id is not null and v_unver_placeholder_id is not null);

  -- Second group for cross-group FK / payer / share / settlement attack tests
  v_other_group := public.create_split_group('Second Group', 'other', 'INR', 'OTHR9999');
  select id into v_other_member_row from public.split_group_members where group_id = v_other_group and user_id = v_creator;

  -- ===== 4. FRIEND REQUESTS: PENDING, DECLINED, RE-SEND, EMAIL-ONLY =====
  select ok, status, friend_row_id into v_ok, v_status, v_friend_row
  from public.send_friend_request(v_member, 'Member User', 'member@test.local');
  perform pg_temp.record('creator: send_friend_request creates pending', v_ok and v_status = 'pending' and v_friend_row is not null);

  -- Direct client INSERT into split_friends is denied (must use send_friend_request RPC)
  v_blocked := false;
  begin
    insert into public.split_friends (user_id, friend_id, friend_name, status)
    values (v_creator, v_out, 'Outsider', 'pending');
  exception when others then v_blocked := true; end;
  perform pg_temp.record('attack: direct client INSERT into split_friends denied', v_blocked);

  v_blocked := false;
  begin
    insert into public.split_friends (user_id, friend_id, friend_name, status)
    values (v_creator, v_out, 'Outsider', 'accepted');
  exception when others then v_blocked := true; end;
  perform pg_temp.record('attack: sender cannot insert friend as accepted', v_blocked);

  -- Recipient declines using 'declined'
  perform pg_temp.act_as('authenticated', v_member);
  select ok, status into v_ok, v_status from public.respond_friend_request(v_friend_row, 'declined');
  perform pg_temp.record('member: decline friend request (status=declined)', v_ok and v_status = 'declined');

  -- Creator re-sends declined request
  perform pg_temp.act_as('authenticated', v_creator);
  select ok, status, friend_row_id into v_ok, v_status, v_friend_row
  from public.send_friend_request(v_member, 'Member User', 'member@test.local');
  perform pg_temp.record('creator: re-send declined request -> pending', v_ok and v_status = 'pending');

  -- Pending friend cannot use get_visible_profiles or notify_related_user
  select count(*) into v_cnt from public.get_visible_profiles(array[v_member]);
  perform pg_temp.record('pending friend: get_visible_profiles returns 0', v_cnt = 0);

  v_blocked := false;
  begin perform public.notify_related_user(v_member, 'split', 'Hi', 'Body'); exception when others then v_blocked := true; end;
  perform pg_temp.record('pending friend: notify_related_user denied', v_blocked);

  -- Recipient accepts via respond_friend_request
  perform pg_temp.act_as('authenticated', v_member);
  select ok, status into v_ok, v_status from public.respond_friend_request(v_friend_row, 'accepted');
  perform pg_temp.record('member: accept re-sent friend request', v_ok and v_status = 'accepted');

  -- Email-only request (no friend_id) to VERIFIED invitee@test.local
  perform pg_temp.act_as('authenticated', v_creator);
  select ok, status, friend_row_id into v_ok, v_status, v_email_req_row
  from public.send_friend_request(null, 'Invitee', 'invitee@test.local');
  perform pg_temp.record('creator: email-only friend request created', v_ok and v_status = 'pending');

  -- Email-only request to UNVERIFIED unverified@test.local
  select ok, status, friend_row_id into v_ok, v_status, v_unver_req_row
  from public.send_friend_request(null, 'Unverified', 'unverified@test.local');

  -- Unconfirmed user CANNOT claim email-only request
  perform pg_temp.act_as('authenticated', v_unver);
  select ok, status into v_ok, v_status from public.respond_friend_request(v_unver_req_row, 'accepted');
  perform pg_temp.record('unconfirmed email: cannot accept email-only friend request', not v_ok and v_status = 'not_authorized', coalesce(v_status, ''));

  -- Confirmed user CAN claim & accept email-only request
  perform pg_temp.act_as('authenticated', v_new);
  select ok, status into v_ok, v_status from public.respond_friend_request(v_email_req_row, 'accepted');
  perform pg_temp.record('confirmed email: claims & accepts email-only request', v_ok and v_status = 'accepted');

  -- ===== 5. IMMUTABILITY & NON-FRIEND / NON-CREATOR ADD-TO-GROUP CHECKS =====
  perform pg_temp.act_as('authenticated', v_creator);
  v_blocked := false;
  begin
    insert into public.split_group_members (group_id, user_id, role) values (v_group_id, v_out, 'member');
  exception when others then v_blocked := true; end;
  perform pg_temp.record('attack: creator cannot add non-friend outsider', v_blocked);

  -- addFriendToGroup shape: creator adds accepted friend WITH invited_email and placeholder_name=null
  insert into public.split_group_members (group_id, user_id, placeholder_name, invited_email, role)
  values (v_group_id, v_member, null, 'member@test.local', 'member')
  returning id into v_member_row;
  perform pg_temp.record('creator: addFriendToGroup (accepted friend) succeeds', v_member_row is not null);

  -- Non-creator (member) using "add to group" screen is blocked even for accepted friend or placeholder
  perform pg_temp.act_as('authenticated', v_member);
  v_blocked := false;
  begin
    insert into public.split_group_members (group_id, user_id, placeholder_name, invited_email, role)
    values (v_group_id, v_new, null, 'invitee@test.local', 'member');
  exception when others then v_blocked := true; end;
  perform pg_temp.record('non-creator: addFriendToGroup (registered user) blocked', v_blocked);

  v_blocked := false;
  begin
    insert into public.split_group_members (group_id, user_id, placeholder_name, invited_email, role)
    values (v_group_id, null, 'NonCreator Placeholder', null, 'member');
  exception when others then v_blocked := true; end;
  perform pg_temp.record('non-creator: addFriendToGroup (placeholder) blocked', v_blocked);

  perform pg_temp.act_as('authenticated', v_member);
  v_blocked := false;
  begin
    update public.split_group_members set role = 'admin' where id = v_member_row;
    if found then v_blocked := false; else v_blocked := true; end if;
  exception when others then v_blocked := true; end;
  perform pg_temp.record('attack: member cannot change own role', v_blocked);

  v_blocked := false;
  begin
    update public.split_group_members set group_id = v_other_group where id = v_member_row;
    if found then v_blocked := false; else v_blocked := true; end if;
  exception when others then v_blocked := true; end;
  perform pg_temp.record('attack: member cannot change own group_id', v_blocked);

  v_blocked := false;
  begin
    update public.split_group_members set user_id = v_out where id = v_member_row;
    if found then v_blocked := false; else v_blocked := true; end if;
  exception when others then v_blocked := true; end;
  perform pg_temp.record('attack: member cannot change own user_id', v_blocked);

  -- ===== 6. SAME-GROUP INTEGRITY ON PAYERS, SHARES, SETTLEMENTS =====
  perform pg_temp.act_as('authenticated', v_creator);
  insert into public.split_expenses (group_id, description, amount, currency, created_by)
  values (v_group_id, 'Dinner', 100000, 'INR', v_creator)
  returning id into v_exp_id;

  v_blocked := false;
  begin
    insert into public.split_expense_payers (expense_id, member_id, amount, paid)
    values (v_exp_id, v_other_member_row, 100000, 100000);
  exception when others then v_blocked := true; end;
  perform pg_temp.record('attack: payer from another group blocked', v_blocked);

  v_blocked := false;
  begin
    insert into public.split_expense_shares (expense_id, member_id, amount, owed)
    values (v_exp_id, v_other_member_row, 50000, 50000);
  exception when others then v_blocked := true; end;
  perform pg_temp.record('attack: share from another group blocked', v_blocked);

  v_blocked := false;
  begin
    insert into public.split_settlements (group_id, from_member, to_member, amount, currency, created_by)
    values (v_group_id, v_member_row, v_other_member_row, 50000, 'INR', v_creator);
  exception when others then v_blocked := true; end;
  perform pg_temp.record('attack: settlement member from another group blocked', v_blocked);

  -- Valid same-group expense + payer + share + settlement + comment + notification
  insert into public.split_expense_payers (expense_id, member_id, amount, paid) values (v_exp_id, v_creator_row, 100000, 100000);
  insert into public.split_expense_shares (expense_id, member_id, amount, owed) values (v_exp_id, v_member_row, 50000, 50000);
  insert into public.split_expense_comments (expense_id, user_id, body) values (v_exp_id, v_creator, 'Paid');
  insert into public.split_settlements (group_id, from_member, to_member, amount, currency, created_by) values (v_group_id, v_member_row, v_creator_row, 50000, 'INR', v_creator);
  perform public.notify_related_user(v_member, 'split', 'Expense Added', 'Dinner');
  perform pg_temp.record('creator: valid same-group expense + settlement + notify', true);

  -- ===== 7. JOIN BY CODE: UNCONFIRMED CANNOT CLAIM PLACEHOLDER; CONFIRMED CAN + MUTUAL FRIENDS =====
  perform pg_temp.act_as('authenticated', v_unver);
  select ok, status into v_ok, v_status from public.join_group_by_code(v_invite_code);
  perform pg_temp.act_as_admin();
  select user_id is null into v_blocked from public.split_group_members where id = v_unver_placeholder_id;
  perform pg_temp.record('unconfirmed email: cannot claim invited placeholder', v_blocked);

  perform pg_temp.act_as('authenticated', v_new);
  select ok, status into v_ok, v_status from public.join_group_by_code(v_invite_code);
  perform pg_temp.act_as_admin();
  select user_id = v_new into v_ok from public.split_group_members where id = v_placeholder_id;
  perform pg_temp.record('confirmed email: placeholder linked on join', v_ok);

  -- Mutual friendship with existing member created automatically
  select count(*) into v_cnt from public.split_friends
  where status = 'accepted'
    and ((user_id = v_new and friend_id = v_member) or (user_id = v_member and friend_id = v_new));
  perform pg_temp.record('join: mutual accepted friendship created with peer', v_cnt >= 1);

  -- ===== 8. RATE LIMITS (NO RAISE ON WRONG CODE; FRIEND REQUEST LIMIT) =====
  perform pg_temp.act_as('authenticated', v_out);
  for v_i in 1..10 loop
    select ok, status into v_ok, v_status from public.join_group_by_code('WRONG' || v_i);
  end loop;
  perform pg_temp.record('outsider: 10th wrong code returns invalid_code', not v_ok and v_status = 'invalid_code', coalesce(v_status, ''));

  select ok, status into v_ok, v_status from public.join_group_by_code('WRONG11');
  perform pg_temp.record('outsider: 11th attempt returns rate_limited', not v_ok and v_status = 'rate_limited', coalesce(v_status, ''));

  -- Friend request rate limit (20/hour)
  for v_i in 1..20 loop
    select ok, status into v_ok, v_status from public.send_friend_request(null, 'Spam ' || v_i, 'spam' || v_i || '@example.com');
  end loop;
  select ok, status into v_ok, v_status from public.send_friend_request(null, 'Spam 21', 'spam21@example.com');
  perform pg_temp.record('outsider: 21st friend request returns rate_limited', not v_ok and v_status = 'rate_limited', coalesce(v_status, ''));

  -- ===== 8b. GROUP CHAT NOTIFICATION RPC (100-message burst, counted once per message) =====
  perform pg_temp.act_as('authenticated', v_out);
  v_blocked := false;
  begin
    perform public.notify_group_chat(v_group_id, 'Intruder spam', '{}');
  exception when others then v_blocked := true; end;
  perform pg_temp.record('attack: outsider cannot call notify_group_chat', v_blocked);

  perform pg_temp.act_as('authenticated', v_creator);
  v_cnt := 0;
  for v_i in 1..100 loop
    perform public.notify_group_chat(v_group_id, 'Burst msg ' || v_i, '{}');
    v_cnt := v_cnt + 1;
  end loop;
  perform pg_temp.record('chat: burst of 100 messages succeeds', v_cnt = 100, v_cnt::text);

  perform pg_temp.act_as_admin();
  select count(*) into v_cnt from public.rpc_rate_limits where user_id = v_creator and action = 'chat_notify';
  perform pg_temp.record('chat: 100 messages counted once each (not per recipient)', v_cnt = 100, v_cnt::text);

  -- ===== 9. LEAVE & DELETE =====
  perform pg_temp.act_as('authenticated', v_member);
  delete from public.split_group_members where id = v_member_row;
  perform pg_temp.record('member: leave group succeeds', found);

  perform pg_temp.act_as('authenticated', v_out);
  delete from public.split_groups where id = v_group_id;
  perform pg_temp.record('attack: outsider cannot delete group', not found);

  perform pg_temp.act_as('authenticated', v_creator);
  delete from public.split_groups where id = v_group_id;
  perform pg_temp.record('creator: delete own group succeeds', found);
end $$;

reset role;
select seq, case when passed then 'PASS' else 'FAIL' end as result, case_name, detail
from test_results
order by seq;

select
  count(*) filter (where passed) as passed,
  count(*) filter (where not passed) as failed,
  count(*) as total
from test_results;

rollback;
