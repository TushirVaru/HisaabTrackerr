# HisaabTrackerr Architecture Overview

HisaabTrackerr combines personal ledger tracking (**Hisaab**), shared expense splitting (**Split**), and friends agreement tracking (**Party**) in a single Flutter application.

## Modules

- **Hisaab (`lib/features/hisaab`)**: Local SQLite ledger with automated bank SMS parsing, self-learning classification (`SmsSemanticLearner`), PDF statement import, budgets, categories, accounts, and cashflow analysis.
- **Split (`lib/features/split`)**: Supabase-backed shared groups, friends, balances, simplified debt calculation, email/deep-link invites, WhatsApp-style group chat with `@mentions`, and real-time activity feed.
- **Party (`lib/features/party`)**: Supabase-backed IPO/birthday/special party obligations protected by a per-visit password/biometric lock (`PartyLockGate`) and email password recovery.

## Notifications & Hosting

- **Push Notifications**: Supabase `public.notifications` INSERT webhook → `push-notification` Edge Function → Firebase Cloud Messaging (HTTP v1) → Android `split_chat_channel` (`MessagingStyle`).
- **APK Hosting**: Split-ABI `arm64-v8a` release APK hosted in Supabase Storage (`app-releases/HisaabTrackerr.apk`).
- **Email Fallback**: `EmailNotificationService` delivers via FCM first when the recipient has an active device token, and falls back to Brevo/Resend email when they do not.
