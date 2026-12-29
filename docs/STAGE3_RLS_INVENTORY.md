# Stage 3 RLS Inventory (11 Split & Shared Tables + Realtime)

Generated from branch `security/rls` (`112` call sites across `lib/` and `supabase/functions/`).

> **Verification status:** Neither `supabase` CLI nor `docker` is installed on this machine, so the 3 migration files have **not** been executed or verified against a local or staging Postgres instance.

## 1. Call-site inventory & replacement policy / RPC

| Flow | Table(s) | Where | New policy / RPC |
|---|---|---|---|
| **Username login** (runs before sign-in) | `profiles` | `auth_controller.dart:104, 141` | **Needs Edge Function** (rate-limited, returns session without exposing email lookup to `anon`) |
| **Update own profile** | `profiles` | `auth_controller.dart:288` | `profiles_update_own` (`auth.uid() = id`) |
| **Member names / fellow group & friend profiles** | `profiles` | `split_controller.dart:256, 342, 470, 536, 588, 1309, 1393, 1445, 1581, 1652` | `get_visible_profiles(uuid[])` RPC (returns `id, username, display_name, avatar_url` — **no email**) |
| **User search / add friend** | `profiles` | `split_controller.dart:536, 588` | `search_users_minimal(text)` RPC (min 3 chars, max 10 rows, rate-limited 20/hour, **no email**) |
| **Expense & settlement recipient emails** | `profiles` | `split_controller.dart:1010` (+ email dispatch) | **Server-side lookup required** (do NOT expose other users' emails to clients; Stage 2/template email endpoint or `service_role` lookup) |
| **FCM-first check** | `profiles`, `fcm_tokens`, `notifications` | `email_notification_service.dart:502, 531` | Move push-or-email routing **server-side** (`fcm_tokens` already blocks cross-user reads) |
| **Read/update own notifications** | `notifications` | `notifications_controller.dart:107, 128, 156` + Realtime (`:21`) | `notifications_select_own`, `notifications_update_own`, `notifications_delete_own` |
| **Insert notification for another user** | `notifications` | `split_controller.dart:191, 361, 1087` | `notify_related_user(...)` RPC (verifies shared group or friend/pending row) |
| **Group creation** | `split_groups`, `split_group_members`, `split_activity` | `split_controller.dart:43, 55, 65, 75` | `create_split_group(...)` RPC (atomic transaction) |
| **Invited-by-email joining before member + placeholder linking + mutual friends** | `split_groups`, `split_group_members`, `split_friends`, `split_activity` | `split_controller.dart:119, 122, 135, 158, 166, 171, 178, 212, 440, 453, 461, 481` | `join_group_by_code(text)` RPC (rate-limited 10/hour, matches **verified** `auth.users.email` only) |
| **Read groups** | `split_groups` | `split_controller.dart:285, 389, 1258, 1601` | `split_groups_select_member` (`is_group_member(id) or created_by = auth.uid()`) |
| **Leave / remove / delete group** | `split_groups`, `split_group_members`, `split_activity` | `split_controller.dart:271, 399, 405, 1155, 1158, 1164` | `split_groups_delete_creator`, `split_group_members_delete_creator_or_self` |
| **Read group members** | `split_group_members` | `split_controller.dart:295, 1346, 1356, 1644` | `split_group_members_select_member` |
| **Friend rows & pending requests** | `split_friends` | `split_controller.dart:609, 621, 631, 642, 651, 1059, 1068, 1113, 1119, 1281` | `split_friends_*_participant` (`user_id = auth.uid() or friend_id = auth.uid()`) |
| **Expenses, payers, shares, comments** | `split_expenses`, `split_expense_payers`, `split_expense_shares`, `split_expense_comments` | `split_controller.dart:1186, 1674, 1685, 1698` | `is_group_member(group_id)` directly or via parent `split_expenses` row |
| **Settlements** | `split_settlements` | `split_controller.dart:1719` | `split_settlements_all_member` |
| **Activity feed** | `split_activity` | `split_controller.dart:1538, 1560` | `split_activity_select_member` / `split_activity_insert_member` |
| **Realtime listeners** | `notifications`, `split_*` | `notifications_controller.dart:21`, `split_controller.dart:1237` | Supabase Realtime respects `SELECT` RLS policies automatically |
| **Edge Functions** (`friend-request-action`, `group-invite-action`) | `split_friends`, `split_group_members`, `split_groups`, `split_activity`, `profiles`, `notifications` | `supabase/functions/friend-request-action/index.ts`, `group-invite-action/index.ts` | Use `SUPABASE_SERVICE_ROLE_KEY` (bypasses RLS); token hardening tracked in **Stage 2** |

## 2. Migration files & rollbacks

1. `supabase/migrations/20261229100001_legacy_party_cleanup.sql`
   Rollback: `supabase/migrations/rollback_20261229100001_legacy_party_cleanup.sql`
2. `supabase/migrations/20261229100002_rls_helpers_additive.sql`
   Rollback: `supabase/migrations/rollback_20261229100002_rls_helpers_additive.sql`
3. `supabase/migrations/20261229100003_rls_lockdown.sql`
   Rollback: `supabase/migrations/rollback_20261229100003_rls_lockdown.sql`

## 3. Still on the list (Stage 2)
- Signed/hashed single-use expiring tokens for `friend-request-action` and `group-invite-action` (no state change on `GET`).
- Secret header check on `push-notification` Edge Function webhook.
