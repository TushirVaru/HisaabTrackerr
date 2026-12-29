-- Stage 3, File 2 of 3 (v2): Additive SECURITY DEFINER helpers and RPCs.
-- Every client-callable SECURITY DEFINER function:
--   1. checks `auth.uid() is not null`
--   2. sets fixed `search_path = public, pg_temp`
--   3. revokes EXECUTE from PUBLIC and anon (authenticated only)
-- Rate limits use pg_advisory_xact_lock so parallel calls cannot bypass them.

-- Rate-limit log table (service_role / SECURITY DEFINER only).
create table if not exists public.rpc_rate_limits (
  id bigint generated always as identity primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  action text not null,
  created_at timestamptz not null default now()
);

create index if not exists idx_rpc_rate_limits_user_action_time
  on public.rpc_rate_limits (user_id, action, created_at desc);

alter table public.rpc_rate_limits enable row level security;
revoke all on public.rpc_rate_limits from anon, authenticated;

-- Internal race-safe rate-limit helper (NOT callable by clients).
create or replace function public._consume_rate_limit(
  p_user_id uuid,
  p_action text,
  p_max_per_hour integer
)
returns boolean
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_recent integer;
begin
  -- Serialize parallel calls for the same (user, action) until transaction ends.
  perform pg_advisory_xact_lock(hashtextextended(p_user_id::text || ':' || p_action, 0));

  select count(*) into v_recent
  from public.rpc_rate_limits
  where user_id = p_user_id
    and action = p_action
    and created_at >= now() - interval '1 hour';

  if v_recent >= p_max_per_hour then
    return false;
  end if;

  insert into public.rpc_rate_limits (user_id, action)
  values (p_user_id, p_action);

  return true;
end;
$$;
revoke execute on function public._consume_rate_limit(uuid, text, integer) from public, anon, authenticated;

-- Returns caller's lowercase email from auth.users ONLY if email is confirmed.
create or replace function public.current_verified_email()
returns text
language plpgsql
stable
security definer
set search_path = public, pg_temp
as $$
declare
  v_email text;
begin
  if auth.uid() is null then
    return null;
  end if;
  select lower(trim(u.email))
  into v_email
  from auth.users u
  where u.id = auth.uid()
    and u.email_confirmed_at is not null
    and u.email is not null;
  return v_email;
end;
$$;
revoke execute on function public.current_verified_email() from public, anon;
grant execute on function public.current_verified_email() to authenticated;

-- Checks if caller is a member of a group (avoids recursive RLS).
create or replace function public.is_group_member(p_group_id uuid)
returns boolean
language plpgsql
stable
security definer
set search_path = public, pg_temp
as $$
begin
  if auth.uid() is null then
    return false;
  end if;
  return exists (
    select 1
    from public.split_group_members sgm
    where sgm.group_id = p_group_id
      and sgm.user_id = auth.uid()
  );
end;
$$;
revoke execute on function public.is_group_member(uuid) from public, anon;
grant execute on function public.is_group_member(uuid) to authenticated;

-- Checks if caller created a group.
create or replace function public.is_group_creator(p_group_id uuid)
returns boolean
language plpgsql
stable
security definer
set search_path = public, pg_temp
as $$
begin
  if auth.uid() is null then
    return false;
  end if;
  return exists (
    select 1
    from public.split_groups sg
    where sg.id = p_group_id
      and sg.created_by = auth.uid()
  );
end;
$$;
revoke execute on function public.is_group_creator(uuid) from public, anon;
grant execute on function public.is_group_creator(uuid) to authenticated;

-- Safe profile read for self, ACCEPTED friends, and fellow group members (no emails).
create or replace function public.get_visible_profiles(p_user_ids uuid[])
returns table (
  id uuid,
  username text,
  display_name text,
  avatar_url text
)
language plpgsql
stable
security definer
set search_path = public, pg_temp
as $$
begin
  if auth.uid() is null then
    raise exception 'Not authenticated';
  end if;

  return query
  select p.id, p.username, p.display_name, p.avatar_url
  from public.profiles p
  where p.id = any(p_user_ids)
    and (
      p.id = auth.uid()
      or exists (
        select 1 from public.split_friends sf
        where sf.status = 'accepted'
          and (
            (sf.user_id = auth.uid() and sf.friend_id = p.id)
            or (sf.friend_id = auth.uid() and sf.user_id = p.id)
          )
      )
      or exists (
        select 1
        from public.split_group_members me
        join public.split_group_members them on me.group_id = them.group_id
        where me.user_id = auth.uid()
          and them.user_id = p.id
      )
    );
end;
$$;
revoke execute on function public.get_visible_profiles(uuid[]) from public, anon;
grant execute on function public.get_visible_profiles(uuid[]) to authenticated;

-- Rate-limited user search (20/hr, min 3 chars, max 10 rows, no emails).
-- Email match uses CONFIRMED auth.users.email ONLY (never spoofable profiles.email).
create or replace function public.search_users_minimal(p_query text)
returns table (
  id uuid,
  username text,
  display_name text,
  avatar_url text
)
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_uid uuid := auth.uid();
  v_raw text := trim(coalesce(p_query, ''));
  v_like text;
begin
  if v_uid is null then
    raise exception 'Not authenticated';
  end if;

  if char_length(v_raw) < 3 then
    raise exception 'Search query must be at least 3 characters';
  end if;

  if not public._consume_rate_limit(v_uid, 'search_users', 20) then
    raise exception 'Search rate limit exceeded (20/hour). Try again later.';
  end if;

  -- Escape LIKE wildcards so '%' or '_' cannot dump all users.
  v_like := replace(replace(replace(v_raw, '\', '\\'), '%', '\%'), '_', '\_');

  return query
  select p.id, p.username, p.display_name, p.avatar_url
  from public.profiles p
  join auth.users u on u.id = p.id
  where p.id <> v_uid
    and (
      p.username ilike '%' || v_like || '%' escape '\'
      or p.display_name ilike '%' || v_like || '%' escape '\'
      or (u.email_confirmed_at is not null and lower(trim(u.email)) = lower(v_raw))
    )
  limit 10;
end;
$$;
revoke execute on function public.search_users_minimal(text) from public, anon;
grant execute on function public.search_users_minimal(text) to authenticated;

-- Rate-limited friend request RPC (20/hr).
-- Supports:
--   - registered target (p_friend_id)
--   - email-only request (p_friend_id = NULL, p_contact_info = email)
--   - re-sending a 'declined' request (resets to 'pending' and updates sender/recipient)
--   - auto-accepting when the target already has a 'pending' request to caller
create or replace function public.send_friend_request(
  p_friend_id uuid default null,
  p_friend_name text default null,
  p_contact_info text default null
)
returns table (
  ok boolean,
  status text,
  friend_row_id uuid
)
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_uid uuid := auth.uid();
  v_contact text := nullif(trim(coalesce(p_contact_info, '')), '');
  v_name text := coalesce(nullif(trim(coalesce(p_friend_name, '')), ''), v_contact, 'Friend');
  v_sender_name text;
  v_existing record;
  v_row_id uuid;
begin
  if v_uid is null then
    raise exception 'Not authenticated';
  end if;

  if p_friend_id is null and v_contact is null then
    return query select false, 'missing_target'::text, null::uuid;
    return;
  end if;

  if p_friend_id = v_uid then
    return query select false, 'cannot_add_self'::text, null::uuid;
    return;
  end if;

  if not public._consume_rate_limit(v_uid, 'friend_request', 20) then
    return query select false, 'rate_limited'::text, null::uuid;
    return;
  end if;

  select coalesce(nullif(trim(display_name), ''), nullif(trim(username), ''), 'Someone')
  into v_sender_name
  from public.profiles
  where id = v_uid;

  if p_friend_id is not null then
    select id, user_id, friend_id, sf.status into v_existing
    from public.split_friends sf
    where (sf.user_id = v_uid and sf.friend_id = p_friend_id)
       or (sf.user_id = p_friend_id and sf.friend_id = v_uid)
    limit 1;
  else
    select id, user_id, friend_id, sf.status into v_existing
    from public.split_friends sf
    where sf.user_id = v_uid
      and sf.friend_id is null
      and lower(coalesce(sf.contact_info, '')) = lower(v_contact)
    limit 1;
  end if;

  if v_existing.id is not null then
    if v_existing.status = 'accepted' then
      return query select true, 'already_friends'::text, v_existing.id;
      return;
    elsif v_existing.status = 'pending' and v_existing.user_id = p_friend_id then
      -- Mutual pending request -> auto-accept!
      update public.split_friends set status = 'accepted' where id = v_existing.id;
      return query select true, 'accepted'::text, v_existing.id;
      return;
    elsif v_existing.status = 'pending' then
      return query select false, 'already_pending'::text, v_existing.id;
      return;
    elsif v_existing.status = 'declined' then
      -- Re-send declined request as a fresh pending request from caller.
      update public.split_friends
      set user_id = v_uid,
          friend_id = p_friend_id,
          friend_name = v_name,
          contact_info = coalesce(v_contact, contact_info),
          status = 'pending'
      where id = v_existing.id;
      v_row_id := v_existing.id;
    end if;
  else
    insert into public.split_friends (user_id, friend_id, friend_name, contact_info, status)
    values (v_uid, p_friend_id, v_name, v_contact, 'pending')
    returning id into v_row_id;
  end if;

  if p_friend_id is not null then
    insert into public.notifications (user_id, module, title, body, route, data)
    values (
      p_friend_id,
      'split',
      'New Friend Request',
      v_sender_name || ' sent you a friend request on HisaabTrackerr.',
      '/split',
      jsonb_build_object('type', 'friend_request', 'friend_row_id', v_row_id)
    );
  end if;

  return query select true, 'pending'::text, v_row_id;
end;
$$;
revoke execute on function public.send_friend_request(uuid, text, text) from public, anon;
grant execute on function public.send_friend_request(uuid, text, text) to authenticated;

-- Checked recipient action for accepting/declining a pending friend request.
-- Supports both direct friend_id match AND email-only row claimed by CONFIRMED email.
create or replace function public.respond_friend_request(
  p_friend_row_id uuid,
  p_decision text
)
returns table (
  ok boolean,
  status text
)
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_uid uuid := auth.uid();
  v_verified_email text := public.current_verified_email();
  v_row record;
begin
  if v_uid is null then
    raise exception 'Not authenticated';
  end if;

  if p_decision not in ('accepted', 'declined') then
    return query select false, 'invalid_decision'::text;
    return;
  end if;

  select id, user_id, friend_id, contact_info, sf.status
  into v_row
  from public.split_friends sf
  where sf.id = p_friend_row_id;

  if v_row.id is null or v_row.status <> 'pending' then
    return query select false, 'not_found'::text;
    return;
  end if;

  if not coalesce(
    v_row.friend_id = v_uid
    or (
      v_row.friend_id is null
      and v_verified_email is not null
      and lower(trim(coalesce(v_row.contact_info, ''))) = v_verified_email
      and v_row.user_id <> v_uid
    ),
    false
  ) then
    return query select false, 'not_authorized'::text;
    return;
  end if;

  update public.split_friends
  set status = p_decision,
      friend_id = coalesce(friend_id, v_uid)
  where id = v_row.id;

  return query select true, p_decision;
end;
$$;
revoke execute on function public.respond_friend_request(uuid, text) from public, anon;
grant execute on function public.respond_friend_request(uuid, text) to authenticated;

-- Rate-limited join-by-invite-code RPC (10/hr, race-safe via advisory lock).
-- Does NOT raise on a wrong invite code so the attempt COMMITS and counts.
-- Links invited_email placeholders ONLY for CONFIRMED auth.users email.
-- Creates/upgrades mutual accepted split_friends rows for all group peers.
create or replace function public.join_group_by_code(p_code text)
returns table (
  ok boolean,
  status text,
  group_id uuid,
  group_name text,
  default_currency text
)
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_uid uuid := auth.uid();
  v_verified_email text := public.current_verified_email();
  v_my_name text;
  v_clean text := trim(coalesce(p_code, ''));
  v_group record;
  v_existing_member uuid;
  v_placeholder uuid;
  v_peer record;
  v_existing_friend record;
begin
  if v_uid is null then
    raise exception 'Not authenticated';
  end if;

  if not public._consume_rate_limit(v_uid, 'join_group', 10) then
    return query select false, 'rate_limited'::text, null::uuid, null::text, null::text;
    return;
  end if;

  if char_length(v_clean) < 4 then
    return query select false, 'invalid_code'::text, null::uuid, null::text, null::text;
    return;
  end if;

  select g.id, g.name, g.default_currency into v_group
  from public.split_groups g
  where lower(g.invite_code) = lower(v_clean)
    and g.deleted_at is null
  limit 1;

  if v_group.id is null then
    return query select false, 'invalid_code'::text, null::uuid, null::text, null::text;
    return;
  end if;

  select id into v_existing_member
  from public.split_group_members sgm
  where sgm.group_id = v_group.id and sgm.user_id = v_uid
  limit 1;

  if v_existing_member is not null then
    return query select true, 'already_member'::text, v_group.id, v_group.name, v_group.default_currency;
    return;
  end if;

  select coalesce(nullif(trim(p.display_name), ''), nullif(trim(p.username), ''), 'Member')
  into v_my_name
  from public.profiles p
  where p.id = v_uid;

  if v_verified_email is not null then
    select m.id into v_placeholder
    from public.split_group_members m
    where m.group_id = v_group.id
      and m.user_id is null
      and lower(trim(coalesce(m.invited_email, ''))) = v_verified_email
    limit 1;
  end if;

  if v_placeholder is not null then
    update public.split_group_members
    set user_id = v_uid,
        placeholder_name = null
    where id = v_placeholder;
  else
    insert into public.split_group_members (group_id, user_id, role)
    values (v_group.id, v_uid, 'member');
  end if;

  -- Mutual friendship mesh: insert or upgrade to 'accepted' with every peer in group.
  for v_peer in
    select distinct sgm.user_id,
      coalesce(nullif(trim(p.display_name), ''), nullif(trim(p.username), ''), 'Group Member') as peer_name
    from public.split_group_members sgm
    left join public.profiles p on p.id = sgm.user_id
    where sgm.group_id = v_group.id
      and sgm.user_id is not null
      and sgm.user_id <> v_uid
  loop
    select id, sf.status into v_existing_friend
    from public.split_friends sf
    where (sf.user_id = v_uid and sf.friend_id = v_peer.user_id)
       or (sf.user_id = v_peer.user_id and sf.friend_id = v_uid)
    limit 1;

    if v_existing_friend.id is not null then
      if v_existing_friend.status <> 'accepted' then
        update public.split_friends set status = 'accepted' where id = v_existing_friend.id;
      end if;
    else
      insert into public.split_friends (user_id, friend_id, friend_name, status)
      values (v_uid, v_peer.user_id, v_peer.peer_name, 'accepted');
    end if;
  end loop;

  insert into public.split_activity (group_id, actor_id, action, details)
  values (v_group.id, v_uid, 'member_joined', jsonb_build_object('via', 'invite_code', 'name', v_my_name));

  return query select true, 'joined'::text, v_group.id, v_group.name, v_group.default_currency;
end;
$$;
revoke execute on function public.join_group_by_code(text) from public, anon;
grant execute on function public.join_group_by_code(text) to authenticated;

-- Atomic group creation RPC (group + creator membership + optional name-only placeholders).
create or replace function public.create_split_group(
  p_name text,
  p_type text default 'other',
  p_default_currency text default 'INR',
  p_invite_code text default null,
  p_member_names text[] default '{}'
)
returns uuid
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_uid uuid := auth.uid();
  v_group_id uuid;
  v_code text := coalesce(nullif(trim(p_invite_code), ''), upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 8)));
  v_member_name text;
begin
  if v_uid is null then
    raise exception 'Not authenticated';
  end if;

  if char_length(trim(coalesce(p_name, ''))) < 1 then
    raise exception 'Group name is required';
  end if;

  insert into public.split_groups (name, type, default_currency, invite_code, created_by)
  values (
    trim(p_name),
    coalesce(nullif(trim(p_type), ''), 'other'),
    coalesce(nullif(trim(p_default_currency), ''), 'INR'),
    v_code,
    v_uid
  )
  returning id into v_group_id;

  insert into public.split_group_members (group_id, user_id, role)
  values (v_group_id, v_uid, 'admin');

  if p_member_names is not null then
    foreach v_member_name in array p_member_names loop
      if char_length(trim(coalesce(v_member_name, ''))) > 0 then
        insert into public.split_group_members (group_id, placeholder_name, role)
        values (v_group_id, trim(v_member_name), 'member');
      end if;
    end loop;
  end if;

  insert into public.split_activity (group_id, actor_id, action, details)
  values (v_group_id, v_uid, 'group_created', jsonb_build_object('name', trim(p_name)));

  return v_group_id;
end;
$$;
revoke execute on function public.create_split_group(text, text, text, text, text[]) from public, anon;
grant execute on function public.create_split_group(text, text, text, text, text[]) to authenticated;

-- Safe notification insert for ACCEPTED friends or fellow group members (or self).
-- Rate-limited 60/hour.
create or replace function public.notify_related_user(
  p_recipient_id uuid,
  p_module text,
  p_title text,
  p_body text,
  p_route text default '/split',
  p_data jsonb default '{}'::jsonb
)
returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_uid uuid := auth.uid();
  v_allowed boolean := false;
begin
  if v_uid is null then
    raise exception 'Not authenticated';
  end if;

  if not public._consume_rate_limit(v_uid, 'notify_related', 60) then
    raise exception 'Notification rate limit exceeded (60/hour).';
  end if;

  if p_recipient_id = v_uid then
    v_allowed := true;
  else
    v_allowed := exists (
      select 1 from public.split_friends sf
      where sf.status = 'accepted'
        and (
          (sf.user_id = v_uid and sf.friend_id = p_recipient_id)
          or (sf.friend_id = v_uid and sf.user_id = p_recipient_id)
        )
    ) or exists (
      select 1
      from public.split_group_members me
      join public.split_group_members them on me.group_id = them.group_id
      where me.user_id = v_uid
        and them.user_id = p_recipient_id
    );
  end if;

  if not v_allowed then
    raise exception 'Not authorized to notify this user';
  end if;

  insert into public.notifications (user_id, module, title, body, route, data)
  values (p_recipient_id, p_module, p_title, p_body, p_route, coalesce(p_data, '{}'::jsonb));
end;
$$;
revoke execute on function public.notify_related_user(uuid, text, text, text, text, jsonb) from public, anon;
grant execute on function public.notify_related_user(uuid, text, text, text, text, jsonb) to authenticated;

-- Separate rate-limited checked path for friend-request notifications (20/hr).
create or replace function public.notify_friend_request(p_friend_row_id uuid)
returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_uid uuid := auth.uid();
  v_row record;
  v_sender_name text;
begin
  if v_uid is null then
    raise exception 'Not authenticated';
  end if;

  if not public._consume_rate_limit(v_uid, 'notify_friend_request', 20) then
    raise exception 'Friend request notification rate limit exceeded (20/hour).';
  end if;

  select id, user_id, friend_id, sf.status
  into v_row
  from public.split_friends sf
  where sf.id = p_friend_row_id;

  if v_row.id is null or v_row.user_id <> v_uid or v_row.status <> 'pending' or v_row.friend_id is null then
    raise exception 'Not authorized to send friend request notification';
  end if;

  select coalesce(nullif(trim(display_name), ''), nullif(trim(username), ''), 'Someone')
  into v_sender_name
  from public.profiles
  where id = v_uid;

  insert into public.notifications (user_id, module, title, body, route, data)
  values (
    v_row.friend_id,
    'split',
    'New Friend Request',
    v_sender_name || ' sent you a friend request on HisaabTrackerr.',
    '/split',
    jsonb_build_object('type', 'friend_request', 'friend_row_id', v_row.id)
  );
end;
$$;
revoke execute on function public.notify_friend_request(uuid) from public, anon;
grant execute on function public.notify_friend_request(uuid) to authenticated;

-- Group chat notification RPC:
--   - caller must be a member (or creator) of p_group_id
--   - counts ONE message ONCE against the rate limit regardless of recipient count
--   - limit suited to chat: 120 messages/hour per user (race-safe via advisory lock)
create or replace function public.notify_group_chat(
  p_group_id uuid,
  p_message_text text,
  p_mentions text[] default '{}'
)
returns integer
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_uid uuid := auth.uid();
  v_trimmed text := trim(coalesce(p_message_text, ''));
  v_group_name text;
  v_creator_id uuid;
  v_sender_name text;
  v_recipient record;
  v_sent integer := 0;
  v_is_mentioned boolean;
  v_mention text;
  v_label text;
begin
  if v_uid is null then
    raise exception 'Not authenticated';
  end if;

  if v_trimmed = '' then
    return 0;
  end if;

  if not (public.is_group_member(p_group_id) or public.is_group_creator(p_group_id)) then
    raise exception 'Not a member of this group';
  end if;

  -- Count ONE message once regardless of how many recipients are in the group.
  if not public._consume_rate_limit(v_uid, 'chat_notify', 120) then
    raise exception 'Chat rate limit exceeded (120 messages/hour). Please slow down.';
  end if;

  select coalesce(nullif(trim(name), ''), 'Split Group'), created_by
  into v_group_name, v_creator_id
  from public.split_groups
  where id = p_group_id;

  select coalesce(nullif(trim(display_name), ''), nullif(trim(username), ''), 'Member')
  into v_sender_name
  from public.profiles
  where id = v_uid;

  for v_recipient in
    select distinct uid, label_hint
    from (
      select sgm.user_id as uid, coalesce(sgm.placeholder_name, p.display_name, p.username, '') as label_hint
      from public.split_group_members sgm
      left join public.profiles p on p.id = sgm.user_id
      where sgm.group_id = p_group_id
        and sgm.user_id is not null
      union
      select u.id as uid, coalesce(sgm.placeholder_name, p.display_name, p.username, '') as label_hint
      from public.split_group_members sgm
      join auth.users u
        on u.email_confirmed_at is not null
       and lower(trim(u.email)) = lower(trim(coalesce(sgm.invited_email, '')))
      left join public.profiles p on p.id = u.id
      where sgm.group_id = p_group_id
        and sgm.user_id is null
        and sgm.invited_email is not null
      union
      select v_creator_id as uid, '' as label_hint
      where v_creator_id is not null
    ) recipients
    where uid is not null and uid <> v_uid
  loop
    v_is_mentioned := false;
    v_label := lower(trim(coalesce(v_recipient.label_hint, '')));
    if p_mentions is not null and array_length(p_mentions, 1) > 0 then
      foreach v_mention in array p_mentions loop
        if (v_label <> '' and lower(trim(v_mention)) = v_label)
           or position('@' || lower(trim(v_mention)) in lower(v_trimmed)) > 0 then
          v_is_mentioned := true;
          exit;
        end if;
      end loop;
    end if;

    insert into public.notifications (user_id, module, title, body, route, data)
    values (
      v_recipient.uid,
      'split',
      case when v_is_mentioned then v_sender_name || ' mentioned you in ' || v_group_name else v_group_name end,
      v_sender_name || ': ' || v_trimmed,
      '/split',
      jsonb_build_object(
        'group_id', p_group_id,
        'group_name', v_group_name,
        'sender_name', v_sender_name,
        'message_text', v_trimmed,
        'is_mention', v_is_mentioned,
        'type', 'chat_message'
      )
    );
    v_sent := v_sent + 1;
  end loop;

  return v_sent;
end;
$$;
revoke execute on function public.notify_group_chat(uuid, text, text[]) from public, anon;
grant execute on function public.notify_group_chat(uuid, text, text[]) to authenticated;
