# Firebase Cloud Messaging (FCM) Activation Guide

The Supabase Edge Function (`supabase/functions/push-notification/index.ts`) and SQL migration (`supabase/migrations/20261219_fcm_tokens.sql`) are ready. Complete these 4 Firebase/Supabase Dashboard steps to turn on background/killed-app push notifications:

## 1. Create a Firebase Project & Download `google-services.json`
1. Go to [Firebase Console](https://console.firebase.google.com/) and create/select a project.
2. Add an **Android app** with package name `com.example.hisaabtrackerr`.
3. Download `google-services.json` and place it at:
   `HT-GH-PT/android/app/google-services.json`

## 2. Create a Firebase Service Account Key
1. In Firebase Console → **Project settings → Service accounts**.
2. Click **Generate new private key** (downloads a JSON file).
3. In **Supabase Dashboard → Edge Functions → Secrets**, add:
   - Name: `FIREBASE_SERVICE_ACCOUNT`
   - Value: the entire contents of that downloaded JSON file.

## 3. Run the `fcm_tokens` Table Migration
In **Supabase Dashboard → SQL Editor**, paste and run `supabase/migrations/20261219_fcm_tokens.sql`.

## 4. Deploy `push-notification` & Add Database Webhook
1. In **Supabase Dashboard → Edge Functions**, create & deploy `push-notification` from `supabase/functions/push-notification/index.ts`.
2. In **Supabase Dashboard → Database → Webhooks → Create a new hook**:
   - Table: `public.notifications`
   - Events: `INSERT`
   - Type: `Supabase Edge Functions` → `push-notification`
