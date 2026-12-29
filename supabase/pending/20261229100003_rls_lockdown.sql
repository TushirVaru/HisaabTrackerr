-- Stage 3, File 3 of 3 (v2): Final RLS lockdown + integrity triggers on the 11 Split & shared tables.
-- PREREQUISITE: File 2 (v2) applied.

do $$
declare
  t text;
  target_tables text[] := array[
    'profiles',
    'notifications',
    'split_groups',
    'split_group_members',
    'split_friends',
    'split_expenses',
    'split_expense_payers',
    'split_expense_shares',
    'split_expense_comments',
    'split_settlements',
    'split_activity'
  ];
begin
  foreach t in array target_tables loop
    execute format('drop policy if exists %I on public.%I', 'anon_all_' || t, t);
    execute format('drop policy if exists %I on public.%I', 'auth_all_' || t, t);
    execute format('alter table public.%I enable row level security', t);
    execute format('revoke all on public.%I from anon', t);
    execute format('grant select, insert, update, delete on public.%I to authenticated', t);
  end loop;
end $$;

-- Trigger 1: profiles.email ALWAYS comes from auth.users (clients cannot edit/spoof it).
create or replace function public.enforce_profile_email_from_auth()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_auth_email text;
begin
  if current_user in ('authenticated', 'anon') or (tg_op = 'UPDATE' and new.email is distinct from old.email) then
    select lower(trim(u.email)) into v_auth_email
    from auth.users u
    where u.id = new.id;
    new.email := v_auth_email;
  end if;
  return new;
end;
$$;

drop trigger if exists trg_profiles_email_from_auth on public.profiles;
create trigger trg_profiles_email_from_auth
  before insert or update on public.profiles
  for each row execute function public.enforce_profile_email_from_auth();

-- Trigger 2: split_group_members immutability (members can't change group_id/user_id/role).
create or replace function public.enforce_split_group_member_immutable()
returns trigger
language plpgsql
set search_path = public, pg_temp
as $$
begin
  if current_user in ('authenticated', 'anon') then
    if new.group_id is distinct from old.group_id then
      raise exception 'Cannot change group_id';
    end if;
    if new.user_id is distinct from old.user_id then
      raise exception 'Cannot change user_id';
    end if;
    if new.role is distinct from old.role and not public.is_group_creator(old.group_id) then
      raise exception 'Cannot change member role';
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists trg_split_group_members_immutable on public.split_group_members;
create trigger trg_split_group_members_immutable
  before update on public.split_group_members
  for each row execute function public.enforce_split_group_member_immutable();

-- Trigger 3: split_friends immutability & recipient-only pending -> accepted/declined.
-- Allows claiming an email-only row (friend_id NULL -> auth.uid()) ONLY if confirmed email matches.
create or replace function public.enforce_split_friends_immutable()
returns trigger
language plpgsql
set search_path = public, pg_temp
as $$
declare
  v_verified_email text;
begin
  if current_user in ('authenticated', 'anon') then
    if new.user_id is distinct from old.user_id then
      raise exception 'Cannot change user_id';
    end if;
    if new.friend_id is distinct from old.friend_id then
      v_verified_email := public.current_verified_email();
      if not (
        old.friend_id is null
        and new.friend_id = auth.uid()
        and v_verified_email is not null
        and lower(trim(coalesce(old.contact_info, ''))) = v_verified_email
      ) then
        raise exception 'Cannot change friend_id';
      end if;
    end if;
    if new.status is distinct from old.status then
      v_verified_email := coalesce(v_verified_email, public.current_verified_email());
      if not coalesce(
        old.friend_id = auth.uid()
        or (
          old.friend_id is null
          and v_verified_email is not null
          and lower(trim(coalesce(old.contact_info, ''))) = v_verified_email
          and old.user_id <> auth.uid()
        ),
        false
      ) then
        raise exception 'Only the recipient can accept or decline a friend request';
      end if;
      if old.status <> 'pending' or new.status not in ('accepted', 'declined') then
        raise exception 'Invalid friend status transition';
      end if;
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists trg_split_friends_immutable on public.split_friends;
create trigger trg_split_friends_immutable
  before update on public.split_friends
  for each row execute function public.enforce_split_friends_immutable();

-- Trigger 4: payers & shares MUST reference a member of the SAME group as the expense.
create or replace function public.enforce_expense_member_same_group()
returns trigger
language plpgsql
set search_path = public, pg_temp
as $$
declare
  v_exp_group uuid;
  v_mem_group uuid;
begin
  select group_id into v_exp_group from public.split_expenses where id = new.expense_id;
  select group_id into v_mem_group from public.split_group_members where id = new.member_id;
  if v_exp_group is null or v_mem_group is null or v_exp_group <> v_mem_group then
    raise exception 'Member does not belong to the expense group';
  end if;
  return new;
end;
$$;

drop trigger if exists trg_split_expense_payers_same_group on public.split_expense_payers;
create trigger trg_split_expense_payers_same_group
  before insert or update on public.split_expense_payers
  for each row execute function public.enforce_expense_member_same_group();

drop trigger if exists trg_split_expense_shares_same_group on public.split_expense_shares;
create trigger trg_split_expense_shares_same_group
  before insert or update on public.split_expense_shares
  for each row execute function public.enforce_expense_member_same_group();

-- Trigger 5: settlements MUST reference from_member & to_member of the SAME group.
create or replace function public.enforce_settlement_members_same_group()
returns trigger
language plpgsql
set search_path = public, pg_temp
as $$
declare
  v_from_group uuid;
  v_to_group uuid;
begin
  select group_id into v_from_group from public.split_group_members where id = new.from_member;
  select group_id into v_to_group from public.split_group_members where id = new.to_member;
  if v_from_group is null or v_to_group is null
     or v_from_group <> new.group_id or v_to_group <> new.group_id then
    raise exception 'Settlement members must belong to the settlement group';
  end if;
  return new;
end;
$$;

drop trigger if exists trg_split_settlements_same_group on public.split_settlements;
create trigger trg_split_settlements_same_group
  before insert or update on public.split_settlements
  for each row execute function public.enforce_settlement_members_same_group();

-- 1. profiles: own row only (email forced from auth.users by trigger).
create policy profiles_select_own on public.profiles
  for select to authenticated using (auth.uid() = id);
create policy profiles_insert_own on public.profiles
  for insert to authenticated with check (auth.uid() = id);
create policy profiles_update_own on public.profiles
  for update to authenticated using (auth.uid() = id) with check (auth.uid() = id);

-- 2. notifications: own rows only (insert via notify_related_user / notify_friend_request / send_friend_request).
create policy notifications_select_own on public.notifications
  for select to authenticated using (auth.uid() = user_id);
create policy notifications_update_own on public.notifications
  for update to authenticated using (auth.uid() = user_id) with check (auth.uid() = user_id);
create policy notifications_delete_own on public.notifications
  for delete to authenticated using (auth.uid() = user_id);

-- 3. split_groups: visible to members & creator; editable/deletable by creator only.
create policy split_groups_select_member on public.split_groups
  for select to authenticated using (public.is_group_member(id) or created_by = auth.uid());
create policy split_groups_insert_creator on public.split_groups
  for insert to authenticated with check (created_by = auth.uid());
create policy split_groups_update_creator on public.split_groups
  for update to authenticated using (created_by = auth.uid()) with check (created_by = auth.uid());
create policy split_groups_delete_creator on public.split_groups
  for delete to authenticated using (created_by = auth.uid());

-- 4. split_group_members:
--    Allows creator to add: self, accepted friend, email placeholder, OR name-only placeholder.
create policy split_group_members_select_member on public.split_group_members
  for select to authenticated using (public.is_group_member(group_id) or user_id = auth.uid());
create policy split_group_members_insert_creator on public.split_group_members
  for insert to authenticated with check (
    public.is_group_creator(group_id)
    and (
      -- Name-only OR email placeholder (matches split_controller.dart:65 & group-invite-action:215)
      (
        user_id is null
        and (
          char_length(trim(coalesce(placeholder_name, ''))) > 0
          or char_length(trim(coalesce(invited_email, ''))) > 0
        )
      )
      -- Self or accepted friend
      or (
        user_id is not null
        and (
          user_id = auth.uid()
          or exists (
            select 1 from public.split_friends sf
            where sf.status = 'accepted'
              and (
                (sf.user_id = auth.uid() and sf.friend_id = split_group_members.user_id)
                or (sf.friend_id = auth.uid() and sf.user_id = split_group_members.user_id)
              )
          )
        )
      )
    )
  );
create policy split_group_members_update_creator on public.split_group_members
  for update to authenticated
  using (public.is_group_creator(group_id))
  with check (public.is_group_creator(group_id));
create policy split_group_members_delete_creator_or_self on public.split_group_members
  for delete to authenticated
  using (public.is_group_creator(group_id) or user_id = auth.uid());

-- 5. split_friends:
--    - SELECT/DELETE: participants (incl. email-only recipient matched by CONFIRMED email)
--    - INSERT: NO direct client insert! All requests must go through send_friend_request RPC (rate-limited).
--    - UPDATE: recipient only ('accepted' or 'declined'; immutability trigger guards columns)
create policy split_friends_select_participant on public.split_friends
  for select to authenticated using (
    user_id = auth.uid()
    or friend_id = auth.uid()
    or (
      friend_id is null
      and public.current_verified_email() is not null
      and lower(trim(coalesce(contact_info, ''))) = public.current_verified_email()
    )
  );
create policy split_friends_update_recipient on public.split_friends
  for update to authenticated
  using (
    friend_id = auth.uid()
    or (
      friend_id is null
      and user_id <> auth.uid()
      and public.current_verified_email() is not null
      and lower(trim(coalesce(contact_info, ''))) = public.current_verified_email()
    )
  )
  with check (
    status in ('accepted', 'declined')
    and (friend_id = auth.uid() or friend_id is null)
  );
create policy split_friends_delete_participant on public.split_friends
  for delete to authenticated using (
    user_id = auth.uid()
    or friend_id = auth.uid()
    or (
      friend_id is null
      and public.current_verified_email() is not null
      and lower(trim(coalesce(contact_info, ''))) = public.current_verified_email()
    )
  );

-- 6. split_expenses: group members only.
create policy split_expenses_all_member on public.split_expenses
  for all to authenticated
  using (public.is_group_member(group_id))
  with check (public.is_group_member(group_id));

-- 7. split_expense_payers: group member + same-group trigger.
create policy split_expense_payers_all_member on public.split_expense_payers
  for all to authenticated
  using (exists (
    select 1 from public.split_expenses e
    where e.id = expense_id and public.is_group_member(e.group_id)
  ))
  with check (exists (
    select 1 from public.split_expenses e
    where e.id = expense_id and public.is_group_member(e.group_id)
  ));

-- 8. split_expense_shares: group member + same-group trigger.
create policy split_expense_shares_all_member on public.split_expense_shares
  for all to authenticated
  using (exists (
    select 1 from public.split_expenses e
    where e.id = expense_id and public.is_group_member(e.group_id)
  ))
  with check (exists (
    select 1 from public.split_expenses e
    where e.id = expense_id and public.is_group_member(e.group_id)
  ));

-- 9. split_expense_comments: read by group member; insert by self if member; delete own.
create policy split_expense_comments_select_member on public.split_expense_comments
  for select to authenticated using (exists (
    select 1 from public.split_expenses e
    where e.id = expense_id and public.is_group_member(e.group_id)
  ));
create policy split_expense_comments_insert_member on public.split_expense_comments
  for insert to authenticated with check (
    user_id = auth.uid()
    and exists (
      select 1 from public.split_expenses e
      where e.id = expense_id and public.is_group_member(e.group_id)
    )
  );
create policy split_expense_comments_delete_own on public.split_expense_comments
  for delete to authenticated using (user_id = auth.uid());

-- 10. split_settlements: group members only + same-group trigger.
create policy split_settlements_all_member on public.split_settlements
  for all to authenticated
  using (public.is_group_member(group_id))
  with check (public.is_group_member(group_id));

-- 11. split_activity: read by group member; insert by self if group member.
create policy split_activity_select_member on public.split_activity
  for select to authenticated using (public.is_group_member(group_id));
create policy split_activity_insert_member on public.split_activity
  for insert to authenticated with check (actor_id = auth.uid() and public.is_group_member(group_id));
