# Supabase APK Hosting & Deep-Link Flow

HisaabTrackerr hosts its Android release APK in Supabase Storage instead of Play Store or GitHub Releases.

## Architecture

1. **Build Split-ABI APK** (keeps `arm64-v8a` under Supabase Free tier's 50 MB upload cap):
   ```bash
   flutter build apk --release --split-per-abi
   ```
2. **Upload to Supabase Storage**:
   - Public bucket: `app-releases`
   - Object key: `HisaabTrackerr.apk`
   - Public URL: `https://<project-ref>.supabase.co/storage/v1/object/public/app-releases/HisaabTrackerr.apk`
3. **Group Invite Redirect (`supabase/functions/group-invite-action`)**:
   - On Android, redirects (`302`) to `intent://split/join?code=<CODE>#Intent;scheme=hisaabtrackerr;package=com.example.hisaabtrackerr;S.browser_fallback_url=<APK_URL>;end`.
   - If the app is installed, Android opens HisaabTrackerr; if not, the browser downloads `HisaabTrackerr.apk`.
   - On non-Android devices, redirects (`302`) directly to `HisaabTrackerr.apk`.
