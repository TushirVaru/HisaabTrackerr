-- Local development seed (runs ONLY on `npx supabase start` / `db reset` locally).
-- Disables the live push-notification webhook trigger so local tests never call production.
alter table public.notifications disable trigger notify_on_new_notification;
