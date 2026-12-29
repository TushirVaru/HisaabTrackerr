-- Migration: rate-limit table for the hardened `send-email` Edge Function.
-- Stores ONLY user_id, event_type, and timestamp (no recipient emails, subjects, or bodies).

create table if not exists public.email_send_log (
  id bigint generated always as identity primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  event_type text not null default 'generic',
  sent_at timestamptz not null default now()
);

create index if not exists idx_email_send_log_user_sent_at
  on public.email_send_log (user_id, sent_at desc);

alter table public.email_send_log enable row level security;

-- Lock down completely: only service_role (Edge Function) reads/writes this table.
revoke all on public.email_send_log from anon, authenticated;
