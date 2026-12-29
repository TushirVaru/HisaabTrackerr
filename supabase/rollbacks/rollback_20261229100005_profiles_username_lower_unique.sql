-- Rollback for 20261229100005_profiles_username_lower_unique.sql.
drop index if exists public.profiles_username_lower_uidx;
