# Building HisaabTrackerr From a Clean Clone

Two local files are intentionally **not** committed to Git and must be created before building:

## 1. `.env` (required Flutter asset)
`pubspec.yaml` declares `.env` under `flutter.assets`. Copy `.env.example` to `.env` at the repo root (`HT-GH-PT/.env`):

```env
SUPABASE_URL=https://your-project.supabase.co
SUPABASE_ANON_KEY=your-anon-key-here
```

> **Security note (Phase 1 will remove client email keys):** Do not commit `.env` or any real API keys. `EMAIL_API_KEY` / `EMAIL_FROM` are currently read by `lib/core/config/env.dart` only for legacy direct email dispatch and will be moved strictly server-side in Phase 1.

## 2. `android/app/google-services.json` (required for Firebase Cloud Messaging)
1. In Firebase Console, select the project and register Android package `com.example.hisaabtrackerr`.
2. Download `google-services.json`.
3. Place it at: `android/app/google-services.json`.

> **Server secret (NOT needed to build the APK):** The Firebase Admin SDK service account JSON (`*-firebase-adminsdk-*.json`) is ignored by `.gitignore` and belongs only in **Supabase Dashboard → Edge Functions → Secrets** as `FIREBASE_SERVICE_ACCOUNT`.

## 3. Build & Test Commands
```bash
flutter pub get
flutter analyze
flutter test
cd android && ./gradlew testDebugUnitTest && cd ..
flutter build apk --release --split-per-abi
```

## 4. Note on Release Signing
The release build currently uses `signingConfigs.getByName("debug")` in `android/app/build.gradle.kts`. Release keystore setup is intentionally deferred until **Phase 4** (after backup/restore is hardened and tested, because changing the signing key requires uninstalling existing APKs and would erase local SQLite Hisaab data without a backup).
