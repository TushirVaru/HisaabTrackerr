-- Rollback for Stage 3, File 3 (v2).

drop trigger if exists trg_profiles_email_from_auth on public.profiles;
drop function if exists public.enforce_profile_email_from_auth();
drop trigger if exists trg_split_group_members_immutable on public.split_group_members;
drop function if exists public.enforce_split_group_member_immutable();
drop trigger if exists trg_split_friends_immutable on public.split_friends;
drop function if exists public.enforce_split_friends_immutable();
drop trigger if exists trg_split_expense_payers_same_group on public.split_expense_payers;
drop trigger if exists trg_split_expense_shares_same_group on public.split_expense_shares;
drop function if exists public.enforce_expense_member_same_group();
drop trigger if exists trg_split_settlements_same_group on public.split_settlements;
drop function if exists public.enforce_settlement_members_same_group();

drop policy if exists profiles_select_own on public.profiles;
drop policy if exists profiles_insert_own on public.profiles;
drop policy if exists profiles_update_own on public.profiles;
drop policy if exists notifications_select_own on public.notifications;
drop policy if exists notifications_update_own on public.notifications;
drop policy if exists notifications_delete_own on public.notifications;
drop policy if exists split_groups_select_member on public.split_groups;
drop policy if exists split_groups_insert_creator on public.split_groups;
drop policy if exists split_groups_update_creator on public.split_groups;
drop policy if exists split_groups_delete_creator on public.split_groups;
drop policy if exists split_group_members_select_member on public.split_group_members;
drop policy if exists split_group_members_insert_creator on public.split_group_members;
drop policy if exists split_group_members_update_creator on public.split_group_members;
drop policy if exists split_group_members_delete_creator_or_self on public.split_group_members;
drop policy if exists split_friends_select_participant on public.split_friends;
drop policy if exists split_friends_insert_sender_pending on public.split_friends;
drop policy if exists split_friends_update_recipient on public.split_friends;
drop policy if exists split_friends_delete_participant on public.split_friends;
drop policy if exists split_expenses_all_member on public.split_expenses;
drop policy if exists split_expense_payers_all_member on public.split_expense_payers;
drop policy if exists split_expense_shares_all_member on public.split_expense_shares;
drop policy if exists split_expense_comments_select_member on public.split_expense_comments;
drop policy if exists split_expense_comments_insert_member on public.split_expense_comments;
drop policy if exists split_expense_comments_delete_own on public.split_expense_comments;
drop policy if exists split_settlements_all_member on public.split_settlements;
drop policy if exists split_activity_select_member on public.split_activity;
drop policy if exists split_activity_insert_member on public.split_activity;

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
    execute format('grant select, insert, update, delete on public.%I to anon, authenticated', t);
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
