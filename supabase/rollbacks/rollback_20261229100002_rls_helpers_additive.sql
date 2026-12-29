-- Rollback for Stage 3, File 2 (v2).

drop function if exists public.notify_group_chat(uuid, text, text[]);
drop function if exists public.notify_friend_request(uuid);
drop function if exists public.notify_related_user(uuid, text, text, text, text, jsonb);
drop function if exists public.create_split_group(text, text, text, text, text[]);
drop function if exists public.create_split_group(text, text, text, text);
drop function if exists public.join_group_by_code(text);
drop function if exists public.respond_friend_request(uuid, text);
drop function if exists public.send_friend_request(uuid, text, text);
drop function if exists public.search_users_minimal(text);
drop function if exists public.get_visible_profiles(uuid[]);
drop function if exists public.is_group_creator(uuid);
drop function if exists public.is_group_member(uuid);
drop function if exists public.current_verified_email();
drop function if exists public._consume_rate_limit(uuid, text, integer);
drop table if exists public.rpc_rate_limits;
