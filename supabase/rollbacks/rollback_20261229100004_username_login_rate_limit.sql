-- Rollback for 20261229100004_username_login_rate_limit.sql.
drop function if exists public.consume_username_login_attempt(text, integer, integer);
drop table if exists public.username_login_rate_limits;
