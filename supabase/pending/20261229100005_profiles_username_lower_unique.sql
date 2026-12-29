-- Additive migration: enforce case-insensitive uniqueness on public.profiles.username.
-- Verified on live (2026-12-29): no case-insensitive duplicate usernames exist.
-- Keeps the existing profiles_username_key constraint intact.

create unique index if not exists profiles_username_lower_uidx
  on public.profiles (lower(username))
  where username is not null;
